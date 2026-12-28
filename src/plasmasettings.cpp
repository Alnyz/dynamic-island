#include "plasmasettings.h"

#include <KConfig>
#include <KConfigGroup>
#include <QStandardPaths>

#include <algorithm>

namespace
{
// Marks a popup switch the island turned off, so the ones the user turned off stay off.
constexpr const char *kHiddenKey = "HiddenByIsland";

void hidePopups(KConfigGroup &app)
{
    app.writeEntry("ShowPopups", false, KConfig::Notify);
    app.writeEntry(kHiddenKey, true);
}

// Earlier versions set no mark, and left every app off: take those switches as the island's.
void adoptOldSwitches(KConfigGroup &apps)
{
    const QStringList names = apps.groupList();
    const bool allOff = std::all_of(names.begin(), names.end(), [&apps](const QString &name) {
        const KConfigGroup app = apps.group(name);
        return !app.readEntry("ShowPopups", true) && !app.hasKey(kHiddenKey);
    });
    if (!allOff)
        return;
    for (const QString &name : names)
        apps.group(name).writeEntry(kHiddenKey, true);
}
}

PlasmaSettings::PlasmaSettings(QObject *parent)
    : PlasmaSettings(QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation), parent)
{
}

PlasmaSettings::PlasmaSettings(const QString &configDir, QObject *parent)
    : QObject(parent)
    , m_dir(configDir)
{
}

// Plasma only notices changes announced for a config opened by its plain name.
QString PlasmaSettings::file(const QString &name) const
{
    return m_dir == QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation) ? name : m_dir + QLatin1Char('/') + name;
}

void PlasmaSettings::setOsdEnabled(bool on)
{
    KConfig rc(file(QStringLiteral("plasmarc")), KConfig::NoGlobals);
    KConfigGroup group(&rc, QStringLiteral("OSD"));
    if (on)
        group.deleteEntry("Enabled", KConfig::Notify);
    else
        group.writeEntry("Enabled", false, KConfig::Notify);
    rc.sync();
}

bool PlasmaSettings::osdEnabled() const
{
    KConfig rc(file(QStringLiteral("plasmarc")), KConfig::NoGlobals);
    return KConfigGroup(&rc, QStringLiteral("OSD")).readEntry("Enabled", true);
}

void PlasmaSettings::setPopupsEnabled(bool on)
{
    KConfig rc(file(QStringLiteral("plasmanotifyrc")), KConfig::NoGlobals);
    KConfigGroup apps(&rc, QStringLiteral("Applications"));
    adoptOldSwitches(apps);
    for (const QString &name : apps.groupList()) {
        KConfigGroup app(&apps, name);
        if (!on) {
            if (app.readEntry("ShowPopups", true))
                hidePopups(app);
        } else if (app.readEntry(kHiddenKey, false)) {
            app.deleteEntry("ShowPopups", KConfig::Notify);
            // Kept as false: an app with no entries left would drop out of groupList().
            app.writeEntry(kHiddenKey, false);
        }
    }
    rc.sync();
}

void PlasmaSettings::hidePopupsFor(const QString &desktopEntry)
{
    if (desktopEntry.isEmpty() || !popupsEnabled(desktopEntry))
        return;
    KConfig rc(file(QStringLiteral("plasmanotifyrc")), KConfig::NoGlobals);
    KConfigGroup app = KConfigGroup(&rc, QStringLiteral("Applications")).group(desktopEntry);
    hidePopups(app);
    rc.sync();
}

bool PlasmaSettings::popupsEnabled(const QString &desktopEntry) const
{
    KConfig rc(file(QStringLiteral("plasmanotifyrc")), KConfig::NoGlobals);
    return KConfigGroup(&rc, QStringLiteral("Applications")).group(desktopEntry).readEntry("ShowPopups", true);
}
