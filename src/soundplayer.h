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

    // A file: URL is played as is; a plain name is looked up in dynamic-island/ under the data
    // folders (~/.local/share, /usr/share). False when the file isn't there or something is playing.
    Q_INVOKABLE bool play(const QString &file);
    Q_INVOKABLE void stop();
    bool playing() const { return m_process; }

Q_SIGNALS:
    void playingChanged();
    // The sound reached its end (ok), or pw-play couldn't play it (not ok); not sent after stop().
    void finished(bool ok);

private:
    QPointer<QProcess> m_process;
};
