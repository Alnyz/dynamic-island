#include "blursettings.h"

#include <KConfig>
#include <KConfigGroup>
#include <QSignalSpy>
#include <QTemporaryDir>
#include <QTest>

class TestBlurSettings : public QObject
{
    Q_OBJECT

private Q_SLOTS:
    void groups()
    {
        QCOMPARE(BlurSettings::groupFor(QStringLiteral("better_blur_dx")), QStringLiteral("Effect-better-blur-dx"));
        QCOMPARE(BlurSettings::groupFor(QStringLiteral("blur")), QStringLiteral("Effect-blur"));
        QCOMPARE(BlurSettings::groupFor(QStringLiteral("forceblur")), QStringLiteral("Effect-forceblur"));
    }

    void readsDefaultAndWritesClamped()
    {
        QTemporaryDir dir;
        const QString file = dir.filePath(QStringLiteral("kwinrc"));
        BlurSettings s(file, QStringLiteral("better_blur_dx"), dir.filePath(QStringLiteral("island.conf")));
        QCOMPARE(s.strength(), BlurSettings::kDefaultStrength);
        QSignalSpy changed(&s, &BlurSettings::changed);
        s.setStrength(5);
        QCOMPARE(s.strength(), 5);
        QCOMPARE(changed.count(), 1);
        // Written where the effect reads it, leaving other keys alone.
        KConfig config(file, KConfig::SimpleConfig);
        QCOMPARE(config.group(QStringLiteral("Effect-better-blur-dx")).readEntry("BlurStrength", 0), 5);
        s.setStrength(40);
        QCOMPARE(s.strength(), 15);
        s.setStrength(0);
        QCOMPARE(s.strength(), 1);
        // Same value: no change signal.
        const int before = changed.count();
        s.setStrength(1);
        QCOMPARE(changed.count(), before);
    }

    void keepsOtherSettings()
    {
        QTemporaryDir dir;
        const QString file = dir.filePath(QStringLiteral("kwinrc"));
        {
            KConfig config(file, KConfig::SimpleConfig);
            config.group(QStringLiteral("Effect-better-blur-dx")).writeEntry("NoiseStrength", 3);
            config.group(QStringLiteral("Plugins")).writeEntry("better_blur_dxEnabled", true);
            config.sync();
        }
        BlurSettings s(file, QStringLiteral("better_blur_dx"), dir.filePath(QStringLiteral("island.conf")));
        s.setStrength(8);
        KConfig config(file, KConfig::SimpleConfig);
        QCOMPARE(config.group(QStringLiteral("Effect-better-blur-dx")).readEntry("NoiseStrength", 0), 3);
        QCOMPARE(config.group(QStringLiteral("Plugins")).readEntry("better_blur_dxEnabled", false), true);
    }

    void refraction()
    {
        QTemporaryDir dir;
        const QString file = dir.filePath(QStringLiteral("kwinrc"));
        const auto read = [&](const char *key) {
            KConfig config(file, KConfig::SimpleConfig);
            return config.group(QStringLiteral("Effect-better-blur-dx")).readEntry(key, -1);
        };
        BlurSettings s(file, QStringLiteral("better_blur_dx"), dir.filePath(QStringLiteral("island.conf")));
        QVERIFY(s.canRefract() && !s.refraction());
        s.setRefraction(true);
        QVERIFY(s.refraction());
        QCOMPARE(read("RefractionStrength"), BlurSettings::kRefractionStrength);
        // The blur strength is the user's; it stays as it was.
        QCOMPARE(read("BlurStrength"), -1);
        QVERIFY(BlurSettings(file, QStringLiteral("better_blur_dx"), dir.filePath(QStringLiteral("island.conf"))).refraction());
        // Nothing was set before, so nothing is left behind.
        s.setRefraction(false);
        QCOMPARE(read("RefractionStrength"), -1);
        QCOMPARE(read("RefractionEdgeSize"), -1);
        // KWin's own blur has no lens.
        BlurSettings plain(file, QStringLiteral("blur"), dir.filePath(QStringLiteral("island.conf")));
        plain.setRefraction(true);
        QVERIFY(!plain.canRefract() && !plain.refraction());
    }

    // A lens the user set up in KWin's settings survives the switch, also when the island restarts in between.
    void refractionKeepsTheUsersOwn_data()
    {
        QTest::addColumn<int>("strength");
        QTest::newRow("lens on") << 4;
        QTest::newRow("lens off, edge chosen") << 0;
    }
    void refractionKeepsTheUsersOwn()
    {
        QFETCH(int, strength);
        QTemporaryDir dir;
        const QString file = dir.filePath(QStringLiteral("kwinrc"));
        const auto values = [&] {
            KConfig config(file, KConfig::SimpleConfig);
            const KConfigGroup group = config.group(QStringLiteral("Effect-better-blur-dx"));
            return QList<int>{group.readEntry("RefractionStrength", -1), group.readEntry("RefractionEdgeSize", -1), group.readEntry("RefractionRGBFringing", -1)};
        };
        {
            KConfig config(file, KConfig::SimpleConfig);
            KConfigGroup group = config.group(QStringLiteral("Effect-better-blur-dx"));
            group.writeEntry("RefractionStrength", strength);
            group.writeEntry("RefractionEdgeSize", 25);
            config.sync();
        }
        const QList<int> own{strength, 25, -1};
        const bool on = strength > 0;
        for (const bool to : {!on, on, !on, on}) {
            BlurSettings s(file, QStringLiteral("better_blur_dx"), dir.filePath(QStringLiteral("island.conf")));
            s.setRefraction(to);
            QCOMPARE(s.refraction(), to);
            QCOMPARE(values().first() > 0, to);
            if (to == on)
                QCOMPARE(values(), own);
        }
    }

    void noEffectDoesNothing()
    {
        QTemporaryDir dir;
        const QString file = dir.filePath(QStringLiteral("kwinrc"));
        BlurSettings s(file, QString(), dir.filePath(QStringLiteral("island.conf")));
        s.setStrength(3);
        QVERIFY(!QFile::exists(file));
        QCOMPARE(s.strength(), BlurSettings::kDefaultStrength);
    }
};

QTEST_GUILESS_MAIN(TestBlurSettings)
#include "tst_blursettings.moc"
