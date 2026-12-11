#include "systemstats.h"

#include "systemstatus.h"

#include <QDir>
#include <QProcess>
#include <QStorageInfo>
#include <QThread>

namespace
{
constexpr int kHistory = 30;

QString read(const QString &path)
{
    return SystemStatus::readFile(path);
}

void push(QList<int> &history, int value)
{
    history.append(value);
    if (history.size() > kHistory)
        history.removeFirst();
}

QStringList dirs(const QString &path, const QString &glob)
{
    const QDir d(path);
    QStringList out;
    for (const QString &name : d.entryList({glob}, QDir::Dirs | QDir::NoDotAndDotDot))
        out.append(d.filePath(name) + QLatin1Char('/'));
    return out;
}
}

SystemStats::CpuTimes SystemStats::parseProcStat(const QString &stat)
{
    for (const QString &line : stat.split(QLatin1Char('\n'))) {
        if (!line.startsWith(QLatin1String("cpu ")))
            continue;
        const QStringList f = line.mid(4).simplified().split(QLatin1Char(' '));
        qint64 total = 0;
        // user..steal; guest time is already inside user.
        for (int i = 0; i < qMin<qsizetype>(8, f.size()); ++i)
            total += f[i].toLongLong();
        const qint64 idle = (f.size() > 3 ? f[3].toLongLong() : 0) + (f.size() > 4 ? f[4].toLongLong() : 0);
        return {total - idle, total};
    }
    return {};
}

int SystemStats::cpuPercent(CpuTimes before, CpuTimes after)
{
    const qint64 span = after.total - before.total;
    return span > 0 ? int(qRound(100.0 * (after.busy - before.busy) / span)) : -1;
}

double SystemStats::parseBatteryWatts(const QString &powerNow, const QString &currentNow, const QString &voltageNow)
{
    const qint64 power = powerNow.trimmed().toLongLong();
    if (power > 0)
        return power / 1e6;
    const qint64 current = qAbs(currentNow.trimmed().toLongLong());
    const qint64 voltage = voltageNow.trimmed().toLongLong();
    return current > 0 && voltage > 0 ? current * double(voltage) / 1e12 : -1;
}

bool SystemStats::isVirtualNet(const QString &iface)
{
    static const QStringList prefixes{QStringLiteral("tailscale"), QStringLiteral("docker"), QStringLiteral("veth"), QStringLiteral("virbr"),
                                      QStringLiteral("br-"), QStringLiteral("wg"), QStringLiteral("tun"), QStringLiteral("vnet")};
    if (iface == QLatin1String("lo"))
        return true;
    for (const QString &p : prefixes)
        if (iface.startsWith(p))
            return true;
    return false;
}

double SystemStats::parseUptime(const QString &uptime)
{
    return uptime.section(QLatin1Char(' '), 0, 0).toDouble();
}

