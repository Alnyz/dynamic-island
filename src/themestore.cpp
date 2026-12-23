#include "themestore.h"

#include <QBuffer>
#include <QCryptographicHash>
#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QImageReader>
#include <QJsonDocument>
#include <QJsonObject>
#include <QRegularExpression>
#include <QStandardPaths>
#include <QTemporaryDir>

using namespace Qt::StringLiterals;

namespace
{
bool validId(const QString &id)
{
    static const QRegularExpression valid(u"^[a-z0-9-]+$"_s);
    return valid.match(id).hasMatch();
}

// A folder name for a theme's name. Names with no Latin letters get one made from the name itself.
QString idFor(const QString &name)
{
    static const QRegularExpression other(u"[^a-z0-9]+"_s);
    static const QRegularExpression edges(u"^-+|-+$"_s);
    QString id = name.toLower().replace(other, u"-"_s).remove(edges).left(40).remove(edges);
    if (id.isEmpty())
        id = u"theme-"_s + QString::fromLatin1(QCryptographicHash::hash(name.toUtf8(), QCryptographicHash::Sha1).toHex().left(8));
    return id;
}

QString pathOf(const QUrl &url)
{
    return url.scheme() == "qrc"_L1 ? u':' + url.path() : url.toLocalFile();
}

QUrl urlOf(const QString &path)
{
    return path.startsWith(u':') ? QUrl(u"qrc"_s + path) : QUrl::fromLocalFile(path);
}

// Reads a picture a theme may use; gives an error for the user, or "". The type comes from the
// content, since a file can be called anything.
QString readPicture(const QString &path, QByteArray &data, QString &suffix)
{
    QFile file(path);
    if (!QFileInfo(path).isFile() || !file.open(QIODevice::ReadOnly))
        return u"The picture can't be opened."_s;
    if (file.size() > ThemeStore::kMaxPictureBytes)
        return u"The picture is larger than 2 MB."_s;
    data = file.readAll();
    QBuffer buffer(&data);
    buffer.open(QIODevice::ReadOnly);
    QImageReader reader(&buffer);
    reader.setDecideFormatFromContent(true);
    const QByteArray format = reader.format();
    if (format != "png" && format != "jpeg" && format != "webp")
        return u"The picture must be a PNG, JPEG or WebP."_s;
    const QSize size = reader.size();
    if (size.isEmpty())
        return u"The picture can't be opened."_s;
    if (size.width() > ThemeStore::kMaxPictureSide || size.height() > ThemeStore::kMaxPictureSide)
        return u"The picture is larger than 2560 pixels on a side."_s;
    suffix = format == "jpeg" ? u"jpg"_s : QString::fromLatin1(format);
    return {};
}

struct Folder {
    QByteArray json;
    QString pictureName;
    QByteArray picture;
};

QString readFolder(const QString &path, Folder &out)
{
    const QFileInfo info(path + u"/theme.json"_s);
    QFile file(info.filePath());
    if (!info.isFile() || info.isSymLink() || !file.open(QIODevice::ReadOnly))
        return u"There is no theme.json in this folder."_s;
    if (file.size() > ThemeStore::kMaxJsonBytes)
        return u"Its theme.json is larger than 64 KB."_s;
    out.json = file.readAll();
    const QJsonObject theme = QJsonDocument::fromJson(out.json).object();
    if (theme.isEmpty())
        return u"Its theme.json can't be read."_s;
    if (theme.value("name"_L1).toString().trimmed().isEmpty())
        return u"Its theme.json has no name."_s;
    out.pictureName = theme.value("style"_L1).toObject().value("background"_L1).toString();
    if (out.pictureName.isEmpty())
        return {};
    // Only a file of its own: never a path out of the folder, or a link to somewhere else.
    if (out.pictureName.contains(u'/') || QFileInfo(path + u'/' + out.pictureName).isSymLink())
        return u"Its picture must be a file inside the theme's folder."_s;
    QString suffix;
    return readPicture(path + u'/' + out.pictureName, out.picture, suffix);
}

QVariantMap failed(const QString &error)
{
    return {{u"key"_s, QString()}, {u"error"_s, error}, {u"exists"_s, false}};
}

bool put(const QString &path, const QByteArray &data)
{
    QFile file(path);
    return file.open(QIODevice::WriteOnly) && file.write(data) == data.size() && file.flush();
}
}

ThemeStore::ThemeStore(QObject *parent)
    : ThemeStore(u":/themes"_s, QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) + u"/dynamic-island/themes"_s, parent)
{
}

ThemeStore::ThemeStore(const QString &shippedDir, const QString &ownDir, QObject *parent)
    : QObject(parent)
    , m_shippedDir(shippedDir)
    , m_ownDir(ownDir)
{
    scan();
}

