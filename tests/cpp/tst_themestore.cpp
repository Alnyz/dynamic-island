#include "themestore.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QImage>
#include <QJsonDocument>
#include <QJsonObject>
#include <QRegularExpression>
#include <QTemporaryDir>
#include <QTest>
#include <unistd.h>

using namespace Qt::StringLiterals;

class TestThemeStore : public QObject
{
    Q_OBJECT

    static void put(const QString &path, const QByteArray &data)
    {
        QDir().mkpath(QFileInfo(path).path());
        QFile f(path);
        QVERIFY(f.open(QIODevice::WriteOnly));
        f.write(data);
    }
    static void picture(const QString &path, int width = 40, int height = 20, const char *format = "PNG")
    {
        QDir().mkpath(QFileInfo(path).path());
        QImage img(width, height, QImage::Format_RGB32);
        img.fill(Qt::red);
        QVERIFY(img.save(path, format));
    }
    static QVariantMap look(const QString &background = {})
    {
        return {{u"style"_s, QVariantMap{{u"accent"_s, u"#88c0d0"_s}, {u"background"_s, background}}},
                {u"shape"_s, QVariantMap{{u"radius"_s, 4}}}};
    }
    static QStringList keys(const ThemeStore &store)
    {
        QStringList out;
        for (const QVariant &s : store.themes())
            out << s.toMap().value(u"key"_s).toString();
        return out;
    }
    static QVariantMap theme(const ThemeStore &store, const QString &key)
    {
        for (const QVariant &s : store.themes())
            if (s.toMap().value(u"key"_s).toString() == key)
                return s.toMap();
        return {};
    }
    static QImage background(const ThemeStore &store, const QString &key)
    {
        return QImage(QUrl(theme(store, key).value(u"background"_s).toString()).toLocalFile());
    }
    static QByteArray read(const QString &path)
    {
        QFile f(path);
        return f.open(QIODevice::ReadOnly) ? f.readAll() : QByteArray();
    }

private Q_SLOTS:
    void testListsShippedThenOwn()
    {
        QTemporaryDir dir;
        for (const auto &id : {"nord", "frosted-glass", "default"})
            put(dir.filePath(u"shipped/"_s + QLatin1StringView(id) + u"/theme.json"_s), "{\"name\":\"x\"}");
        put(dir.filePath(u"own/nord/theme.json"_s), "{\"name\":\"Mine\"}");
        ThemeStore store(dir.filePath(u"shipped"_s), dir.filePath(u"own"_s));
        QCOMPARE(keys(store), QStringList({u"default"_s, u"frosted-glass"_s, u"nord"_s, u"own:nord"_s}));
        const QVariantMap own = theme(store, u"own:nord"_s);
        QCOMPARE(own.value(u"own"_s).toBool(), true);
        QCOMPARE(own.value(u"id"_s).toString(), u"nord"_s);
        QCOMPARE(own.value(u"text"_s).toString(), u"{\"name\":\"Mine\"}"_s);
        QCOMPARE(own.value(u"background"_s).toString(), QString());
    }

    void testSaveWritesAndLists()
    {
        QTemporaryDir dir;
        picture(dir.filePath(u"sea.jpg"_s), 40, 20, "PNG");
        ThemeStore store(QString(), dir.filePath(u"own"_s));
        const QVariantMap r = store.save(u"My Nord!"_s, u"Someone"_s, look(QUrl::fromLocalFile(dir.filePath(u"sea.jpg"_s)).toString()), false);
        QCOMPARE(r.value(u"error"_s).toString(), QString());
        QCOMPARE(r.value(u"key"_s).toString(), u"own:my-nord"_s);
        const QJsonObject o = QJsonDocument::fromJson(read(dir.filePath(u"own/my-nord/theme.json"_s))).object();
        QCOMPARE(o.keys(), QStringList({u"author"_s, u"name"_s, u"shape"_s, u"style"_s}));
        QCOMPARE(o.value(u"name"_s).toString(), u"My Nord!"_s);
        QCOMPARE(o.value(u"author"_s).toString(), u"Someone"_s);
        QCOMPARE(o.value(u"shape"_s).toObject().value(u"radius"_s).toInt(), 4);
        // Named by what it is, not by what it was called.
        QCOMPARE(o.value(u"style"_s).toObject().value(u"background"_s).toString(), u"background.png"_s);
        QCOMPARE(background(store, u"own:my-nord"_s).width(), 40);
        QCOMPARE(store.folderUrl(u"my-nord"_s), QUrl::fromLocalFile(dir.filePath(u"own/my-nord"_s)));
    }

