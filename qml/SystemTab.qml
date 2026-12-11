import QtQuick
import QtQuick.Shapes
import org.kde.kirigami as Kirigami
import "logic.js" as L

// The System tab. The Loader makes it only while the tab is open, so its timer is the only reader of /proc.
Item {
    id: tab

    property var stats
    property int interval: 2000
    // Key of the app row asking "Stop?", or "".
    property string confirming: ""

    // The list the rows show: frozen while a row asks "Stop?" so a refresh cannot move or drop it.
    property var shownApps: stats.topApps
    Binding { target: tab; property: "shownApps"; value: tab.stats.topApps; when: tab.confirming === "" }
    readonly property color amber: "#ff9f0a"
    readonly property color green: "#30d158"
    readonly property int graphSamples: 30

    Component.onCompleted: {
        stats.sample()
        stats.refreshNetworkName()
    }
    Component.onDestruction: stats.reset()

    Timer {
        interval: tab.interval
        repeat: true
        running: true
        onTriggered: tab.stats.sample()
    }
    Timer {
        id: confirmTimer
        interval: 5000
        onTriggered: tab.confirming = ""
    }
    onConfirmingChanged: confirming !== "" ? confirmTimer.restart() : confirmTimer.stop()

    // Newest sample at the right edge; unknown (-1) temperatures leave a gap instead of a dip.
    function points(history, lo, hi, w, h) {
        const out = []
        const n = history.length
        for (let i = 0; i < n; ++i) {
            if (history[i] < 0)
                continue
            const v = Math.max(0, Math.min(1, (history[i] - lo) / (hi - lo)))
            out.push(Qt.point(w - (n - 1 - i) / (graphSamples - 1) * w, h - v * h))
        }
        return out
    }
    function fillPoints(pts, h) {
        return pts.length < 2 ? [] : [Qt.point(pts[0].x, h)].concat(pts, [Qt.point(pts[pts.length - 1].x, h)])
    }
    function bold(s) { return "<b><font color='" + palette.windowText + "'>" + s + "</font></b>" }

    component StatRow: Item {
        id: sr
        property string icon
        property string label
        property real fraction: 0
        property color barColor: palette.windowText
        property string valueText
        property bool showBar: true
        default property alias extra: slot.data

        width: parent ? parent.width : 0
        height: 22

        Kirigami.Icon {
            id: ic
            source: sr.icon
            width: 16
            height: 16
            anchors.verticalCenter: parent.verticalCenter
            color: palette.placeholderText
        }
        Text {
            id: nm
            x: 32
            width: 92
            anchors.verticalCenter: parent.verticalCenter
            text: sr.label
            color: palette.windowText
            font.pixelSize: 13
            elide: Text.ElideRight
        }
        Item {
            id: slot
            x: 134
            width: sr.width - 134 - 10 - val.width
            height: parent.height
            Rectangle {
                visible: sr.showBar
                width: parent.width
                height: 6
                radius: 3
                anchors.verticalCenter: parent.verticalCenter
                color: palette.alternateBase
                Rectangle {
                    width: parent.width * Math.max(0, Math.min(1, sr.fraction))
                    height: parent.height
                    radius: 3
                    color: sr.barColor
                }
            }
        }
        Text {
            id: val
            objectName: sr.objectName + "Value"
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, 176)
            horizontalAlignment: Text.AlignRight
            text: sr.valueText
            textFormat: Text.StyledText
            color: palette.placeholderText
            font.pixelSize: 12
            elide: Text.ElideRight
        }
    }

    // Left: processor
    Rectangle {
        id: graph
        width: 300
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: facts.top
        anchors.bottomMargin: 10
        radius: 16
        color: palette.base
        clip: true

        Text {
            x: 16
            y: 14
            text: "Processor"
            color: palette.placeholderText
            font.pixelSize: 12
        }
        Row {
            x: 16
            y: 32
            spacing: 10
            Text {
                objectName: "cpuLoad"
                text: tab.stats.cpuPercent >= 0 ? tab.stats.cpuPercent + "%" : "—"
                color: palette.windowText
                font.pixelSize: 28
                font.weight: Font.DemiBold
            }
            Text {
                anchors.baseline: parent.children[0].baseline
                visible: tab.stats.cpuTemp >= 0
                text: tab.stats.cpuTemp + "°C"
                color: tab.amber
                font.pixelSize: 15
                font.weight: Font.DemiBold
            }
        }
        Row {
            anchors.right: parent.right
            anchors.rightMargin: 16
            y: 16
            spacing: 12
            Row {
                spacing: 5
                Rectangle { width: 12; height: 2; y: 5; color: palette.windowText }
                Text { text: "Use"; color: palette.placeholderText; font.pixelSize: 11 }
            }
            Row {
                spacing: 5
                Shape {
                    width: 12
                    height: 12
                    ShapePath {
                        strokeColor: tab.amber
                        strokeWidth: 2
                        strokeStyle: ShapePath.DashLine
                        dashPattern: [2, 1.5]
                        fillColor: "transparent"
                        startX: 0; startY: 6
                        PathLine { x: 12; y: 6 }
                    }
                }
                Text { text: "Heat"; color: palette.placeholderText; font.pixelSize: 11 }
            }
        }

        Shape {
            id: lines
            x: 0
            width: parent.width
            height: parent.height * 0.62
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 26
            preferredRendererType: Shape.CurveRenderer
            readonly property var use: tab.points(tab.stats.useHistory, 0, 100, width, height)
            readonly property var heat: tab.points(tab.stats.tempHistory, 40, 100, width, height)

            ShapePath {
                strokeWidth: -1
                fillGradient: LinearGradient {
                    y1: 0; y2: lines.height
                    GradientStop { position: 0; color: Qt.alpha(palette.windowText, 0.2) }
                    GradientStop { position: 1; color: Qt.alpha(palette.windowText, 0) }
                }
                PathPolyline { path: tab.fillPoints(lines.use, lines.height) }
            }
            ShapePath {
                strokeColor: palette.windowText
                strokeWidth: 1.6
                fillColor: "transparent"
                PathPolyline { path: lines.use }
            }
            ShapePath {
                strokeColor: tab.amber
                strokeWidth: 1.6
                strokeStyle: ShapePath.DashLine
                dashPattern: [2.5, 2]
                fillColor: "transparent"
                PathPolyline { path: lines.heat }
            }
        }

        Text {
            x: 16
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 10
            text: "1 min ago"
            color: palette.mid
            font.pixelSize: 10
        }
        Text {
            anchors.right: parent.right
            anchors.rightMargin: 16
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 10
            text: "now"
            color: palette.mid
            font.pixelSize: 10
        }
    }
    Item {
        id: facts
        width: graph.width
        height: 16
        anchors.bottom: parent.bottom
        Text {
            x: 4
            text: tab.stats.threads + " threads" + (tab.stats.clockGHz > 0 ? " · " + tab.stats.clockGHz.toFixed(1) + " GHz" : "")
            color: palette.placeholderText
            font.pixelSize: 12
        }
        Text {
            anchors.right: parent.right
            anchors.rightMargin: 4
            text: L.uptimeText(tab.stats.uptimeSeconds)
            color: palette.placeholderText
            font.pixelSize: 12
        }
    }

    // Right: the rest
    Column {
        id: rows
        anchors.left: graph.right
        anchors.leftMargin: 28
        anchors.right: parent.right
        anchors.top: parent.top
        spacing: 12

        StatRow {
            icon: "dialog-memory-symbolic"
            label: "Memory"
            fraction: tab.stats.memTotal > 0 ? tab.stats.memUsed / tab.stats.memTotal : 0
            valueText: tab.bold(L.gb(tab.stats.memUsed)) + " of " + L.gb(tab.stats.memTotal) + " GB"
        }
        StatRow {
            objectName: "gpuRow"
            visible: tab.stats.gpuPercent >= 0
            icon: "video-card-symbolic"
            label: "Graphics"
            fraction: tab.stats.gpuPercent / 100
            valueText: tab.bold(tab.stats.gpuPercent + "%") + " busy" + (tab.stats.gpuTemp >= 0 ? " · " + tab.stats.gpuTemp + "°C" : "")
        }
        StatRow {
            readonly property real used: tab.stats.diskTotal > 0 ? 1 - tab.stats.diskFree / tab.stats.diskTotal : 0
            icon: "drive-harddisk-symbolic"
            label: "Drive"
            fraction: used
            barColor: used >= 0.9 ? tab.amber : palette.windowText
            valueText: tab.bold(L.gb(tab.stats.diskFree) + " GB") + " free of " + L.gb(tab.stats.diskTotal)
        }
        StatRow {
            objectName: "batteryRow"
            visible: tab.stats.batteryPercent >= 0
            icon: "battery-symbolic"
            label: "Battery"
            fraction: tab.stats.batteryPercent / 100
            barColor: tab.stats.charging ? tab.green : palette.windowText
            valueText: L.batteryLine(tab.stats.batteryPercent, tab.stats.charging, tab.stats.batteryWatts, tab.stats.batteryMinutes)
                .replace(/^(\d+%)/, m => tab.bold(m))
        }
        StatRow {
            icon: tab.stats.networkName === "Wired" ? "network-wired-symbolic" : tab.stats.networkName === "Offline" ? "network-offline-symbolic" : "network-wireless-symbolic"
            label: "Network"
            showBar: false
            valueText: tab.stats.networkName.replace(/&/g, "&amp;").replace(/</g, "&lt;")
            objectName: "netName"
            Text {
                objectName: "netRates"
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                textFormat: Text.StyledText
                text: "↓ " + tab.bold(L.rateText(tab.stats.rxRate)) + "   ↑ " + tab.bold(L.rateText(tab.stats.txRate))
                color: palette.placeholderText
                font.pixelSize: 12
                elide: Text.ElideRight
            }
        }

        Rectangle { width: parent.width; height: 1; color: palette.alternateBase }
        Item {
            width: parent.width
            height: 16
            Text {
                text: "Using the most right now"
                color: palette.placeholderText
                font.pixelSize: 12
            }
            Text {
                objectName: "openMonitor"
                visible: tab.stats.hasMonitor
                anchors.right: parent.right
                text: "Open System Monitor"
                color: palette.link
                font.pixelSize: 12
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: tab.stats.openMonitor()
                }
            }
        }

        Repeater {
            model: tab.shownApps
            delegate: Item {
                id: app
                required property var modelData
                required property int index
                readonly property bool asking: tab.confirming === modelData.key
                objectName: "appRow-" + index
                width: rows.width
                height: 26

                Rectangle {
                    visible: app.asking
                    anchors.fill: parent
                    anchors.rightMargin: -4
                    radius: 13
                    color: palette.base
                }
                Kirigami.Icon {
                    id: appIcon
                    source: app.modelData.icon
                    width: 18
                    height: 18
                    anchors.verticalCenter: parent.verticalCenter
                }
                // Normal state
                Text {
                    visible: !app.asking
                    x: 30
                    width: parent.width - 30 - 70 - 70 - 64 - 30
                    anchors.verticalCenter: parent.verticalCenter
                    text: app.modelData.name
                    textFormat: Text.PlainText
                    color: palette.windowText
                    font.pixelSize: 13
                    elide: Text.ElideRight
                }
                Text {
                    visible: !app.asking
                    x: parent.width - 64 - 70 - 70 - 20
                    width: 70
                    anchors.verticalCenter: parent.verticalCenter
                    horizontalAlignment: Text.AlignRight
                    textFormat: Text.StyledText
                    text: app.modelData.cpu >= 0 ? tab.bold(app.modelData.cpu + "%") + " CPU" : "—"
                    color: palette.placeholderText
                    font.pixelSize: 12
                }
                Text {
                    visible: !app.asking
                    x: parent.width - 64 - 70 - 10
                    width: 70
                    anchors.verticalCenter: parent.verticalCenter
                    horizontalAlignment: Text.AlignRight
                    text: L.formatSize(app.modelData.memory)
                    color: palette.placeholderText
                    font.pixelSize: 12
                }
                Item {
                    visible: !app.asking
                    width: 64
                    height: 24
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    Text {
                        objectName: "appDesktop-" + app.index
                        visible: !app.modelData.quittable
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Desktop"
                        color: palette.mid
                        font.pixelSize: 12
                    }
                    Rectangle {
                        objectName: "appQuit-" + app.index
                        visible: app.modelData.quittable
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: quitLabel.implicitWidth + 24
                        height: 24
                        radius: 12
                        color: quitArea.containsMouse ? palette.dark : palette.button
                        Text {
                            id: quitLabel
                            anchors.centerIn: parent
                            text: "Stop"
                            color: palette.windowText
                            font.pixelSize: 12
                        }
                        MouseArea {
                            id: quitArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: tab.confirming = app.modelData.key
                        }
                    }
                }
                // Asking state; built only for the row being asked, so the buttons are unique.
                Loader {
                    active: app.asking
                    anchors.fill: parent
                    sourceComponent: Item {
                        Text {
                            x: 30
                            width: parent.width - 30 - 160
                            anchors.verticalCenter: parent.verticalCenter
                            textFormat: Text.StyledText
                            text: "Stop " + app.modelData.name.replace(/&/g, "&amp;").replace(/</g, "&lt;") + "? <font color='" + palette.placeholderText + "'>Unsaved work in it is lost.</font>"
                            color: palette.windowText
                            font.pixelSize: 12
                            elide: Text.ElideRight
                        }
                        Row {
                            anchors.right: parent.right
                            anchors.rightMargin: 4
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 6
                            Rectangle {
                                objectName: "confirmCancel"
                                width: cancelLabel.implicitWidth + 24
                                height: 24
                                radius: 12
                                color: palette.button
                                Text { id: cancelLabel; anchors.centerIn: parent; text: "Cancel"; color: palette.windowText; font.pixelSize: 12 }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: tab.confirming = "" }
                            }
                            Rectangle {
                                objectName: "confirmQuit"
                                width: confirmLabel.implicitWidth + 24
                                height: 24
                                radius: 12
                                color: "#d70015"
                                Text { id: confirmLabel; anchors.centerIn: parent; text: "Stop"; color: "#ffffff"; font.pixelSize: 12; font.weight: Font.DemiBold }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        tab.stats.quitApp(app.modelData.key)
                                        tab.confirming = ""
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
