#include "systemstats.h"

#include "systemstatus.h"

#include <KDesktopFile>
#include <QDir>
#include <QFileInfo>
#include <QRegularExpression>
#include <QStandardPaths>
#include <QProcess>
#include <QStorageInfo>
#include <QThread>
#include <csignal>
#include <sys/stat.h>
#include <unistd.h>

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

// Owner of a /proc entry; -1 if it vanished.
long ownerOf(const QString &path)
{
    struct stat st;
    return ::stat(path.toLocal8Bit().constData(), &st) == 0 ? long(st.st_uid) : -1;
}

QString readLink(const QString &path)
{
    return QFileInfo(path).symLinkTarget();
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

QString SystemStats::appKey(const QString &cgroupText, const QString &exePath)
{
    QString path;
    for (const QString &line : cgroupText.split(QLatin1Char('\n')))
        if (line.startsWith(QLatin1String("0::")))
            path = line.mid(3);
    if (const qsizetype at = path.indexOf(QLatin1String("/session.slice/")); at >= 0) {
        const QString unit = path.mid(at + 15).section(QLatin1Char('/'), 0, 0);
        if (unit == QLatin1String("pipewire.service") || unit == QLatin1String("pipewire-pulse.service") || unit == QLatin1String("wireplumber.service"))
            return QStringLiteral("desktop:sound");
        return QStringLiteral("desktop:") + unit;
    }
    // Only app.slice holds things the user started; the session manager, background services and login scopes are not quittable.
    if (!path.contains(QLatin1String("/app.slice/")))
        return QStringLiteral("desktop:") + exePath;
    static const QRegularExpression scope(QStringLiteral("^app-(.+?)(@[^-]*)?-\\d+\\.scope$"));
    static const QRegularExpression service(QStringLiteral("^app-(.+?)(@.*)?\\.service$"));
    for (const QString &part : path.split(QLatin1Char('/'))) {
        if (!part.startsWith(QLatin1String("app-")))
            continue;
        for (const QRegularExpression &re : {scope, service}) {
            const auto m = re.match(part);
            if (m.hasMatch()) {
                // systemd escapes "-" and other characters in unit names as \xNN (brave\x2dbrowser).
                QString id = m.captured(1);
                static const QRegularExpression escaped(QStringLiteral("\\\\x([0-9a-fA-F]{2})"));
                for (auto e = escaped.match(id); e.hasMatch(); e = escaped.match(id))
                    id.replace(e.capturedStart(), e.capturedLength(), QChar(e.captured(1).toInt(nullptr, 16)));
                return QStringLiteral("app:") + id;
            }
        }
    }
    return QStringLiteral("exe:") + exePath;
}

QString SystemStats::desktopName(const QString &key)
{
    if (key == QLatin1String("desktop:plasma-kwin_wayland.service"))
        return QStringLiteral("Window manager");
    if (key == QLatin1String("desktop:plasma-plasmashell.service"))
        return QStringLiteral("Plasma desktop");
    if (key == QLatin1String("desktop:sound"))
        return QStringLiteral("Sound");
    QString unit = key.mid(8);
    if (unit.startsWith(QLatin1String("plasma-")))
        unit.remove(0, 7);
    if (unit.endsWith(QLatin1String(".service")))
        unit.chop(8);
    return unit;
}

qint64 SystemStats::parseProcTicks(const QString &statText)
{
    // The name field may hold spaces and parens, so split after the last ')'.
    const qsizetype close = statText.lastIndexOf(QLatin1Char(')'));
    if (close < 0)
        return -1;
    const QStringList f = statText.mid(close + 1).simplified().split(QLatin1Char(' '));
    return f.size() > 12 ? f[11].toLongLong() + f[12].toLongLong() : -1;
}

int SystemStats::appPercent(qint64 ticksDelta, double seconds, int threads, long hz)
{
    if (ticksDelta <= 0 || seconds <= 0 || threads <= 0 || hz <= 0)
        return 0;
    return int(qRound(100.0 * ticksDelta / hz / seconds / threads));
}

bool SystemStats::quitApp(const QString &key)
{
    if (key.startsWith(QLatin1String("desktop:")))
        return false;
    const QList<qint64> pids = m_groupPids.value(key);
    bool sent = false;
    for (const qint64 pid : pids) {
        const QString dir = QStringLiteral("/proc/%1").arg(pid);
        // pids get reused: confirm it is still this group's process and ours.
        if (pid == getpid() || ownerOf(dir) != long(getuid()) || appKey(read(dir + QStringLiteral("/cgroup")), readLink(dir + QStringLiteral("/exe"))) != key)
            continue;
        sent |= ::kill(pid_t(pid), SIGTERM) == 0;
    }
    return sent;
}

void SystemStats::sample()
{
    // CPU use and its history.
    const CpuTimes cpu = parseProcStat(read(QStringLiteral("/proc/stat")));
    m_cpuPercent = m_havePrevCpu ? cpuPercent(m_prevCpu, cpu) : -1;
    m_prevCpu = cpu;
    m_havePrevCpu = true;
    m_cpuTemp = SystemStatus::readCpuTemperature();
    push(m_useHistory, m_cpuPercent);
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

    // The process walk costs ~20 ms, so it runs on every second sample only.
    if (m_sampleCount++ % 2 == 0)
        sampleApps();

    Q_EMIT changed();
}

void SystemStats::sampleApps()
{
    struct Group {
        qint64 delta = 0;
        qint64 memory = 0;
        QList<qint64> pids;
        QString comm;
    };
    static const long hz = sysconf(_SC_CLK_TCK);
    static const long pageSize = sysconf(_SC_PAGESIZE);
    const double secs = m_appClock.isValid() ? m_appClock.nsecsElapsed() / 1e9 : 0;
    const long me = long(getuid());
    QHash<QString, Group> groups;
    QHash<qint64, qint64> ticksNow;

    for (const QString &name : QDir(QStringLiteral("/proc")).entryList(QDir::Dirs | QDir::NoDotAndDotDot)) {
        bool ok = false;
        const qint64 pid = name.toLongLong(&ok);
        if (!ok || pid == getpid())
            continue;
        const QString dir = QStringLiteral("/proc/") + name + QLatin1Char('/');
        // Anything unreadable below means the process went away mid-read: skip it.
        if (ownerOf(dir) != me)
            continue;
        const qint64 ticks = parseProcTicks(read(dir + QStringLiteral("stat")));
        const QString statm = read(dir + QStringLiteral("statm"));
        if (ticks < 0 || statm.isEmpty())
            continue;
        const QString key = appKey(read(dir + QStringLiteral("cgroup")), readLink(dir + QStringLiteral("exe")));
        Group &g = groups[key];
        g.pids.append(pid);
        // Resident minus shared pages is the private memory System Monitor shows; plain RSS counts shared pages once per process.
        const QStringList m = statm.split(QLatin1Char(' '));
        g.memory += qMax<qint64>(0, m.value(1).toLongLong() - m.value(2).toLongLong()) * pageSize;
        if (g.comm.isEmpty())
            g.comm = read(dir + QStringLiteral("comm")).trimmed();
        ticksNow.insert(pid, ticks);
        const auto prev = m_prevTicks.constFind(pid);
        if (prev != m_prevTicks.cend() && ticks >= *prev)
            g.delta += ticks - *prev;
    }

    struct Row {
        QVariantMap map;
        int cpu;
        qint64 memory;
    };
    QList<Row> rows;
    m_groupPids.clear();
    for (auto it = groups.cbegin(); it != groups.cend(); ++it) {
        const QString &key = it.key();
        m_groupPids.insert(key, it->pids);
        auto label = m_appLabels.find(key);
        if (label == m_appLabels.end()) {
            QPair<QString, QString> nameIcon{it->comm, QStringLiteral("application-x-executable")};
            if (key.startsWith(QLatin1String("desktop:"))) {
                const QString n = desktopName(key);
                nameIcon.first = n.isEmpty() || n.startsWith(QLatin1Char('/')) ? it->comm : n;
                if (key == QLatin1String("desktop:plasma-kwin_wayland.service"))
                    nameIcon.second = QStringLiteral("kwin");
                else if (key == QLatin1String("desktop:plasma-plasmashell.service"))
                    nameIcon.second = QStringLiteral("plasmashell");
                else if (key == QLatin1String("desktop:sound"))
                    nameIcon.second = QStringLiteral("audio-card");
            } else if (key.startsWith(QLatin1String("app:"))) {
                const QString id = key.mid(4);
                nameIcon.first = id.section(QLatin1Char('.'), -1);
                const QString file = QStandardPaths::locate(QStandardPaths::ApplicationsLocation, id + QStringLiteral(".desktop"));
                if (!file.isEmpty()) {
                    const KDesktopFile df(file);
                    if (!df.readName().isEmpty())
                        nameIcon.first = df.readName();
                    if (!df.readIcon().isEmpty())
                        nameIcon.second = df.readIcon();
                }
            }
            label = m_appLabels.insert(key, nameIcon);
        }
        const int cpu = m_havePrevApps ? appPercent(it->delta, secs, QThread::idealThreadCount(), hz) : -1;
        rows.append({{{QStringLiteral("key"), key},
                      {QStringLiteral("name"), label->first},
                      {QStringLiteral("icon"), label->second},
                      {QStringLiteral("cpu"), cpu},
                      {QStringLiteral("memory"), it->memory},
                      {QStringLiteral("quittable"), !key.startsWith(QLatin1String("desktop:"))}},
                     cpu,
                     it->memory});
    }
    std::sort(rows.begin(), rows.end(), [](const Row &a, const Row &b) { return a.cpu != b.cpu ? a.cpu > b.cpu : a.memory > b.memory; });
    m_topApps.clear();
    for (int i = 0; i < qMin<qsizetype>(3, rows.size()); ++i)
        m_topApps.append(rows[i].map);

    m_prevTicks = ticksNow;
    m_havePrevApps = true;
    m_appClock.restart();
}

void SystemStats::refreshNetworkName()
{
    auto *proc = new QProcess(this);
    auto done = [this, proc] {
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
    };
    connect(proc, &QProcess::finished, this, done);
    connect(proc, &QProcess::errorOccurred, this, [proc, done](QProcess::ProcessError e) {
        if (e == QProcess::FailedToStart)
            done();
    });
    proc->start(QStringLiteral("nmcli"), {QStringLiteral("-t"), QStringLiteral("-f"), QStringLiteral("ACTIVE,SSID"), QStringLiteral("dev"), QStringLiteral("wifi"), QStringLiteral("list"), QStringLiteral("--rescan"), QStringLiteral("no")});
}

bool SystemStats::hasMonitor()
{
    return !QStandardPaths::findExecutable("plasma-systemmonitor").isEmpty();
}

void SystemStats::openMonitor()
{
    QProcess::startDetached("plasma-systemmonitor", {});
}

void SystemStats::reset()
{
    m_useHistory.clear();
    m_tempHistory.clear();
    m_havePrevCpu = false;
    m_havePrevNet = false;
    m_netClock.invalidate();
    m_prevTicks.clear();
    m_groupPids.clear();
    m_topApps.clear();
    m_havePrevApps = false;
    m_sampleCount = 0;
    m_appClock.invalidate();
    m_cpuPercent = -1;
    m_rxRate = m_txRate = -1;
    Q_EMIT changed();
}
