#pragma once

#include <QObject>
#include <QString>
#include <qqmlintegration.h>

// KWin's blur strength, for the island's settings. KWin has one strength for every blurred
// window (there is no per-window strength), so this edits that shared setting: Better Blur DX's
// when it's the running blur effect, else KWin's own.
class BlurSettings : public QObject
{
    Q_OBJECT
    QML_ELEMENT

    // The running blur effect's id ("better_blur_dx", "forceblur" or "blur"), or "" when none is.
    Q_PROPERTY(QString effect READ effect NOTIFY changed)
    // 1..15, as KWin's own blur settings show it.
    Q_PROPERTY(int strength READ strength WRITE setStrength NOTIFY changed)
    // Better Blur DX bends what is behind the edges of blurred windows, like a lens. Shared by every
    // blurred window, like the strength; the other effects can't do it.
    Q_PROPERTY(bool canRefract READ canRefract NOTIFY changed)
    Q_PROPERTY(bool refraction READ refraction WRITE setRefraction NOTIFY changed)

public:
    explicit BlurSettings(QObject *parent = nullptr);
    // A config file other than kwinrc and no KWin to ask: for tests.
    BlurSettings(const QString &configFile, const QString &effect, const QString &savedFile, QObject *parent = nullptr);

    static constexpr int kDefaultStrength = 12;
    static constexpr int kRefractionStrength = 10;
    static constexpr int kRefractionEdge = 60;
    static constexpr int kRefractionFringing = 3;
    // The kwinrc group holding an effect's settings.
    static QString groupFor(const QString &effect);

    QString effect() const { return m_effect; }
    int strength() const { return m_strength; }
    void setStrength(int value);
    bool canRefract() const { return m_effect == QLatin1String("better_blur_dx"); }
    bool refraction() const { return m_refraction; }
    void setRefraction(bool on);
    Q_INVOKABLE void refresh();

Q_SIGNALS:
    void changed();

private:
    QString m_config;
    // The island's own config, where the lens values that are not in use are kept.
    QString m_saved;
    QString m_effect;
    bool m_live = true;
    int m_strength = kDefaultStrength;
    bool m_refraction = false;
    void readSettings();
    void reconfigure();
};
