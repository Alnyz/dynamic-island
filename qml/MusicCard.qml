import QtQuick
import "logic.js" as L

Column {
    id: card

    property var player: null
    // The island's song clock, shared (see MusicPlayer.clock).
    property LivePosition clock: null
    readonly property real position: clock ? clock.value : 0
    property string artUrl: ""
    property color tint: palette.windowText
    property bool coverHidden: false
    readonly property bool playing: player !== null && player.playbackStatus === L.Status.Playing
    readonly property bool hasLength: player !== null && player.length > 0

    spacing: 10

    Row {
        width: parent.width
        spacing: 12
        CoverArt {
            objectName: "cardCover"
            // Hidden while the pill's cover flies in to take its place.
            opacity: card.coverHidden ? 0 : 1
            width: 56
            height: 56
            radius: 10
            source: card.player ? card.artUrl : ""
            fallbackIcon: card.player ? card.player.iconName || card.player.desktopEntry || "" : ""
        }
        Column {
            width: parent.width - 68
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2
            Text {
                width: parent.width
                text: card.player ? card.player.track : "Nothing playing"
                color: card.player ? palette.windowText : palette.placeholderText
                font.pixelSize: 14
                font.weight: card.player ? Font.DemiBold : Font.Normal
                elide: Text.ElideRight
            }
            Text {
                width: parent.width
                visible: card.player !== null
                text: card.player ? card.player.artist : ""
                color: palette.placeholderText
                font.pixelSize: 12
                elide: Text.ElideRight
            }
        }
    }

    Column {
        visible: card.hasLength
        width: parent.width
        spacing: 4
        Rectangle {
            width: parent.width
            height: 6
            radius: 3
            color: palette.button
            Rectangle {
                objectName: "cardProgressFill"
                width: card.hasLength ? parent.width * Math.min(1, card.position / card.player.length) : 0
                height: parent.height
                radius: parent.radius
                color: card.tint
            }
        }
        Item {
            width: parent.width
            height: elapsed.implicitHeight
            Text {
                id: elapsed
                text: card.hasLength ? L.formatTime(card.position) : ""
                color: palette.placeholderText
                font.pixelSize: 11
                font.features: { "tnum": 1 }
            }
            Text {
                anchors.right: parent.right
                text: card.hasLength ? L.formatTime(card.player.length) : ""
                color: palette.placeholderText
                font.pixelSize: 11
                font.features: { "tnum": 1 }
            }
        }
    }

    Row {
        visible: card.player !== null
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 20
        ControlButton {
            anchors.verticalCenter: parent.verticalCenter
            iconName: "media-skip-backward"
            iconSize: 22
            enabled: card.player !== null && card.player.canGoPrevious
            onClicked: card.player.Previous()
        }
        ControlButton {
            anchors.verticalCenter: parent.verticalCenter
            iconName: card.playing ? "media-playback-pause" : "media-playback-start"
            iconSize: 32
            onClicked: card.player.PlayPause()
        }
        ControlButton {
            anchors.verticalCenter: parent.verticalCenter
            iconName: "media-skip-forward"
            iconSize: 22
            enabled: card.player !== null && card.player.canGoNext
            onClicked: card.player.Next()
        }
    }
}