void ThemeStore::scan()
{
    QVariantList found;
    const auto add = [&found](const QString &dir, bool own) {
        QStringList ids = dir.isEmpty() ? QStringList() : QDir(dir).entryList(QDir::Dirs | QDir::NoDotAndDotDot, QDir::Name);
        if (!own) {
            for (const QString &first : {u"frosted-glass"_s, u"default"_s})
                if (ids.removeOne(first))
                    ids.prepend(first);
        }
        for (const QString &id : std::as_const(ids)) {
            const QString path = dir + u'/' + id;
            Folder folder;
            if (!validId(id) || !readFolder(path, folder).isEmpty())
                continue;
            QUrl picture;
            if (!folder.pictureName.isEmpty()) {
                const QString file = path + u'/' + folder.pictureName;
                picture = urlOf(file);
                // A replaced picture has the same name; without a version the old one would stay on screen.
                if (own)
                    picture.setQuery(u"v="_s + QString::number(QFileInfo(file).lastModified().toMSecsSinceEpoch()));
            }
            found.append(QVariantMap{
                {u"key"_s, own ? u"own:"_s + id : id},
                {u"id"_s, id},
                {u"own"_s, own},
                {u"text"_s, QString::fromUtf8(folder.json)},
                {u"background"_s, picture.toString()},
            });
        }
    };
    add(m_shippedDir, false);
    add(m_ownDir, true);
    m_themes = found;
    Q_EMIT themesChanged();
}

QVariantMap ThemeStore::save(const QString &name, const QString &author, const QVariantMap &look, bool replace)
{
    const QString title = name.trimmed();
    if (title.isEmpty())
        return failed(u"The theme needs a name."_s);
    QVariantMap style = look.value(u"style"_s).toMap();
    const QString source = pathOf(QUrl(style.value(u"background"_s).toString()));
    QByteArray picture;
    QString pictureName;
    // A picture that has been moved or deleted since is no longer part of the look.
    if (!source.isEmpty() && QFile::exists(source)) {
        QString suffix;
        const QString error = readPicture(source, picture, suffix);
        if (!error.isEmpty())
            return failed(error);
        pictureName = u"background."_s + suffix;
    }
    style.insert(u"background"_s, pictureName);
    const QJsonObject json{
        {u"name"_s, title},
        {u"author"_s, author.trimmed()},
        {u"style"_s, QJsonObject::fromVariantMap(style)},
        {u"shape"_s, QJsonObject::fromVariantMap(look.value(u"shape"_s).toMap())},
    };
    return write(idFor(title), QJsonDocument(json).toJson(), pictureName, picture, replace);
}

QVariantMap ThemeStore::importFolder(const QUrl &folder, bool replace)
{
    const QString path = QDir::cleanPath(folder.toLocalFile());
    Folder read;
    const QString error = readFolder(path, read);
    if (!error.isEmpty())
        return failed(error);
    return write(idFor(QFileInfo(path).fileName()), read.json, read.pictureName, read.picture, replace);
}

// The new folder is complete before it takes the old one's place, so a full disk never leaves half a theme.
QVariantMap ThemeStore::write(const QString &id, const QByteArray &json, const QString &pictureName, const QByteArray &picture, bool replace)
{
    const QString target = m_ownDir + u'/' + id;
    const bool exists = QFileInfo::exists(target);
    if (exists && !replace)
        return {{u"key"_s, u"own:"_s + id}, {u"error"_s, QString()}, {u"exists"_s, true}};
    const QString error = u"The theme can't be saved in "_s + m_ownDir + u'.';
    QDir dir;
    if (!dir.mkpath(m_ownDir))
        return failed(error);
    QTemporaryDir work(m_ownDir + u"/.new-XXXXXX"_s);
    const QString fresh = work.filePath(u"new"_s), old = work.filePath(u"old"_s);
    if (!work.isValid() || !dir.mkdir(fresh) || !put(fresh + u"/theme.json"_s, json)
        || (!pictureName.isEmpty() && !put(fresh + u'/' + pictureName, picture)))
        return failed(error);
    if (exists && !dir.rename(target, old))
        return failed(error);
    if (!dir.rename(fresh, target)) {
        if (exists && !dir.rename(old, target))
            work.setAutoRemove(false);
        return failed(error);
    }
    scan();
    return {{u"key"_s, u"own:"_s + id}, {u"error"_s, QString()}, {u"exists"_s, false}};
}

QString ThemeStore::remove(const QString &id)
{
    const QString path = m_ownDir + u'/' + id;
    if (!validId(id) || !QFileInfo::exists(path))
        return u"There is no such theme."_s;
    // A linked folder belongs to somewhere else; only the link goes.
    const bool gone = QFileInfo(path).isSymLink() ? QFile::remove(path) : QDir(path).removeRecursively();
    scan();
    return gone ? QString() : u"The theme can't be deleted."_s;
}

QUrl ThemeStore::folderUrl(const QString &id) const
{
    return validId(id) ? QUrl::fromLocalFile(m_ownDir + u'/' + id) : QUrl();
}

QString ThemeStore::checkPicture(const QUrl &file) const
{
    QByteArray data;
    QString suffix;
    return readPicture(pathOf(file), data, suffix);
}
