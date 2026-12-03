#include "soundplayer.h"

#include <QStandardPaths>

bool SoundPlayer::play(const QString &fileName)
{
    if (m_process)
        return false;
    const QString path = QStandardPaths::locate(QStandardPaths::GenericDataLocation, QStringLiteral("dynamic-island/") + fileName);
    if (path.isEmpty())
        return false;
    auto *process = new QProcess(this);
    m_process = process;
    connect(process, &QProcess::finished, this, [this, process] {
        process->deleteLater();
        if (m_process != process)
            return;
        m_process = nullptr;
        Q_EMIT playingChanged();
        Q_EMIT finished();
    });
    connect(process, &QProcess::errorOccurred, this, [this, process](QProcess::ProcessError error) {
        if (error != QProcess::FailedToStart)
            return;
        process->deleteLater();
        if (m_process != process)
            return;
        m_process = nullptr;
        Q_EMIT playingChanged();
        Q_EMIT finished();
    });
    process->start(QStringLiteral("pw-play"), {path});
    Q_EMIT playingChanged();
    // False when pw-play couldn't start at all: errorOccurred has already run.
    return m_process != nullptr;
}

void SoundPlayer::stop()
{
    QProcess *process = m_process;
    if (!process)
        return;
    m_process = nullptr;
    process->kill();
    Q_EMIT playingChanged();
}