void SystemStats::sample()
{
    // CPU use and its history.
    const CpuTimes cpu = parseProcStat(read(QStringLiteral("/proc/stat")));
    m_cpuPercent = m_havePrevCpu ? cpuPercent(m_prevCpu, cpu) : -1;
    m_prevCpu = cpu;
    m_havePrevCpu = true;
    m_cpuTemp = SystemStatus::readCpuTemperature();
    push(m_useHistory, qMax(m_cpuPercent, 0));
    push(m_tempHistory, m_cpuTemp);

    m_threads = QThread::idealThreadCount();
    qint64 kHz = 0;
    int cores = 0;
    for (const QString &d : dirs(QStringLiteral("/sys/devices/system/cpu"), QStringLiteral("cpu[0-9]*"))) {
        const qint64 f = read(d + QStringLiteral("cpufreq/scaling_cur_freq")).trimmed().toLongLong();
        if (f > 0) {
            kHz += f;
            ++cores;
        }
    }
    m_clockGHz = cores ? double(kHz) / cores / 1e6 : 0;
    m_uptimeSeconds = qint64(parseUptime(read(QStringLiteral("/proc/uptime"))));

    const auto [memTotal, memAvailable] = SystemStatus::parseMemory(read(QStringLiteral("/proc/meminfo")));
    m_memTotal = memTotal;
    m_memUsed = memTotal - memAvailable;

    // shortcut: AMD only; Intel/NVIDIA have no busy file, the row hides
    m_gpuPercent = -1;
    for (const QString &d : dirs(QStringLiteral("/sys/class/drm"), QStringLiteral("card[0-9]*"))) {
        const QString busy = read(d + QStringLiteral("device/gpu_busy_percent")).trimmed();
        if (!busy.isEmpty()) {
            m_gpuPercent = busy.toInt();
            break;
        }
    }
    m_gpuTemp = -1;
    for (const QString &d : dirs(QStringLiteral("/sys/class/hwmon"), QStringLiteral("hwmon*"))) {
        if (read(d + QStringLiteral("name")).trimmed() == QLatin1String("amdgpu")) {
            bool ok = false;
            const int milli = read(d + QStringLiteral("temp1_input")).trimmed().toInt(&ok);
            if (ok)
                m_gpuTemp = milli / 1000;
            break;
        }
    }

    // The fuller of the drives holding / and home, as the disk row elsewhere does.
    double fullest = -1;
    for (const QString &path : {QDir::rootPath(), QDir::homePath()}) {
        const QStorageInfo disk(path);
        if (!disk.isValid() || disk.bytesTotal() <= 0)
            continue;
        const double used = 1.0 - double(disk.bytesAvailable()) / disk.bytesTotal();
        if (used > fullest) {
            fullest = used;
            m_diskFree = disk.bytesAvailable();
            m_diskTotal = disk.bytesTotal();
        }
    }

    const QStringList bats = dirs(QStringLiteral("/sys/class/power_supply"), QStringLiteral("BAT*"));
    if (bats.isEmpty()) {
        m_batteryPercent = -1;
        m_charging = false;
        m_batteryWatts = -1;
        m_batteryMinutes = -1;
    } else {
        const QString &b = bats.first();
        const QString status = read(b + QStringLiteral("status")).trimmed();
        m_batteryPercent = read(b + QStringLiteral("capacity")).trimmed().toInt();
        m_charging = status != QLatin1String("Discharging");
        m_batteryWatts = parseBatteryWatts(read(b + QStringLiteral("power_now")), read(b + QStringLiteral("current_now")), read(b + QStringLiteral("voltage_now")));
        auto num = [&](const char *name) { return read(b + QLatin1String(name)).trimmed().toLongLong(); };
        // Energy (µWh, µW) on most laptops; charge (µAh, µA) on some.
        m_batteryMinutes = QFile::exists(b + QStringLiteral("energy_now")) ? SystemStatus::minutesLeft(status, num("energy_now"), num("energy_full"), num("power_now"))
                                                                          : SystemStatus::minutesLeft(status, num("charge_now"), num("charge_full"), num("current_now"));
    }

    qint64 rx = 0, tx = 0;
    for (const QString &d : dirs(QStringLiteral("/sys/class/net"), QStringLiteral("*"))) {
        if (isVirtualNet(QDir(d).dirName()))
            continue;
        rx += read(d + QStringLiteral("statistics/rx_bytes")).trimmed().toLongLong();
        tx += read(d + QStringLiteral("statistics/tx_bytes")).trimmed().toLongLong();
    }
    const double secs = m_netClock.isValid() ? m_netClock.nsecsElapsed() / 1e9 : 0;
    // A counter that went backwards (interface reset) reads as no rate this round.
    const bool usable = m_havePrevNet && secs > 0 && rx >= m_prevRx && tx >= m_prevTx;
    m_rxRate = usable ? (rx - m_prevRx) / secs : -1;
    m_txRate = usable ? (tx - m_prevTx) / secs : -1;
    m_prevRx = rx;
    m_prevTx = tx;
    m_havePrevNet = true;
    m_netClock.restart();

    Q_EMIT changed();
}

void SystemStats::refreshNetworkName()
{
    auto *proc = new QProcess(this);
    connect(proc, &QProcess::finished, this, [this, proc] {
        QString name;
        for (const QString &line : QString::fromUtf8(proc->readAllStandardOutput()).split(QLatin1Char('\n'))) {
            if (line.startsWith(QLatin1String("yes:"))) {
                name = line.mid(4).replace(QStringLiteral("\\:"), QStringLiteral(":"));
                break;
            }
        }
        if (name.isEmpty()) {
            name = QStringLiteral("Offline");
            for (const QString &d : dirs(QStringLiteral("/sys/class/net"), QStringLiteral("*"))) {
                if (!isVirtualNet(QDir(d).dirName()) && read(d + QStringLiteral("operstate")).trimmed() == QLatin1String("up"))
                    name = QStringLiteral("Wired");
            }
        }
        if (name != m_networkName) {
            m_networkName = name;
            Q_EMIT changed();
        }
        proc->deleteLater();
    });
    proc->start(QStringLiteral("nmcli"), {QStringLiteral("-t"), QStringLiteral("-f"), QStringLiteral("ACTIVE,SSID"), QStringLiteral("dev"), QStringLiteral("wifi")});
}

void SystemStats::reset()
{
    m_useHistory.clear();
    m_tempHistory.clear();
    m_havePrevCpu = false;
    m_havePrevNet = false;
    m_netClock.invalidate();
    m_cpuPercent = -1;
    m_rxRate = m_txRate = -1;
    Q_EMIT changed();
}
