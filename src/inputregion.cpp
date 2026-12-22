#include "inputregion.h"

#include <KWindowEffects>
#include <LayerShellQt/Window>
#include <QPainterPath>
#include <QRegion>

QRect InputRegion::maskRect(const QRectF &rect)
{
    const QRect r = rect.toAlignedRect();
    return r.isEmpty() ? QRect(r.topLeft(), QSize(1, 1)) : r;
}

void InputRegion::set(QWindow *window, const QRectF &rect)
{
    if (window)
        window->setMask(QRegion(maskRect(rect)));
}

void InputRegion::setKeyboard(QWindow *window, bool on, bool exclusive)
{
    if (window)
        LayerShellQt::Window::get(window)->setKeyboardInteractivity(!on      ? LayerShellQt::Window::KeyboardInteractivityNone
                                                                     : exclusive ? LayerShellQt::Window::KeyboardInteractivityExclusive
                                                                                 : LayerShellQt::Window::KeyboardInteractivityOnDemand);
}

void InputRegion::setLayer(QWindow *window, bool overlay)
{
    if (window)
        LayerShellQt::Window::get(window)->setLayer(overlay ? LayerShellQt::Window::LayerOverlay : LayerShellQt::Window::LayerTop);
}

QRegion InputRegion::islandRegion(const QRectF &rect, qreal radius, qreal topRadius, qreal ear)
{
    if (rect.isEmpty())
        return {};
    QPainterPath path;
    const qreal d = 2 * radius;
    // Only one of the two is ever non-zero.
    const qreal corner = topRadius + ear;
    const QSizeF top(2 * corner, 2 * corner);
    path.moveTo(rect.left() + topRadius - ear, rect.top());
    path.lineTo(rect.right() - topRadius + ear, rect.top());
    path.arcTo(QRectF(QPointF(rect.right() - 2 * topRadius, rect.top()), top), 90, topRadius > 0 ? -90 : 90);
    path.arcTo(QRectF(rect.right() - d, rect.bottom() - d, d, d), 0, -90);
    path.arcTo(QRectF(rect.left(), rect.bottom() - d, d, d), 270, -90);
    path.arcTo(QRectF(QPointF(rect.left() - 2 * ear, rect.top()), top), topRadius > 0 ? 180 : 0, topRadius > 0 ? -90 : 90);
    return QRegion(path.toFillPolygon().toPolygon());
}

void InputRegion::setBlur(QWindow *window, const QRectF &rect, qreal radius, qreal topRadius, qreal ear, bool on)
{
    if (!window)
        return;
    // KWin cuts the region in whole pixels, so keep its steps 1px inside the smooth outline.
    const bool pill = topRadius > 0;
    const QRegion region = islandRegion(rect.adjusted(1, pill ? 1 : 0, -1, -1), qMax(0.0, radius - 1), pill ? qMax(0.0, topRadius - 1) : 0, ear);
    KWindowEffects::enableBlurBehind(window, on && !region.isEmpty(), region);
}
