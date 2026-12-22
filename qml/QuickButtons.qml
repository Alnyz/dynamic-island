import QtQuick
import QtQuick.Controls as QQC
import org.kde.kirigami as Kirigami
import Island
import "logic.js" as L

Row {
    id: quick

    spacing: 6
    // objectName suffixes ("volume", "wifi", ...) of buttons to leave out.
    property var hidden: []
    // Connected Bluetooth devices: the emptiest battery shows as a badge on the Bluetooth button.
    property var devices: []
    readonly property var btSummary: L.bluetoothSummary(devices)
    // A tab the panel should switch to (the volume button opens the mixer).
    signal tabRequested(string tab)

    Rectangle {
        visible: SystemStatus.battery >= 0 && !quick.hidden.includes("battery")
        anchors.verticalCenter: parent.verticalCenter
        width: battRow.implicitWidth + 24
        height: 30
        radius: 15
        color: palette.base

        Row {
            id: battRow
            anchors.centerIn: parent
            spacing: 6
            Kirigami.Icon {
                anchors.verticalCenter: parent.verticalCenter
                width: 16
                height: 16
                readonly property int level: Math.round(SystemStatus.battery / 20) * 20
                source: "battery-" + String(level).padStart(3, "0") + (SystemStatus.charging ? "-charging" : "")
                color: palette.windowText
                isMask: true
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: SystemStatus.battery + "%"
                color: palette.windowText
                font.pixelSize: 12
            }
        }
    }

    QuickButton {
        objectName: "qb-volume"
        label: "Sound mixer · " + (SystemStatus.muted ? "muted" : SystemStatus.volume + "%") + " (scroll to change, right-click to " + (SystemStatus.muted ? "unmute" : "mute") + ")"
        iconName: SystemStatus.muted ? "audio-volume-muted" : "audio-volume-high"
        onClicked: quick.tabRequested("mixer")
        onRightClicked: SystemStatus.toggleMute()
        property int wheelAccum: 0
        onScrolled: delta => {
            const r = L.wheelSteps(wheelAccum, delta)
            wheelAccum = r.accum
            if (r.steps !== 0)
                SystemStatus.changeVolume(r.steps * 5)
            levelTimer.restart()
        }
        // While scrolling, the level shows in a bubble: a tooltip hides as soon as the wheel turns.
        showTip: !levelTimer.running
        Timer {
            id: levelTimer
            interval: 1500
        }
        Rectangle {
            objectName: "volumeBubble"
            visible: levelTimer.running
            anchors.top: parent.bottom
            anchors.topMargin: 8
            anchors.horizontalCenter: parent.horizontalCenter
            width: 96
            height: 30
            radius: 15
            z: 50
            color: palette.alternateBase
            border.color: palette.dark
            Row {
                anchors.centerIn: parent
                spacing: 8
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 44
                    height: 4
                    radius: 2
                    color: palette.button
                    Rectangle {
                        width: SystemStatus.muted ? 0 : parent.width * Math.min(100, SystemStatus.volume) / 100
                        height: parent.height
                        radius: parent.radius
                        color: palette.accent
                    }
                }
                Text {
                    objectName: "volumeBubbleText"
                    anchors.verticalCenter: parent.verticalCenter
                    text: SystemStatus.muted ? "Muted" : SystemStatus.volume + "%"
                    color: palette.windowText
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                    font.features: { "tnum": 1 }
                }
            }
        }
    }
    QuickButton {
        objectName: "qb-wifi"
        label: "Wi-Fi"
        on: SystemStatus.wifi
        iconName: SystemStatus.wifi ? "network-wireless" : "network-wireless-disconnected"
        onClicked: SystemStatus.setWifi(!SystemStatus.wifi)
    }
    QuickButton {
        objectName: "qb-bluetooth"
        label: quick.btSummary.label + " (right-click for connected devices)"
        badge: quick.btSummary.badge
        onRightClicked: btPopup.open()
        BluetoothDevices {
            id: btPopup
            objectName: "btPopup"
            devices: quick.devices
            y: parent.height + 8
            x: parent.width - width
        }
        on: SystemStatus.bluetooth
        iconName: "network-bluetooth-activated"
        onClicked: SystemStatus.setBluetooth(!SystemStatus.bluetooth)
    }
    QuickButton {
        objectName: "qb-dnd"
        label: "Do not disturb"
        on: SystemStatus.dnd
        iconName: "notifications-disabled"
        onClicked: SystemStatus.setDnd(!SystemStatus.dnd)
    }
    QuickButton {
        objectName: "qb-awake"
        label: "Keep screen awake"
        on: SystemStatus.keepAwake
        iconName: "system-suspend-inhibited"
        onClicked: SystemStatus.setKeepAwake(!SystemStatus.keepAwake)
    }
    QuickButton {
        objectName: "qb-screenshot"
        label: "Screenshot"
        iconName: "camera-photo-symbolic"
        onClicked: SystemStatus.screenshot()
    }
    QuickButton {
        objectName: "qb-lock"
        label: "Lock screen"
        iconName: "system-lock-screen-symbolic"
        onClicked: SystemStatus.lock()
    }

    component QuickButton: Rectangle {
        id: button
        property string iconName
        property string label
        property bool on: false
        property string badge: ""
        property bool showTip: true
        signal clicked()
        signal rightClicked()
        signal scrolled(int delta)

        visible: !quick.hidden.includes(objectName.slice(3))
        anchors.verticalCenter: parent.verticalCenter
        width: 30
        height: 30
        radius: 15
        color: on ? palette.accent : area.containsMouse ? palette.button : palette.base
        Behavior on color { ColorAnimation { duration: 150 } }

        Kirigami.Icon {
            anchors.centerIn: parent
            width: 15
            height: 15
            source: button.iconName
            scale: area.pressed ? 0.88 : 1
            Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.InOutQuad } }
            color: parent.on ? "#ffffff" : palette.windowText
            isMask: true
        }
        Rectangle {
            visible: button.badge !== ""
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.rightMargin: -4
            anchors.bottomMargin: -3
            width: Math.max(16, badgeText.implicitWidth + 6)
            height: 13
            radius: 6.5
            color: Number(button.badge) <= 15 ? "#ff6b6b" : palette.button
            border.color: palette.window
            Text {
                id: badgeText
                anchors.centerIn: parent
                text: button.badge
                color: Number(button.badge) <= 15 ? "#ffffff" : palette.windowText
                font.pixelSize: 8
                font.weight: Font.Bold
            }
        }
        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: mouse => mouse.button === Qt.RightButton ? button.rightClicked() : button.clicked()
            onWheel: wheel => button.scrolled(L.scrollAmount(wheel.angleDelta.y, wheel.inverted))
        }
        QQC.ToolTip.visible: area.containsMouse && button.showTip
        QQC.ToolTip.text: button.label
        QQC.ToolTip.delay: 500
    }
}
