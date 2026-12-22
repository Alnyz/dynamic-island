#include "blursettings.h"

#include "appconfig.h"

#include <KConfig>
#include <KConfigGroup>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QSettings>

namespace
{
QDBusMessage effects(const QString &method)
{
    return QDBusMessage::createMethodCall(QStringLiteral("org.kde.KWin"), QStringLiteral("/Effects"), QStringLiteral("org.kde.kwin.Effects"), method);
}
}

BlurSettings::BlurSettings(QObject *parent)
    : QObject(parent)
    , m_config(QStringLiteral("kwinrc"))
    , m_saved(AppConfig::defaultPath())
{
    refresh();
}

BlurSettings::BlurSettings(const QString &configFile, const QString &effect, const QString &savedFile, QObject *parent)
    : QObject(parent)
    , m_config(configFile)
    , m_saved(savedFile)
    , m_effect(effect)
    , m_live(false)
{
    readSettings();
}

QString BlurSettings::groupFor(const QString &effect)
{
    if (effect == QLatin1String("better_blur_dx"))
        return QStringLiteral("Effect-better-blur-dx");
    return QStringLiteral("Effect-") + effect;
}

void BlurSettings::refresh()
{
    if (!m_live)
        return;
    // Asked without waiting, so a slow KWin at login doesn't hold up the island.
    QDBusMessage get = QDBusMessage::createMethodCall(QStringLiteral("org.kde.KWin"), QStringLiteral("/Effects"),
                                                      QStringLiteral("org.freedesktop.DBus.Properties"), QStringLiteral("Get"));
    get << QStringLiteral("org.kde.kwin.Effects") << QStringLiteral("loadedEffects");
    auto *watch = new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(get), this);
    connect(watch, &QDBusPendingCallWatcher::finished, this, [this](QDBusPendingCallWatcher *w) {
        w->deleteLater();
        const QDBusPendingReply<QDBusVariant> reply = *w;
        const QStringList loaded = reply.isValid() ? reply.value().variant().toStringList() : QStringList();
        QString found;
        for (const QString &id : {QStringLiteral("better_blur_dx"), QStringLiteral("forceblur"), QStringLiteral("blur")}) {
            if (loaded.contains(id)) {
                found = id;
                break;
            }
        }
        m_effect = found;
        readSettings();
        Q_EMIT changed();
    });
}

void BlurSettings::readSettings()
{
    if (m_effect.isEmpty()) {
        m_strength = kDefaultStrength;
        m_refraction = false;
        return;
    }
    KConfig config(m_config, KConfig::SimpleConfig);
    m_strength = qBound(1, config.group(groupFor(m_effect)).readEntry("BlurStrength", kDefaultStrength), 15);
    m_refraction = canRefract() && config.group(groupFor(m_effect)).readEntry("RefractionStrength", 0) > 0;
}

void BlurSettings::setStrength(int value)
{
    if (m_effect.isEmpty())
        return;
    value = qBound(1, value, 15);
    if (value == strength())
        return;
    KConfig config(m_config, KConfig::SimpleConfig);
    KConfigGroup group = config.group(groupFor(m_effect));
    group.writeEntry("BlurStrength", value);
    config.sync();
    m_strength = value;
    reconfigure();
}

void BlurSettings::setRefraction(bool on)
{
    if (!canRefract() || on == m_refraction)
        return;
    KConfig config(m_config, KConfig::SimpleConfig);
    KConfigGroup group = config.group(groupFor(m_effect));
    // The user may have a lens of their own, so the values in use now are kept, and the ones kept
    // from the other side of the switch are put back.
    const QStringList keys{QStringLiteral("RefractionStrength"), QStringLiteral("RefractionEdgeSize"), QStringLiteral("RefractionRGBFringing")};
    QSettings saved(m_saved, QSettings::IniFormat);
    QVariantMap now;
    for (const QString &key : keys) {
        if (group.hasKey(key))
            now.insert(key, group.readEntry(key, QString()));
    }
    const QString before = on ? QStringLiteral("lens/on") : QStringLiteral("lens/off");
    saved.setValue(on ? QStringLiteral("lens/off") : QStringLiteral("lens/on"), now);
    // To disk before KWin's file changes, so a crash in between loses nothing.
    saved.sync();
    if (saved.contains(before)) {
        const QVariantMap old = saved.value(before).toMap();
        for (const QString &key : keys) {
            if (old.contains(key))
                group.writeEntry(key, old.value(key).toString());
            else
                group.deleteEntry(key);
        }
    } else {
        group.writeEntry("RefractionStrength", on ? kRefractionStrength : 0);
        if (on && !group.hasKey("RefractionEdgeSize")) {
            group.writeEntry("RefractionEdgeSize", kRefractionEdge);
            group.writeEntry("RefractionRGBFringing", kRefractionFringing);
        }
    }
    config.sync();
    m_refraction = on;
    reconfigure();
}

void BlurSettings::reconfigure()
{
    // KWin rereads the effect's settings straight away.
    if (m_live)
        QDBusConnection::sessionBus().asyncCall(effects(QStringLiteral("reconfigureEffect")) << m_effect);
    Q_EMIT changed();
}
