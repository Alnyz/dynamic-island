import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import org.kde.kirigami as Kirigami
import "logic.js" as L

Item {
    id: music

    property var player: null
    // The island's song clock (LivePosition), shared: this tab is made again on every open, and a
    // clock of its own would start from Plasma's stale copy of the position.
    property LivePosition clock: null
    // Other players to switch to; chips show when there's more than one.
    property var choices: []
    signal picked(var p)
    property string artUrl: ""
    property color tint: palette.brightText
    property bool coverHidden: false
    // LyricsSource; the lyrics button only shows when it's on.
    property var lyrics: null
    property bool showLyrics: false
    readonly property bool lyricsOn: lyrics !== null && lyrics.enabled
    onShowLyricsChanged: if (lyrics) lyrics.wanted = showLyrics && visible
    onVisibleChanged: if (lyrics) lyrics.wanted = showLyrics && visible
    Component.onDestruction: if (lyrics) lyrics.wanted = false
    property color accentTint: palette.accent
    readonly property bool playing: player !== null && player.playbackStatus === L.Status.Playing
    readonly property string appIcon: player ? player.iconName || player.desktopEntry || "" : ""
    readonly property color dim: Qt.rgba(palette.windowText.r, palette.windowText.g, palette.windowText.b, 0.62)

    implicitHeight: 330

    Text {
        visible: music.player === null
        anchors.centerIn: parent
        text: "Nothing playing"
        color: palette.placeholderText
        font.pixelSize: 13
    }

    // The cover, blurred and faded out towards the edges, so each song tints the panel. It fades to
    // nothing rather than to the window colour, which would show as a box on a see-through island.
    Item {
        objectName: "musicBackdrop"
        anchors.fill: parent
        visible: music.player !== null && glowSource.status === Image.Ready

        Image {
            id: glowSource
            anchors.fill: parent
            source: music.player ? music.artUrl : ""
            // A few pixels, smoothly stretched, is already a soft colour field; the blur only hides the seams.
            sourceSize: Qt.size(6, 6)
            smooth: true
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            visible: false
        }
        Item {
            id: glowMask
            anchors.fill: parent
            visible: false
            layer.enabled: true
            Shape {
                width: parent.width
                height: parent.width
                transform: Scale { yScale: music.height / Math.max(1, music.width) }
                ShapePath {
                    strokeWidth: -1
                    fillGradient: RadialGradient {
                        centerX: music.width / 2
                        centerY: music.width / 2
                        focalX: centerX
                        focalY: centerY
                        centerRadius: music.width / 2
                        GradientStop { position: 0.1; color: "white" }
                        GradientStop { position: 0.8; color: "transparent" }
                    }
                    PathRectangle { width: music.width; height: music.width }
                }
            }
        }
        MultiEffect {
            anchors.fill: parent
            source: glowSource
            autoPaddingEnabled: false
            blurEnabled: true
            blur: 1
            blurMax: 64
            saturation: 0.2
            opacity: 0.4
            maskEnabled: true
            maskSource: glowMask
            // Follow the mask's fade; the default is a hard cut-off.
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1
        }
    }

    Column {
        width: Math.min(720, parent.width - 80)
        anchors.centerIn: parent
        visible: music.player !== null
        spacing: 0

        Row {
            width: parent.width
            spacing: 30

            Item {
                width: 170
                height: 170
                RectangularShadow {
                    anchors.fill: parent
                    offset.y: 14
                    blur: 40
                    radius: 16
                    color: Qt.rgba(0, 0, 0, 0.6)
                }
                CoverArt {
                    objectName: "musicCover"
                    opacity: music.coverHidden ? 0 : 1
                    anchors.fill: parent
                    radius: 16
                    source: music.player ? music.artUrl : ""
                    fallbackIcon: music.appIcon
                }
            }

            Column {
                width: parent.width - 170 - parent.spacing
                anchors.verticalCenter: parent.verticalCenter

                Text {
                    objectName: "title"
                    width: parent.width
                    text: music.player ? L.displayTitle(music.player.track) : ""
                    color: palette.windowText
                    font.pixelSize: 26
                    font.weight: Font.Bold
                    elide: Text.ElideRight
                }
                Text {
                    width: parent.width
                    topPadding: 6
                    text: music.player ? [music.player.artist, music.player.album].filter(s => s).join(" · ") : ""
                    color: music.dim
                    font.pixelSize: 14
                    elide: Text.ElideRight
                }
                // With more than one player open, pick which one the island follows.
                Row {
                    objectName: "playerChips"
                    visible: music.choices.length > 1
                    topPadding: 8
                    spacing: 6
                    // The chips hold plain text, never the player objects: a player that quits (Spotifry
                    // restarting) while the tab builds its chips would leave the list pointing at a dead object.
                    Repeater {
                        model: music.choices.length > 1 ? music.choices.map(p => ({ name: p.objectName || "", label: p.identity || p.objectName || "Player" })) : []
                        delegate: Rectangle {
                            required property var modelData
                            required property int index
                            readonly property bool current: music.player !== null
                                && (music.choices[index] === music.player || modelData.name !== "" && modelData.name === (music.player.objectName || ""))
                            objectName: "playerChip" + index
                            width: chipLabel.implicitWidth + 22
                            height: 24
                            radius: 12
                            color: current ? palette.windowText : chipArea.containsMouse ? palette.button : palette.alternateBase
                            Text {
                                id: chipLabel
                                anchors.centerIn: parent
                                text: modelData.label
                                color: parent.current ? palette.window : palette.windowText
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                            }
                            MouseArea {
                                id: chipArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    const p = music.choices[parent.index]
                                    if (p)
                                        music.picked(p)
                                }
                            }
                        }
                    }
                }
                LyricsView {
                    objectName: "lyricsView"
                    visible: music.showLyrics && music.lyricsOn
                    width: parent.width
                    height: 112
                    state: music.lyrics ? music.lyrics.state : "off"
                    lines: music.lyrics ? music.lyrics.lines : []
                    plain: music.lyrics ? music.lyrics.plain : ""
                    positionMs: clock.value / 1000
                    playing: music.playing
                    onSeekRequested: ms => {
                        if (music.player && music.player.canSeek !== false) {
                            music.player.position = Math.round(ms * 1000)
                            // Not every player announces a seek, so the clock is moved here too.
                            clock.base = ms * 1000
                            clock.at = Date.now()
                            clock.tick++
                        }
                    }
                }
                Item {
                    visible: !(music.showLyrics && music.lyricsOn)
                    width: parent.width
                    height: 34 + 28

                    Row {
                        anchors.bottom: parent.bottom
                        height: 34
                        spacing: 10
                        Kirigami.Icon {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 16
                            height: 16
                            source: "audio-volume-high"
                            color: music.dim
                            isMask: true
                        }
                        VolumeSlider {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 130
                            fill: music.tint
                            trackColor: Qt.rgba(palette.windowText.r, palette.windowText.g, palette.windowText.b, 0.14)
                            value: music.player ? music.player.volume : 0
                            onMoved: v => music.player.volume = v
                        }
                    }

                    Rectangle {
                        visible: music.player !== null && music.player.canRaise
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        width: openRow.implicitWidth + 28
                        height: 34
                        radius: height / 2
                        color: openArea.containsMouse ? Qt.rgba(palette.windowText.r, palette.windowText.g, palette.windowText.b, 0.14) : Qt.rgba(palette.window.r, palette.window.g, palette.window.b, 0.5)
                        border.color: Qt.rgba(palette.windowText.r, palette.windowText.g, palette.windowText.b, 0.12)
                        Row {
                            id: openRow
                            anchors.centerIn: parent
                            spacing: 8
                            Kirigami.Icon {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 13
                                height: 13
                                source: "external-link-symbolic"
                                color: palette.windowText
                                isMask: true
                            }
                            Text {
                                text: "Open " + (music.player ? music.player.identity : "")
                                color: palette.windowText
                                font.pixelSize: 12
                            }
                        }
                        MouseArea {
                            id: openArea
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: music.player.Raise()
                        }
                    }
                }
            }
        }

        Item { width: 1; height: 26 }

        Row {
            width: parent.width
            spacing: 10
            Text {
                id: elapsed
                anchors.verticalCenter: parent.verticalCenter
                width: 44
                text: music.player ? L.formatTime(music.clock ? music.clock.value : 0) : ""
                color: music.dim
                font.pixelSize: 11
                font.weight: Font.Medium
                font.features: { "tnum": 1 }
            }
            VolumeSlider {
                objectName: "progress"
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 2 * (elapsed.width + parent.spacing)
                fill: music.tint
                trackColor: Qt.rgba(palette.windowText.r, palette.windowText.g, palette.windowText.b, 0.14)
                enabled: music.player !== null && music.player.canSeek
                dimmed: !enabled
                value: music.player && music.player.length > 0 ? (music.clock ? music.clock.value : 0) / music.player.length : 0
                onMoved: v => {
                    music.player.position = Math.round(v * music.player.length)
                    if (music.clock)
                        music.clock.moveTo(v * music.player.length)
                }
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                width: 44
                horizontalAlignment: Text.AlignRight
                text: music.player ? L.formatTime(music.player.length) : ""
                color: music.dim
                font.pixelSize: 11
                font.weight: Font.Medium
                font.features: { "tnum": 1 }
            }
        }

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            topPadding: 14
            spacing: 26
            ControlButton {
                objectName: "shuffle"
                anchors.verticalCenter: parent.verticalCenter
                visible: music.player !== null && (music.player.shuffle ?? 0) !== L.Shuffle.Unknown
                iconName: "media-playlist-shuffle"
                iconColor: music.player && music.player.shuffle === L.Shuffle.On ? music.accentTint : palette.mid
                onClicked: music.player.shuffle = music.player.shuffle === L.Shuffle.On ? L.Shuffle.Off : L.Shuffle.On
            }
            ControlButton {
                objectName: "prev"
                anchors.verticalCenter: parent.verticalCenter
                iconSize: 32
                iconName: "media-skip-backward"
                enabled: music.player !== null && music.player.canGoPrevious
                onClicked: music.player.Previous()
            }
            ControlButton {
                objectName: "playPause"
                anchors.verticalCenter: parent.verticalCenter
                iconSize: 48
                iconName: music.playing ? "media-playback-pause" : "media-playback-start"
                onClicked: music.player.PlayPause()
            }
            ControlButton {
                objectName: "next"
                anchors.verticalCenter: parent.verticalCenter
                iconSize: 32
                iconName: "media-skip-forward"
                enabled: music.player !== null && music.player.canGoNext
                onClicked: music.player.Next()
            }
            ControlButton {
                objectName: "loop"
                anchors.verticalCenter: parent.verticalCenter
                visible: music.player !== null && (music.player.loopStatus ?? 0) !== L.Loop.Unknown
                iconName: music.player && music.player.loopStatus === L.Loop.Track ? "media-repeat-single" : "media-playlist-repeat"
                iconColor: music.player && music.player.loopStatus > L.Loop.None ? music.accentTint : palette.mid
                onClicked: music.player.loopStatus = L.nextLoop(music.player.loopStatus)
            }
            ControlButton {
                objectName: "lyricsToggle"
                anchors.verticalCenter: parent.verticalCenter
                visible: music.lyricsOn
                iconName: "view-media-lyrics"
                iconColor: music.showLyrics ? music.accentTint : palette.mid
                onClicked: music.showLyrics = !music.showLyrics
            }
        }
    }
}
