import QtQuick
import QtQuick.Effects

// The shadow behind the big cover. In a file of its own because RectangularShadow needs Qt 6.9:
// on 6.8 (Debian 13) only this fails to load, not the whole island.
RectangularShadow {
    offset.y: 14
    blur: 40
    radius: 16
    color: Qt.rgba(0, 0, 0, 0.6)
}
