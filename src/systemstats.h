#pragma once

#include <QElapsedTimer>
#include <QHash>
#include <QList>
#include <QObject>
#include <QString>
#include <QVariantList>
#include <qqmlintegration.h>

// Whole-system numbers for the System tab. Reads nothing until QML calls sample(); the tab owns the timer.
class SystemStats : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

    // -1 until two samples.
    Q_PROPERTY(int cpuPercent MEMBER m_cpuPercent NOTIFY changed)
    Q_PROPERTY(int cpuTemp MEMBER m_cpuTemp NOTIFY changed)
    // Last 30 samples, oldest first; temperature entries may be -1.
    Q_PROPERTY(QList<int> useHistory MEMBER m_useHistory NOTIFY changed)
    Q_PROPERTY(QList<int> tempHistory MEMBER m_tempHistory NOTIFY changed)
    Q_PROPERTY(int threads MEMBER m_threads NOTIFY changed)
    Q_PROPERTY(double clockGHz MEMBER m_clockGHz NOTIFY changed)
    Q_PROPERTY(qint64 uptimeSeconds MEMBER m_uptimeSeconds NOTIFY changed)
    Q_PROPERTY(qint64 memUsed MEMBER m_memUsed NOTIFY changed)
    Q_PROPERTY(qint64 memTotal MEMBER m_memTotal NOTIFY changed)
    // -1 hides the row.
    Q_PROPERTY(int gpuPercent MEMBER m_gpuPercent NOTIFY changed)
    Q_PROPERTY(int gpuTemp MEMBER m_gpuTemp NOTIFY changed)
    Q_PROPERTY(qint64 diskFree MEMBER m_diskFree NOTIFY changed)
    Q_PROPERTY(qint64 diskTotal MEMBER m_diskTotal NOTIFY changed)
    // -1 hides the row (no battery).
    Q_PROPERTY(int batteryPercent MEMBER m_batteryPercent NOTIFY changed)
    Q_PROPERTY(bool charging MEMBER m_charging NOTIFY changed)
    Q_PROPERTY(double batteryWatts MEMBER m_batteryWatts NOTIFY changed)
    Q_PROPERTY(int batteryMinutes MEMBER m_batteryMinutes NOTIFY changed)
    // Bytes per second, -1 until two samples.
    Q_PROPERTY(double rxRate MEMBER m_rxRate NOTIFY changed)
    Q_PROPERTY(double txRate MEMBER m_txRate NOTIFY changed)
    Q_PROPERTY(QString networkName MEMBER m_networkName NOTIFY changed)
    // Up to 3 of { key, name, icon, cpu (-1 until two samples), memory (bytes, resident minus shared), quittable }, busiest first.
    Q_PROPERTY(QVariantList topApps MEMBER m_topApps NOTIFY changed)
    Q_PROPERTY(bool hasMonitor READ hasMonitor CONSTANT)

public:
    struct CpuTimes {
        qint64 busy = 0;
        qint64 total = 0;
    };

    explicit SystemStats(QObject *parent = nullptr) : QObject(parent) {}

    // The aggregate "cpu " line; busy leaves out idle and iowait.
    static CpuTimes parseProcStat(const QString &stat);
    // -1 if no time passed between the two readings.
    static int cpuPercent(CpuTimes before, CpuTimes after);
    // Watts from power_now (µW), else current_now (µA) times voltage_now (µV); -1 when neither is readable.
    static double parseBatteryWatts(const QString &powerNow, const QString &currentNow, const QString &voltageNow);
    // Loopback, VPN, bridge and container interfaces; their bytes would double count or aren't the user's traffic.
    static bool isVirtualNet(const QString &iface);
    static double parseUptime(const QString &uptime);

    // Group key from a /proc/[pid]/cgroup text: app:<desktop id>, desktop:<part> or exe:<path>.
    static QString appKey(const QString &cgroupText, const QString &exePath);
    static QString desktopName(const QString &key);
    // utime + stime of a /proc/[pid]/stat line; -1 on bad input.
    static qint64 parseProcTicks(const QString &statText);
    // Share of the whole machine (all threads), never negative.
    static int appPercent(qint64 ticksDelta, double seconds, int threads, long hz);

    static bool hasMonitor();
    Q_INVOKABLE void openMonitor();
    Q_INVOKABLE void sample();
    // SIGTERM to the user's own processes in that group; false for desktop parts and unknown keys.
    Q_INVOKABLE bool quitApp(const QString &key);
    // Wi-Fi name, "Wired" or "Offline"; asks nmcli without blocking.
    Q_INVOKABLE void refreshNetworkName();
    // Forget history and the previous readings; the tab closed.
    Q_INVOKABLE void reset();

Q_SIGNALS:
    void changed();

private:
    void sampleApps();
    int m_cpuPercent = -1;
    int m_cpuTemp = -1;
    QList<int> m_useHistory;
    QList<int> m_tempHistory;
    int m_threads = 0;
    double m_clockGHz = 0;
    qint64 m_uptimeSeconds = 0;
    qint64 m_memUsed = 0;
    qint64 m_memTotal = 0;
    int m_gpuPercent = -1;
    int m_gpuTemp = -1;
    qint64 m_diskFree = 0;
    qint64 m_diskTotal = 0;
    int m_batteryPercent = -1;
    bool m_charging = false;
    double m_batteryWatts = -1;
    int m_batteryMinutes = -1;
    double m_rxRate = -1;
    double m_txRate = -1;
    QString m_networkName;
    QVariantList m_topApps;
    int m_sampleCount = 0;
    QHash<qint64, qint64> m_prevTicks;
    QHash<QString, QList<qint64>> m_groupPids;
    QHash<QString, QPair<QString, QString>> m_appLabels; // key -> name, icon
    QElapsedTimer m_appClock;
    bool m_havePrevApps = false;

    CpuTimes m_prevCpu;
    bool m_havePrevCpu = false;
    qint64 m_prevRx = 0;
    qint64 m_prevTx = 0;
    bool m_havePrevNet = false;
    QElapsedTimer m_netClock;
};
