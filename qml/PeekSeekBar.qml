import QtQuick

// The seek bar under the song in the music peek; drag or click to jump.
Item {
    id: peekSeek
    objectName: "peekSeek"
    property var island: null
    // While dragging, the bar follows the pointer; the player seeks on release.
    property real dragFraction: -1
    readonly property real fraction: dragFraction >= 0 ? dragFraction
        : island.player && island.player.length > 0 ? Math.max(0, Math.min(1, island.livePosition / island.player.length)) : 0

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: seekArea.pressed ? 9 : seekArea.containsMouse ? 7 : 5
        radius: height / 2
        color: Qt.rgba(palette.windowText.r, palette.windowText.g, palette.windowText.b, 0.18)
        Behavior on height { NumberAnimation { duration: 220; easing.type: Easing.OutBack } }
        Rectangle {
            objectName: "peekSeekFill"
            width: parent.width * peekSeek.fraction
            height: parent.height
            radius: parent.radius
            color: island.coverTinted ? island.coverTint : palette.windowText
            // The song clock ticks five times a second; glide from one tick to the next.
            Behavior on width {
                enabled: peekSeek.visible && peekSeek.dragFraction < 0
                NumberAnimation { duration: 200 }
            }
        }
    }
    MouseArea {
        id: seekArea
        objectName: "peekSeekArea"
        anchors.fill: parent
        anchors.topMargin: -3
        hoverEnabled: true
        enabled: island.player !== null && island.player.canSeek !== false
        cursorShape: Qt.PointingHandCursor
        preventStealing: true
        function fractionAt(x) { return Math.max(0, Math.min(1, x / width)) }
        onPressed: mouse => peekSeek.dragFraction = fractionAt(mouse.x)
        onPositionChanged: mouse => { if (pressed) peekSeek.dragFraction = fractionAt(mouse.x) }
        onReleased: mouse => {
            const to = Math.round(fractionAt(mouse.x) * island.player.length)
            island.player.position = to
            if (island.songClock)
                island.songClock.moveTo(to)
            peekSeek.dragFraction = -1
        }
        onCanceled: peekSeek.dragFraction = -1
    }
}