    void testSaveWithoutPicture()
    {
        QTemporaryDir dir;
        ThemeStore store(QString(), dir.filePath(u"own"_s));
        store.save(u"Plain"_s, QString(), look(), false);
        QCOMPARE(QDir(dir.filePath(u"own/plain"_s)).entryList(QDir::Files | QDir::Hidden), QStringList({u"theme.json"_s}));
        QCOMPARE(QDir(dir.filePath(u"own"_s)).entryList(QDir::Dirs | QDir::Hidden | QDir::NoDotAndDotDot), QStringList({u"plain"_s}));
    }

    void testSaveWithMissingPicture()
    {
        QTemporaryDir dir;
        ThemeStore store(QString(), dir.filePath(u"own"_s));
        const QVariantMap r = store.save(u"Gone"_s, QString(), look(u"file:///nowhere/gone.png"_s), false);
        QCOMPARE(r.value(u"error"_s).toString(), QString());
        QCOMPARE(theme(store, u"own:gone"_s).value(u"background"_s).toString(), QString());
    }

    void testSaveOverItselfKeepsPicture()
    {
        QTemporaryDir dir;
        picture(dir.filePath(u"sea.png"_s));
        ThemeStore store(QString(), dir.filePath(u"own"_s));
        store.save(u"Sea"_s, QString(), look(QUrl::fromLocalFile(dir.filePath(u"sea.png"_s)).toString()), false);
        const QString own = theme(store, u"own:sea"_s).value(u"background"_s).toString();
        QVERIFY(!own.isEmpty());
        QCOMPARE(store.save(u"Sea"_s, QString(), look(own), true).value(u"error"_s).toString(), QString());
        QCOMPARE(background(store, u"own:sea"_s).width(), 40);
    }

    // The same address would leave the old picture on screen.
    void testReplacedPictureGetsANewAddress()
    {
        QTemporaryDir dir;
        ThemeStore store(QString(), dir.filePath(u"own"_s));
        picture(dir.filePath(u"a.png"_s), 40);
        picture(dir.filePath(u"b.png"_s), 60);
        store.save(u"Sea"_s, QString(), look(QUrl::fromLocalFile(dir.filePath(u"a.png"_s)).toString()), false);
        const QString first = theme(store, u"own:sea"_s).value(u"background"_s).toString();
        QTest::qWait(20);
        store.save(u"Sea"_s, QString(), look(QUrl::fromLocalFile(dir.filePath(u"b.png"_s)).toString()), true);
        const QString second = theme(store, u"own:sea"_s).value(u"background"_s).toString();
        QVERIFY(first != second);
        QCOMPARE(background(store, u"own:sea"_s).width(), 60);
    }

    void testSaveFromShippedPicture()
    {
        QTemporaryDir dir;
        picture(dir.filePath(u"shipped/sea/background.png"_s));
        put(dir.filePath(u"shipped/sea/theme.json"_s), "{\"name\":\"Sea\",\"style\":{\"background\":\"background.png\"}}");
        // Pictures built into the app are read-only.
        QFile::setPermissions(dir.filePath(u"shipped/sea/background.png"_s), QFileDevice::ReadOwner);
        ThemeStore store(dir.filePath(u"shipped"_s), dir.filePath(u"own"_s));
        store.save(u"Mine"_s, QString(), look(theme(store, u"sea"_s).value(u"background"_s).toString()), false);
        QCOMPARE(background(store, u"own:mine"_s).width(), 40);
        QVERIFY(QFileInfo(dir.filePath(u"own/mine/background.png"_s)).permissions() & QFileDevice::WriteOwner);
    }

    void testNameWithoutLatinLetters()
    {
        QTemporaryDir dir;
        ThemeStore store(QString(), dir.filePath(u"own"_s));
        store.save(u"夜"_s, QString(), look(), false);
        store.save(u"昼"_s, QString(), look(), false);
        QCOMPARE(store.themes().size(), 2);
        for (const QVariant &s : store.themes())
            QVERIFY(QRegularExpression(u"^[a-z0-9-]+$"_s).match(s.toMap().value(u"id"_s).toString()).hasMatch());
    }

