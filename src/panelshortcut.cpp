#include "panelshortcut.h"

#include <KGlobalAccel>
#include <QAction>

PanelShortcut::PanelShortcut(QObject *parent)
    : QObject(parent)
    , m_action(new QAction(this))
    , m_clipboard(new QAction(this))
    , m_visibility(new QAction(this))
{
    m_action->setObjectName(QStringLiteral("toggle-panel"));
    m_action->setText(QStringLiteral("Open or close the panel"));
    const QList<QKeySequence> keys{QKeySequence(Qt::META | Qt::Key_N)};
    KGlobalAccel::self()->setDefaultShortcut(m_action, keys);
    // Autoloading keeps a key the user picked in System Settings instead of resetting it.
    KGlobalAccel::self()->setShortcut(m_action, keys, KGlobalAccel::Autoloading);
    connect(m_action, &QAction::triggered, this, &PanelShortcut::activated);

    m_clipboard->setObjectName(QStringLiteral("show-clipboard"));
    m_clipboard->setText(QStringLiteral("Open clipboard history"));
    const QList<QKeySequence> clipKeys{QKeySequence(Qt::META | Qt::SHIFT | Qt::Key_V)};
    KGlobalAccel::self()->setDefaultShortcut(m_clipboard, clipKeys);
    KGlobalAccel::self()->setShortcut(m_clipboard, clipKeys, KGlobalAccel::Autoloading);
    connect(m_clipboard, &QAction::triggered, this, &PanelShortcut::clipboardActivated);

    m_visibility->setObjectName(QStringLiteral("toggle-island"));
    m_visibility->setText(QStringLiteral("Hide or show the island"));
    const QList<QKeySequence> visibilityKeys{QKeySequence(Qt::META | Qt::SHIFT | Qt::Key_N)};
    KGlobalAccel::self()->setDefaultShortcut(m_visibility, visibilityKeys);
    KGlobalAccel::self()->setShortcut(m_visibility, visibilityKeys, KGlobalAccel::Autoloading);
    connect(m_visibility, &QAction::triggered, this, &PanelShortcut::visibilityActivated);
}
