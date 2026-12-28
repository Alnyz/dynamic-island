import QtQuick
import QtQuick.Controls as QQC
import "logic.js" as L

Rectangle {
    id: pill

    property string text
    property string iconName
    property string toolTip
    property bool primary: false
    property bool selected: false
    signal clicked()

    // On a pale accent the theme's light text would be lost, so the main button turns to dark text.
    readonly property color ink: selected ? palette.window
        : primary && L.contrastRatio(palette.windowText, palette.accent) < 3 ? (L.wantsDarkText(palette.accent) ? "#111113" : "#ffffff")
        : palette.windowText

    height: 40
    width: text === "" ? height : content.implicitWidth + (height > 32 ? 36 : 26)
    radius: height / 2
    color: primary ? (area.containsMouse ? Qt.lighter(palette.accent, 1.15) : palette.accent)
         : selected ? palette.windowText
         : area.containsMouse ? palette.button : (height > 32 ? palette.alternateBase : palette.base)
    Behavior on color { ColorAnimation { duration: 150 } }

    Row {
        id: content
        anchors.centerIn: parent
        spacing: 8
        scale: area.pressed ? 0.88 : 1
        Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.InOutQuad } }
        GlyphIcon {
            visible: pill.iconName !== ""
            anchors.verticalCenter: parent.verticalCenter
            width: 16
            height: 16
            name: pill.iconName
            color: pill.ink
        }
        Text {
            visible: pill.text !== ""
            anchors.verticalCenter: parent.verticalCenter
            text: pill.text
            color: pill.ink
            font.pixelSize: pill.height > 32 ? 13 : 12
            font.weight: pill.primary || pill.selected ? Font.DemiBold : Font.Normal
        }
    }
    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        onClicked: pill.clicked()
    }
    QQC.ToolTip.visible: pill.toolTip !== "" && area.containsMouse
    QQC.ToolTip.text: pill.toolTip
    QQC.ToolTip.delay: 500
}
