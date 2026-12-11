#include "systemstats.h"

#include <QStandardPaths>
#include <QTest>

class TestSystemStats : public QObject
{
    Q_OBJECT

private Q_SLOTS:
    void testProcStat()
    {
        const auto a = SystemStats::parseProcStat("cpu  100 0 50 800 50 0 0 0 0 0\ncpu0 1 2 3 4\n");
        QCOMPARE(a.total, 1000);
        QCOMPARE(a.busy, 150); // busy excludes idle (800) and iowait (50)
        const auto b = SystemStats::parseProcStat("cpu  200 0 100 1100 100 0 0 0 0 0\n");
        QCOMPARE(SystemStats::cpuPercent(a, b), 30); // 150 busy of 500
        QCOMPARE(SystemStats::cpuPercent(b, b), -1);
    }

    void testBatteryWatts()
    {
        QCOMPARE(SystemStats::parseBatteryWatts("9400000", "", ""), 9.4);
        QVERIFY(qAbs(SystemStats::parseBatteryWatts("", "711000", "12158000") - 8.644) < 0.01); // Ali's laptop
        QCOMPARE(SystemStats::parseBatteryWatts("", "", ""), -1.0);
    }

    void testVirtualNet()
    {
        for (auto n : {"lo", "tailscale0", "docker0", "veth12ab", "virbr0", "br-1a2b"})
            QVERIFY(SystemStats::isVirtualNet(n));
        for (auto n : {"wlan0", "enp3s0", "wlp2s0"})
            QVERIFY(!SystemStats::isVirtualNet(n));
    }

    void testAppKey()
    {
        QCOMPARE(SystemStats::appKey("0::/user.slice/u/user@1000.service/app.slice/app-brave\\x2dbrowser-233071.scope\n", "/opt/brave/brave"), "app:brave-browser");
        QCOMPARE(SystemStats::appKey("0::/user.slice/user-1000.slice/user@1000.service/app.slice/app-org.chromium.Chromium-167131.scope\n", "/usr/lib/brave/brave"), "app:org.chromium.Chromium");
        QCOMPARE(SystemStats::appKey("0::/user.slice/u/user@1000.service/app.slice/app-org.kde.konsole-3259164.scope/main.scope\n", "/usr/bin/konsole"), "app:org.kde.konsole");
        QCOMPARE(SystemStats::appKey("0::/user.slice/u/user@1000.service/app.slice/app-org.kde.kdeconnect.daemon@autostart.service\n", "/x"), "app:org.kde.kdeconnect.daemon");
        QCOMPARE(SystemStats::appKey("0::/user.slice/u/user@1000.service/session.slice/plasma-kwin_wayland.service\n", "/usr/bin/kwin_wayland"), "desktop:plasma-kwin_wayland.service");
        QCOMPARE(SystemStats::appKey("0::/user.slice/u/user@1000.service/session.slice/wireplumber.service\n", "/usr/bin/wireplumber"), "desktop:sound");
        QCOMPARE(SystemStats::appKey("0::/user.slice/user-1000.slice/session-2.scope\n", "/usr/bin/python3"), "desktop:/usr/bin/python3");
        QCOMPARE(SystemStats::appKey("0::/user.slice/user-1000.slice/user@1000.service/init.scope\n", "/usr/lib/systemd/systemd"), "desktop:/usr/lib/systemd/systemd");
        QCOMPARE(SystemStats::appKey("0::/user.slice/user-1000.slice/user@1000.service/background.slice/plasma-krunner.service\n", "/usr/bin/krunner"), "desktop:/usr/bin/krunner");
        QCOMPARE(SystemStats::appKey("0::/user.slice/user-1000.slice/user@1000.service/app.slice/some.service\n", "/usr/bin/python3"), "exe:/usr/bin/python3");
    }
    void testDesktopName()
    {
        QCOMPARE(SystemStats::desktopName("desktop:plasma-kwin_wayland.service"), "Window manager");
        QCOMPARE(SystemStats::desktopName("desktop:plasma-plasmashell.service"), "Plasma desktop");
        QCOMPARE(SystemStats::desktopName("desktop:sound"), "Sound");
        QCOMPARE(SystemStats::desktopName("desktop:plasma-kded6.service"), "kded6");
    }
    void testProcTicks()
    {
        QCOMPARE(SystemStats::parseProcTicks("123 (Web Content) S 1 2 3 4 5 6 7 8 9 10 250 50 0 0 20 0"), 300);
        QCOMPARE(SystemStats::parseProcTicks(""), -1);
    }
    void testAppPercent()
    {
        QCOMPARE(SystemStats::appPercent(160, 2.0, 8, 100), 10);
        QCOMPARE(SystemStats::appPercent(-5, 2.0, 8, 100), 0);
    }
    void testQuitRefusesDesktop()
    {
        SystemStats s;
        QVERIFY(!s.quitApp("desktop:sound"));
        QVERIFY(!s.quitApp("app:does.not.exist"));
    }
    void testTopApps()
    {
        SystemStats s;
        s.sample();
        s.sample();
        s.sample();
        const auto apps = s.property("topApps").toList();
        QVERIFY(apps.size() <= 3);
        QVERIFY(!apps.isEmpty());
        QVERIFY(apps.first().toMap().value("cpu").toInt() >= 0);
    }

    void testHasMonitor()
    {
        SystemStats s;
        QCOMPARE(s.property("hasMonitor").toBool(), !QStandardPaths::findExecutable("plasma-systemmonitor").isEmpty());
    }

    void testUptime() { QCOMPARE(SystemStats::parseUptime("273600.52 1000.0\n"), 273600.52); }

    void testSampleKeepsThirtyAndResets()
    {
        SystemStats s;
        QCOMPARE(s.property("cpuPercent").toInt(), -1);
        for (int i = 0; i < 35; ++i)
            s.sample();
        QCOMPARE(s.property("useHistory").value<QList<int>>().size(), 30);
        QVERIFY(s.property("memTotal").toLongLong() > 0);
        s.reset();
        QVERIFY(s.property("useHistory").value<QList<int>>().isEmpty());
        QCOMPARE(s.property("rxRate").toDouble(), -1.0);
    }
};

QTEST_GUILESS_MAIN(TestSystemStats)
#include "tst_systemstats.moc"