    void testExistingIdNeedsReplace()
    {
        QTemporaryDir dir;
        ThemeStore store(QString(), dir.filePath(u"own"_s));
        store.save(u"Sea"_s, u"first"_s, look(), false);
        const QByteArray before = read(dir.filePath(u"own/sea/theme.json"_s));
        const QVariantMap r = store.save(u"Sea"_s, u"second"_s, look(), false);
        QCOMPARE(r.value(u"exists"_s).toBool(), true);
        QCOMPARE(read(dir.filePath(u"own/sea/theme.json"_s)), before);
        const QVariantMap again = store.save(u"Sea"_s, u"second"_s, look(), true);
        QCOMPARE(again.value(u"exists"_s).toBool(), false);
        QVERIFY(read(dir.filePath(u"own/sea/theme.json"_s)).contains("second"));
        QCOMPARE(QDir(dir.filePath(u"own"_s)).entryList(QDir::Dirs | QDir::Hidden | QDir::NoDotAndDotDot), QStringList({u"sea"_s}));
    }

    void testImportCopiesOnlyThemeFiles()
    {
        QTemporaryDir dir;
        put(dir.filePath(u"in/Deep Sea/theme.json"_s), "{\"name\":\"Deep\",\"style\":{\"background\":\"sea.png\"}}");
        put(dir.filePath(u"in/Deep Sea/run.sh"_s), "echo hi");
        picture(dir.filePath(u"in/Deep Sea/sea.png"_s));
        ThemeStore store(QString(), dir.filePath(u"own"_s));
        const QVariantMap r = store.importFolder(QUrl::fromLocalFile(dir.filePath(u"in/Deep Sea"_s)), false);
        QCOMPARE(r.value(u"error"_s).toString(), QString());
        QCOMPARE(r.value(u"key"_s).toString(), u"own:deep-sea"_s);
        QCOMPARE(QDir(dir.filePath(u"own/deep-sea"_s)).entryList(QDir::Files), QStringList({u"sea.png"_s, u"theme.json"_s}));
        QCOMPARE(background(store, u"own:deep-sea"_s).width(), 40);
        QCOMPARE(store.importFolder(QUrl::fromLocalFile(dir.filePath(u"in/Deep Sea"_s)), false).value(u"exists"_s).toBool(), true);
    }

    void testImportRefuses_data()
    {
        QTest::addColumn<QString>("what");
        for (const char *row : {"no json", "broken json", "no name", "big json", "parent", "absolute", "subfolder", "missing", "link", "json link",
                                "text", "gif", "heavy", "wide"})
            QTest::newRow(row) << QString::fromLatin1(row);
    }
    void testImportRefuses()
    {
        QFETCH(QString, what);
        QTemporaryDir dir;
        const QString in = dir.filePath(u"in/x"_s);
        const auto json = [&](const QString &background) {
            put(in + u"/theme.json"_s, QJsonDocument(QJsonObject{{u"name"_s, u"X"_s}, {u"style"_s, QJsonObject{{u"background"_s, background}}}}).toJson());
        };
        QDir().mkpath(in);
        picture(dir.filePath(u"in/x.png"_s));
        if (what == u"broken json") {
            put(in + u"/theme.json"_s, "{");
        } else if (what == u"no name") {
            put(in + u"/theme.json"_s, "{\"style\":{}}");
        } else if (what == u"big json") {
            put(in + u"/theme.json"_s, "{\"name\":\"X\"}" + QByteArray(65536, ' '));
        } else if (what == u"parent") {
            json(u"../x.png"_s);
        } else if (what == u"absolute") {
            json(dir.filePath(u"in/x.png"_s));
        } else if (what == u"subfolder") {
            picture(in + u"/sub/x.png"_s);
            json(u"sub/x.png"_s);
        } else if (what == u"missing") {
            json(u"x.png"_s);
        } else if (what == u"link") {
            QVERIFY(QFile::link(dir.filePath(u"in/x.png"_s), in + u"/x.png"_s));
            json(u"x.png"_s);
        } else if (what == u"json link") {
            put(dir.filePath(u"in/other.json"_s), "{\"name\":\"X\"}");
            QVERIFY(QFile::link(dir.filePath(u"in/other.json"_s), in + u"/theme.json"_s));
        } else if (what == u"text") {
            put(in + u"/x.png"_s, "hello");
            json(u"x.png"_s);
        } else if (what == u"gif") {
            put(in + u"/x.png"_s, QByteArray::fromBase64("R0lGODlhAQABAIAAAAAAAP///yH5BAEAAAAALAAAAAABAAEAAAIBRAA7"));
            json(u"x.png"_s);
        } else if (what == u"heavy") {
            picture(in + u"/x.png"_s);
            QFile f(in + u"/x.png"_s);
            QVERIFY(f.open(QIODevice::Append));
            f.write(QByteArray(2 * 1024 * 1024, 'x'));
            f.close();
            json(u"x.png"_s);
        } else if (what == u"wide") {
            picture(in + u"/x.png"_s, 2561, 4);
            json(u"x.png"_s);
        }
        ThemeStore store(QString(), dir.filePath(u"own"_s));
        const QVariantMap r = store.importFolder(QUrl::fromLocalFile(in), false);
        QVERIFY(!r.value(u"error"_s).toString().isEmpty());
        QVERIFY(store.themes().isEmpty());
        QVERIFY(QDir(dir.filePath(u"own"_s)).entryList(QDir::AllEntries | QDir::Hidden | QDir::NoDotAndDotDot).isEmpty());
    }

