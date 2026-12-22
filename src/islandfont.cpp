#include "islandfont.h"

#include <QApplication>
#include <QEvent>
#include <QFontDatabase>
#include <QQuickItem>
#include <QQuickWindow>

namespace
{
const QString kInter = QStringLiteral("Inter");

// Text takes the app's font when it is made and keeps it, so text on screen is told by hand. Text
// with a family of its own choice is left alone.
void refit(QQuickItem *item, const QString &from, const QFont &to)
{
    const QVariant value = item->property("font");
    if (value.metaType() == QMetaType::fromType<QFont>()) {
        QFont font = value.value<QFont>();
        if (font.family() == from) {
            font.setFamilies(to.families());
            item->setProperty("font", font);
        }
    }
    const auto children = item->childItems();
    for (QQuickItem *child : children)
        refit(child, from, to);
}
}

IslandFont::IslandFont(QObject *parent)
    : QObject(parent)
    , m_theirs(QApplication::font())
    , m_family(m_theirs.family())
{
    for (const char *weight : {"Light", "Regular", "Medium", "SemiBold", "Bold"})
        QFontDatabase::addApplicationFont(QStringLiteral(":/data/fonts/Inter-%1.ttf").arg(QLatin1String(weight)));
    qApp->installEventFilter(this);
    apply();
}

void IslandFont::setSystem(bool on)
{
    if (on == m_system)
        return;
    m_system = on;
    apply();
    Q_EMIT systemChanged();
}

// Some platform themes (qt6ct) set their own font shortly after the start, and Plasma when the user picks another.
bool IslandFont::eventFilter(QObject *watched, QEvent *event)
{
    if (watched == qApp && event->type() == QEvent::ApplicationFontChange) {
        const QFont font = QApplication::font();
        if (font.family() != kInter && font != m_theirs) {
            m_theirs = font;
            apply();
        }
    }
    return false;
}

void IslandFont::apply()
{
    QFont font = m_theirs;
    if (!m_system) {
        font.setFamilies({kInter, m_theirs.family()});
        font.setWeight(QFont::Normal);
        // A style name such as "Regular" would win over the weights the interface asks for.
        font.setStyleName(QString());
    }
    if (font != QApplication::font())
        QApplication::setFont(font);
    if (font.family() == m_family)
        return;
    const auto windows = QGuiApplication::allWindows();
    for (QWindow *window : windows) {
        if (auto *quick = qobject_cast<QQuickWindow *>(window))
            refit(quick->contentItem(), m_family, font);
    }
    m_family = font.family();
}
