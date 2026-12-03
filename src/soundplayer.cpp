#include "soundplayer.h"

#include <QFileInfo>
#include <QStandardPaths>
#include <QUrl>

bool SoundPlayer::play(const QString &file)
{
    if (m_process)
        return false;
    const QString path = file.startsWith(QLatin1String("file:"))
        ? QUrl(file).toLocalFile()
        : QStandardPaths::locate(QStandardPaths::GenericDataLocation, QStringLiteral("dynamic-island/") + file);
    if (path.isEmpty() || !QFileInfo(path).isFile())
        return false;
    auto *process = new QProcess(this);
    m_process = process;
    connect(process, &QProcess::finished, this, [this, process](int exitCode, QProcess::ExitStatus status) {
        process->deleteLater();
        if (m_process != process)
            return;
        m_process = nullptr;
        Q_EMIT playingChanged();
        Q_EMIT finished(status == QProcess::NormalExit && exitCode == 0);
    });
    connect(process, &QProcess::errorOccurred, this, [this, process](QProcess::ProcessError error) {
        if (error != QProcess::FailedToStart)
            return;
        process->deleteLater();
        if (m_process != process)
            return;
        m_process = nullptr;
        Q_EMIT playingChanged();
        Q_EMIT finished(false);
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
