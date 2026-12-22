import QtQuick
import "logic.js" as L

// A 0 to 1 slider that drags, clicks and scrolls in 5% steps. It has no knob: the bar thickens instead.
Item {
    id: slider

    property real value: 0
    property bool dimmed: false
    property color fill: palette.accent
    property color trackColor: palette.button
    signal moved(real value)

    implicitHeight: 22

    function set(v) {
        slider.moved(Math.max(0, Math.min(1, v)))
    }

    Rectangle {
        id: track
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: area.pressed ? 11 : area.containsMouse ? 9 : 7
        radius: height / 2
        color: slider.trackColor
        Behavior on height { NumberAnimation { duration: 220; easing.type: Easing.OutBack } }
        Rectangle {
            width: track.width * Math.max(0, Math.min(1, slider.value))
            height: parent.height
            radius: parent.radius
            color: slider.dimmed ? palette.mid : slider.fill
        }
    }
    MouseArea {
        id: area
        anchors.fill: parent
        anchors.leftMargin: -8
        anchors.rightMargin: -8
        property int wheelAccum: 0
        onPressed: mouse => slider.set((mouse.x - 8) / track.width)
        hoverEnabled: true
        onPositionChanged: mouse => { if (pressed) slider.set((mouse.x - 8) / track.width) }
        onWheel: wheel => {
            const r = L.wheelSteps(wheelAccum, L.scrollAmount(wheel.angleDelta.y, wheel.inverted) || -wheel.angleDelta.x)
            wheelAccum = r.accum
            if (r.steps !== 0)
                slider.set(Math.round((slider.value + r.steps * 0.05) * 20) / 20)
        }
    }
}
