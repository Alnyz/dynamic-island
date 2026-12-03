#pragma once

#include <QObject>
#include <QPointer>
#include <QProcess>
#include <qqmlintegration.h>

// Plays one of the island's own sound files through PipeWire's pw-play.
class SoundPlayer : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    Q_PROPERTY(bool playing READ playing NOTIFY playingChanged)

public:
    using QObject::QObject;

    // fileName is looked up in dynamic-island/ under the data folders (~/.local/share, /usr/share).
    // False when the file isn't installed or something is already playing.
    Q_INVOKABLE bool play(const QString &fileName);
    Q_INVOKABLE void stop();
    bool playing() const { return m_process; }

Q_SIGNALS:
    void playingChanged();
    // The sound reached its end, or pw-play failed; not sent after stop().
    void finished();

private:
    QPointer<QProcess> m_process;
};