    void testBrokenOwnThemeIsLeftOut()
    {
        QTemporaryDir dir;
        put(dir.filePath(u"own/bad/theme.json"_s), "{");
        put(dir.filePath(u"own/good/theme.json"_s), "{\"name\":\"Good\"}");
        ThemeStore store(QString(), dir.filePath(u"own"_s));
        QCOMPARE(keys(store), QStringList({u"own:good"_s}));
    }

    void testRemoveStaysInside()
    {
        QTemporaryDir dir;
        put(dir.filePath(u"x/keep.txt"_s), "keep");
        put(dir.filePath(u"own/nord/theme.json"_s), "{\"name\":\"N\"}");
        put(dir.filePath(u"own/sea/theme.json"_s), "{\"name\":\"S\"}");
        ThemeStore store(QString(), dir.filePath(u"own"_s));
        for (const QString &id : {u"../x"_s, QString(), u"."_s, u".."_s})
            QVERIFY2(!store.remove(id).isEmpty(), qPrintable(id));
        QVERIFY(QFile::exists(dir.filePath(u"x/keep.txt"_s)));
        QCOMPARE(store.themes().size(), 2);
        QCOMPARE(store.remove(u"nord"_s), QString());
        QCOMPARE(keys(store), QStringList({u"own:sea"_s}));
        QVERIFY(!QFile::exists(dir.filePath(u"own/nord"_s)));
    }

    void testReadOnlyFolderSaysSo()
    {
        if (geteuid() == 0)
            QSKIP("root can write anywhere");
        QTemporaryDir dir;
        ThemeStore store(QString(), dir.filePath(u"own"_s));
        store.save(u"Sea"_s, u"first"_s, look(), false);
        const QByteArray before = read(dir.filePath(u"own/sea/theme.json"_s));
        QVERIFY(!before.isEmpty());
        QFile::setPermissions(dir.filePath(u"own"_s), QFileDevice::ReadOwner | QFileDevice::ExeOwner);
        QVERIFY(!store.save(u"Sea"_s, u"second"_s, look(), true).value(u"error"_s).toString().isEmpty());
        QVERIFY(!store.save(u"New"_s, QString(), look(), false).value(u"error"_s).toString().isEmpty());
        QCOMPARE(read(dir.filePath(u"own/sea/theme.json"_s)), before);
        QFile::setPermissions(dir.filePath(u"own"_s), QFileDevice::ReadOwner | QFileDevice::WriteOwner | QFileDevice::ExeOwner);
    }

    void testCheckPicture()
    {
        QTemporaryDir dir;
        picture(dir.filePath(u"ok.png"_s));
        picture(dir.filePath(u"wide.png"_s), 2561, 4);
        ThemeStore store(QString(), dir.filePath(u"own"_s));
        QCOMPARE(store.checkPicture(QUrl::fromLocalFile(dir.filePath(u"ok.png"_s))), QString());
        QVERIFY(!store.checkPicture(QUrl::fromLocalFile(dir.filePath(u"wide.png"_s))).isEmpty());
        QVERIFY(!store.checkPicture(QUrl(u"file:///nowhere/x.png"_s)).isEmpty());
    }

    void testShippedThemesLoad()
    {
        const QStringList folders = QDir(QStringLiteral(THEMES_DIR)).entryList(QDir::Dirs | QDir::NoDotAndDotDot, QDir::Name);
        QVERIFY(folders.size() >= 2);
        ThemeStore store(QStringLiteral(THEMES_DIR), QString());
        QStringList listed = keys(store);
        QCOMPARE(listed.first(), u"default"_s);
        listed.sort();
        QCOMPARE(listed, folders);
    }
};

QTEST_GUILESS_MAIN(TestThemeStore)
#include "tst_themestore.moc"
