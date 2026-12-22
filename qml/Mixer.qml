import QtQuick
import org.kde.kirigami as Kirigami
import "logic.js" as L

// Devices and per-app volume. Works on PulseAudio objects from SoundSource (or look-alikes in tests).
Item {
    id: mixer

    property var outputs: []
    property var inputs: []
    property var apps: []
    // 0 to 1 live microphone level, or -1 when unknown.
    property real micLevel: -1
    readonly property real full: 65536
    // Changes go through these so tests can watch them; PulseAudio objects take plain assignment.
    property var setDefault: d => d.default = true
    // 0 mutes and turning a muted device up unmutes it, as in Plasma's own mixer.
    property var setVolume: (d, v) => {
        const muted = L.mutedAfter(v, d.muted, v > d.volume)
        d.volume = v
        if (muted !== d.muted)
            setMuted(d, muted)
    }
    property var setMuted: (d, m) => d.muted = m

    readonly property var output: outputs.find(d => d.default) || outputs[0] || null
    readonly property var input: inputs.find(d => d.default) || inputs[0] || null

    function label(d) {
        return L.deviceLabel(d.description, d.ports && d.ports.length ? d.ports[d.activePortIndex].description : "")
    }

    Scroller {
        id: left
        width: 340
        Column {
            width: parent.width
            spacing: 10

            DeviceCard {
                title: "Output"
                device: mixer.output
                devices: mixer.outputs.filter(d => !d.description.includes("HDMI") && !d.description.includes("DisplayPort"))
                sliderName: "outputVolume"
                muteName: "outputMute"
                rowName: "output-"
                icon: "audio-volume-high"
            }
            DeviceCard {
                title: "Input"
                device: mixer.input
                devices: mixer.inputs
                sliderName: "inputVolume"
                muteName: "inputMute"
                rowName: "input-"
                icon: "audio-input-microphone"
                level: mixer.micLevel
            }
        }
    }

    Scroller {
        anchors.left: left.right
        anchors.leftMargin: 10
        anchors.right: parent.right

        Card {
            Item {
                width: parent.width
                height: 24
                Heading { anchors.verticalCenter: parent.verticalCenter; text: "Apps" }
                Pill {
                    objectName: "resetApps"
                    visible: mixer.apps.length > 0
                    anchors.right: parent.right
                    height: 24
                    color: palette.button
                    text: "Reset all to 100%"
                    onClicked: mixer.apps.forEach(a => mixer.setVolume(a, mixer.full))
                }
            }

            Text {
                objectName: "noApps"
                visible: mixer.apps.length === 0
                text: "No apps are playing sound"
                color: palette.placeholderText
                font.pixelSize: 12
            }

            Repeater {
                model: mixer.apps
                delegate: Row {
                    id: row
                    required property var modelData
                    required property int index
                    readonly property string appName: L.streamAppName(modelData) || "App"
                    // Many players name their sound after themselves; no need to say it twice.
                    readonly property string detail: modelData.muted ? "Muted" : modelData.corked ? "Paused"
                        : (modelData.name || "").toLowerCase() === appName.toLowerCase() ? "Playing" : modelData.name
                    width: parent.width
                    height: 40
                    spacing: 12

                    Kirigami.Icon {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 32
                        height: 32
                        source: row.modelData.properties["application.icon_name"] || row.appName.toLowerCase()
                        fallback: "application-x-executable"
                    }
                    Column {
                        width: 110
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1
                        Text {
                            width: parent.width
                            text: row.appName
                            color: row.modelData.muted ? palette.mid : palette.windowText
                            font.pixelSize: 13
                            font.weight: Font.DemiBold
                            font.capitalization: Font.Capitalize
                            elide: Text.ElideRight
                        }
                        Text {
                            width: parent.width
                            text: row.detail
                            color: palette.placeholderText
                            font.pixelSize: 11
                            elide: Text.ElideRight
                        }
                    }
                    VolumeRow {
                        anchors.verticalCenter: parent.verticalCenter
                        width: row.width - 32 - 110 - 2 * row.spacing
                        device: row.modelData
                        sliderName: "appVolume-" + row.index
                        icon: "audio-volume-high"
                    }
                }
            }
        }
    }

    // Scrolls only when there is more than fits.
    component Scroller: Flickable {
        default property alias content: holder.data
        height: parent.height
        contentHeight: holder.height
        interactive: contentHeight > height
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        Item {
            id: holder
            width: parent.width
            height: childrenRect.height
        }
    }

    component Card: Rectangle {
        default property alias content: cardColumn.data
        width: parent.width
        height: cardColumn.implicitHeight + 28
        radius: 18
        color: palette.base
        Column {
            id: cardColumn
            x: 14
            y: 14
            width: parent.width - 28
            spacing: 8
        }
    }

    component Heading: Text {
        color: palette.windowText
        font.pixelSize: 13
        font.weight: Font.DemiBold
    }

    component MuteButton: ControlButton {
        property bool muted
        property string icon
        iconSize: 16
        iconName: muted ? "audio-volume-muted" : icon
        iconColor: muted ? "#ff8a8a" : palette.windowText
    }

    // Mute, volume and percentage of a device or an app.
    component VolumeRow: Row {
        id: vr
        property var device
        property string sliderName
        property string muteName
        property string icon
        spacing: 8
        MuteButton {
            id: muteButton
            objectName: vr.muteName
            anchors.verticalCenter: parent.verticalCenter
            icon: vr.icon
            muted: vr.device ? vr.device.muted : false
            onClicked: mixer.setMuted(vr.device, !vr.device.muted)
        }
        VolumeSlider {
            objectName: vr.sliderName
            anchors.verticalCenter: parent.verticalCenter
            width: vr.width - muteButton.width - 38 - 2 * vr.spacing
            fill: palette.windowText
            value: vr.device ? vr.device.volume / mixer.full : 0
            dimmed: vr.device ? vr.device.muted : false
            onMoved: v => mixer.setVolume(vr.device, v * mixer.full)
        }
        Text {
            width: 38
            anchors.verticalCenter: parent.verticalCenter
            horizontalAlignment: Text.AlignRight
            text: vr.device ? Math.round(vr.device.volume / mixer.full * 100) + "%" : ""
            color: palette.placeholderText
            font.pixelSize: 12
            font.features: { "tnum": 1 }
        }
    }

    component DeviceCard: Card {
        id: card
        property string title
        property var device
        property var devices: []
        property string sliderName
        property string muteName
        property string rowName
        property string icon
        // The live level under the slider (0 to 1), or -1 for none.
        property real level: -1

        Heading { text: card.title }
        VolumeRow {
            visible: card.device !== null
            width: parent.width
            device: card.device
            sliderName: card.sliderName
            muteName: card.muteName
            icon: card.icon
        }
        // Moves with your voice, so you can check the mic before a call.
        Rectangle {
            visible: card.level >= 0
            x: 36
            width: parent.width - 36 - 46
            height: 3
            radius: 1.5
            color: palette.button
            Rectangle {
                width: parent.width * Math.min(1, Math.max(0, card.level))
                height: parent.height
                radius: parent.radius
                color: "#30d158"
            }
        }
        Column {
            width: parent.width
            Repeater {
                model: card.devices
                delegate: DeviceRow {
                    required property var modelData
                    required property int index
                    objectName: card.rowName + index
                    width: parent.width
                    iconName: /head(phone|set)/.test(modelData.iconName || "") ? "audio-headphones" : card.icon
                    text: mixer.label(modelData)
                    selected: card.device !== null && modelData.name === card.device.name
                    onClicked: mixer.setDefault(modelData)
                }
            }
        }
    }

    // A device to pick, as in Control Centre: its icon in a circle, filled for the one in use.
    component DeviceRow: Rectangle {
        id: deviceRow
        property string text
        property string iconName
        property bool selected: false
        signal clicked()
        height: 38
        radius: 12
        color: deviceArea.containsMouse ? palette.alternateBase : "transparent"
        Behavior on color { ColorAnimation { duration: 150 } }
        Rectangle {
            id: disc
            x: 4
            anchors.verticalCenter: parent.verticalCenter
            width: 28
            height: 28
            radius: 14
            color: deviceRow.selected ? palette.accent : palette.button
            Behavior on color { ColorAnimation { duration: 150 } }
            Kirigami.Icon {
                anchors.centerIn: parent
                width: 15
                height: 15
                source: deviceRow.iconName
                color: deviceRow.selected ? "#ffffff" : palette.windowText
                isMask: true
            }
        }
        Text {
            anchors.left: disc.right
            anchors.leftMargin: 10
            anchors.right: parent.right
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            text: deviceRow.text
            color: palette.windowText
            font.pixelSize: 13
            font.weight: deviceRow.selected ? Font.DemiBold : Font.Normal
            elide: Text.ElideRight
        }
        MouseArea {
            id: deviceArea
            anchors.fill: parent
            hoverEnabled: true
            onClicked: deviceRow.clicked()
        }
    }
}
