#pragma once

#include <QObject>
#include <QUrl>
#include <QVariantList>
#include <qqmlintegration.h>

// Themes: a folder each, with theme.json and maybe a picture. The shipped ones are built into the app;
// the user's own are in ~/.local/share/dynamic-island/themes. Values are checked in QML (L.parseTheme);
// this looks after the folders and pictures, which may come from strangers.
class ThemeStore : public QObject
{
    Q_OBJECT
    QML_ELEMENT

    // {key, id, own, text (theme.json), background (URL or "")}. Default and Frosted Glass first, the user's own last.
    Q_PROPERTY(QVariantList themes READ themes NOTIFY themesChanged)

public:
    explicit ThemeStore(QObject *parent = nullptr);
    ThemeStore(const QString &shippedDir, const QString &ownDir, QObject *parent = nullptr);

    static constexpr qint64 kMaxPictureBytes = 2 * 1024 * 1024;
    static constexpr int kMaxPictureSide = 2560;
    static constexpr qint64 kMaxJsonBytes = 64 * 1024;

    QVariantList themes() const { return m_themes; }

    // Both give {key, error, exists}. exists: the user has a theme there already and replace is false,
    // so nothing was written.
    Q_INVOKABLE QVariantMap save(const QString &name, const QString &author, const QVariantMap &look, bool replace);
    Q_INVOKABLE QVariantMap importFolder(const QUrl &folder, bool replace);
    // An error for the user, or "".
    Q_INVOKABLE QString remove(const QString &id);
    Q_INVOKABLE QUrl folderUrl(const QString &id) const;
    Q_INVOKABLE QString checkPicture(const QUrl &file) const;

Q_SIGNALS:
    void themesChanged();

private:
    void scan();
    QVariantMap write(const QString &id, const QByteArray &json, const QString &pictureName, const QByteArray &picture, bool replace);

    QString m_shippedDir;
    QString m_ownDir;
    QVariantList m_themes;
};
