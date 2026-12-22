#pragma once

#include <QFont>
#include <QObject>
#include <qqmlintegration.h>

// The app's font: Inter, which reads well at the island's small sizes and is built in so the island
// looks the same everywhere, or the system's own.
class IslandFont : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(bool system READ system WRITE setSystem NOTIFY systemChanged)

public:
    explicit IslandFont(QObject *parent = nullptr);

    bool system() const { return m_system; }
    void setSystem(bool on);
    bool eventFilter(QObject *watched, QEvent *event) override;

Q_SIGNALS:
    void systemChanged();

private:
    void apply();

    bool m_system = false;
    // What the platform theme last asked for.
    QFont m_theirs;
    // The family the text on screen has.
    QString m_family;
};
