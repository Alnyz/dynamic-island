#include "systemstats.h"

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
