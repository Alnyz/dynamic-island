import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Dialogs
import QtQuick.Layouts
import QtQuick.Shapes
import org.kde.kirigami as Kirigami
import "logic.js" as L

// Settings → Themes: a preview each, plus saving, importing and deleting the user's own.
// store is ThemeStore, or a fake in tests.
ColumnLayout {
    id: picker

    required property var prefs
    property var store: null

    // Themes that can be read: [{ key, id, own, name, author, look }].
    readonly property var themes: {
        const out = []
        for (const s of store && prefs ? store.themes : []) {
            const read = L.parseTheme(s.text, prefs.defaults)
            if (!read)
                continue
            read.look.style.background = s.background
            out.push(Object.assign({ key: s.key, id: s.id, own: s.own }, read))
        }
        return out
    }
    // The applied theme, until something about the look is changed.
    readonly property string activeKey: {
        const theme = prefs ? find(prefs.style.appliedTheme) : null
        return theme && L.sameLook(L.currentLook(prefs), theme.look) ? theme.key : ""
    }
    property string error: ""

    function find(key) { return themes.find(s => s.key === key) || null }

    // A look that is in no theme is saved first, so one click never loses what the user set up.
    function keepLook() {
        const look = L.currentLook(prefs)
        if (themes.some(s => L.sameLook(s.look, look)))
            return ""
        const known = themes.slice()
        let active = prefs.style.appliedTheme
        for (;;) {
            const name = L.myLookName(active, known)
            const key = "own:" + name.toLowerCase().replace(/ /g, "-")
            const saved = store.save(name, "", look, key === active && find(key) !== null)
            if (!saved.exists)
                return saved.error
            // A folder that isn't listed, because its theme can't be read. Leave it alone, even if it's the one in use.
            active = ""
            known.push({ key: key, name: name })
        }
    }

    function apply(key) {
        error = keepLook()
        const theme = find(key)
        if (error || !theme)
            return
        L.applyLook(prefs, theme.look)
        prefs.style.appliedTheme = key
    }

    // Saving a look first rebuilds the previews; the one picked with the keyboard keeps the focus.
    property string refocus: ""
    function pick(key, focused) {
        refocus = focused ? key : ""
        apply(key)
        refocus = ""
    }

    function saveAs(name, author, replace) {
        const saved = store.save(name, author, L.currentLook(prefs), replace)
        error = saved.error
        if (saved.exists)
            askReplace(saved.key, () => saveAs(name, author, true))
        const theme = saved.exists || saved.error ? null : find(saved.key)
        if (!theme)
            return
        prefs.style.appliedTheme = theme.key
        prefs.style.background = theme.look.style.background
        openFolder(theme.id)
    }

    function importFrom(folder, replace) {
        const read = store.importFolder(folder, replace)
        error = read.error
        if (read.exists)
            askReplace(read.key, () => importFrom(folder, true))
    }

    // Names the theme that would go: another name can lead to the same folder.
    function askReplace(key, action) {
        const old = find(key)
        ask("This replaces your theme “" + (old ? old.name : key.replace("own:", "")) + "”.", "Replace", action)
    }

    function askRemove(key) {
        const theme = find(key)
        ask("Delete your theme “" + theme.name + "”?", "Delete", () => {
            error = store.remove(theme.id)
            // Its picture went with it.
            if (!error && theme.look.style.background && L.samePicture(prefs.style.background, theme.look.style.background))
                prefs.style.background = ""
        })
    }

    function openFolder(id) {
        const url = store.folderUrl(id)
        if (url.toString())
            Qt.openUrlExternally(url)
    }

    // One question at a time, for replacing and deleting.
    readonly property bool asking: question.visible
    readonly property alias questionText: questionLabel.text
    function ask(text, yes, action) {
        question.action = action
        question.yes = yes
        questionLabel.text = text
        question.open()
    }
    function confirm() { question.accept() }

    visible: store !== null
    spacing: Kirigami.Units.largeSpacing

    Flow {
        Layout.fillWidth: true
        spacing: Kirigami.Units.largeSpacing
        Repeater {
            model: picker.themes
            delegate: Preview {}
        }
    }

    RowLayout {
        spacing: Kirigami.Units.smallSpacing
        QQC.Button {
            text: "Save as theme…"
            icon.name: "document-save-as"
            onClicked: {
                themeName.text = ""
                themeAuthor.text = ""
                saveDialog.open()
                themeName.forceActiveFocus()
            }
        }
        QQC.Button {
            text: "Import folder…"
            icon.name: "document-import"
            onClicked: folderDialog.open()
        }
    }

    QQC.Label {
        objectName: "themeError"
        visible: picker.error !== ""
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        color: Kirigami.Theme.negativeTextColor
        text: picker.error
    }

    FolderDialog {
        id: folderDialog
        title: "Choose a theme's folder"
        onAccepted: picker.importFrom(selectedFolder, false)
    }

    QQC.Dialog {
        id: saveDialog
        title: "Save as theme"
        parent: QQC.Overlay.overlay
        anchors.centerIn: parent
        modal: true
        width: 380
        standardButtons: QQC.Dialog.Save | QQC.Dialog.Cancel
        onAccepted: picker.saveAs(themeName.text.trim(), themeAuthor.text.trim(), false)
        Binding {
            target: saveDialog.standardButton(QQC.Dialog.Save)
            property: "enabled"
            value: themeName.text.trim() !== ""
        }
        Kirigami.FormLayout {
            QQC.TextField {
                id: themeName
                Kirigami.FormData.label: "Name:"
                maximumLength: 40
                onAccepted: if (text.trim()) saveDialog.accept()
            }
            QQC.TextField {
                id: themeAuthor
                Kirigami.FormData.label: "Made by:"
                placeholderText: "Optional"
                maximumLength: 40
                onAccepted: if (themeName.text.trim()) saveDialog.accept()
            }
        }
    }

    QQC.Dialog {
        id: question
        property var action: null
        property string yes: ""
        parent: QQC.Overlay.overlay
        anchors.centerIn: parent
        modal: true
        onAccepted: action()
        QQC.Label { id: questionLabel; textFormat: Text.PlainText }
        footer: QQC.DialogButtonBox {
            QQC.Button {
                text: question.yes
                QQC.DialogButtonBox.buttonRole: QQC.DialogButtonBox.AcceptRole
            }
            QQC.Button {
                text: "Cancel"
                QQC.DialogButtonBox.buttonRole: QQC.DialogButtonBox.RejectRole
            }
        }
    }

    QQC.Menu {
        id: menu
        property string key: ""
        QQC.MenuItem {
            text: "Open folder"
            icon.name: "folder-open"
            onTriggered: picker.openFolder(picker.find(menu.key).id)
        }
        QQC.MenuItem {
            text: "Delete…"
            icon.name: "edit-delete"
            onTriggered: picker.askRemove(menu.key)
        }
    }

    // The open island in miniature, on a stand-in for a wallpaper.
    component Preview: QQC.AbstractButton {
        id: preview
        required property var modelData
        readonly property var look: modelData.look.style
        readonly property var shape: modelData.look.shape
        readonly property bool active: picker.activeKey === modelData.key
        readonly property bool light: look.mode === "light" || (look.mode === "system" && Kirigami.Theme.backgroundColor.hslLightness > 0.5)
        readonly property var solid: L.themeColors(light, look.color)
        readonly property var colors: L.ownColors(look.glass ? L.glassColors(solid) : solid,
            { text: look.textColor, dim: look.dimTextColor, card: look.cardColor, button: look.buttonColor }, look.glass)

        function openMenu(x, y) {
            menu.key = modelData.key
            menu.popup(preview, x, y)
        }

        objectName: "theme-" + (modelData.own ? "own-" : "") + modelData.id
        text: modelData.name
        width: 124
        focusPolicy: Qt.StrongFocus
        Accessible.role: Accessible.RadioButton
        Accessible.name: text
        Accessible.checked: active
        onClicked: picker.pick(modelData.key, activeFocus)
        Component.onCompleted: if (picker.refocus === modelData.key) forceActiveFocus(Qt.TabFocusReason)
        Keys.onMenuPressed: if (modelData.own) openMenu(0, height)
        QQC.ToolTip.visible: hovered
        QQC.ToolTip.delay: Kirigami.Units.toolTipDelay
        QQC.ToolTip.text: (modelData.author ? "By " + modelData.author : modelData.name)
                          + (modelData.own ? "\nRight-click to open its folder or delete it" : "")
        TapHandler {
            enabled: preview.modelData.own
            acceptedButtons: Qt.RightButton
            onTapped: point => preview.openMenu(point.position.x, point.position.y)
        }

        contentItem: Column {
            spacing: Kirigami.Units.smallSpacing
            Rectangle {
                width: 124
                height: 74
                radius: Kirigami.Units.cornerRadius
                color: "transparent"
                border.width: preview.active || preview.visualFocus ? 2 : 0
                border.color: preview.visualFocus && !preview.active ? Kirigami.Theme.focusColor : Kirigami.Theme.highlightColor
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 4
                    radius: Kirigami.Units.cornerRadius
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: "#6f8fb5" }
                        GradientStop { position: 1; color: "#c08fa8" }
                    }
                    Item {
                        id: mini
                        readonly property bool pill: preview.look.look === "pill"
                        readonly property real r: Math.min(12, preview.shape.radius * 0.7)
                        x: 10
                        y: pill ? 6 : 0
                        width: parent.width - 20
                        height: 50
                        Image {
                            id: image
                            anchors.fill: parent
                            source: preview.look.background
                            sourceSize.width: 256
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            cache: false
                            visible: false
                            layer.enabled: true
                        }
                        Shape {
                            anchors.fill: parent
                            preferredRendererType: Shape.CurveRenderer
                            opacity: preview.look.glass ? 0.55 : preview.look.opacity / 100
                            ShapePath {
                                strokeWidth: -1
                                fillColor: preview.colors.window
                                fillItem: image.status === Image.Ready ? image : null
                                PathRectangle {
                                    width: mini.width
                                    height: mini.height
                                    bottomLeftRadius: mini.r
                                    bottomRightRadius: mini.r
                                    topLeftRadius: mini.pill ? mini.r : 0
                                    topRightRadius: mini.pill ? mini.r : 0
                                }
                            }
                        }
                        Rectangle { x: 8; y: 8; width: 34; height: 4; radius: 2; color: preview.colors.windowText }
                        Rectangle { x: 8; y: 16; width: 22; height: 3; radius: 1.5; color: preview.colors.placeholderText }
                        Rectangle { x: mini.width - 16; y: 7; width: 9; height: 9; radius: 4.5; color: preview.look.accent }
                        Rectangle { x: 8; y: 26; width: mini.width - 42; height: 16; radius: 4; color: preview.colors.base }
                        Rectangle { x: mini.width - 28; y: 26; width: 20; height: 16; radius: 4; color: preview.colors.button }
                    }
                }
            }
            QQC.Label {
                width: 124
                text: preview.text
                elide: Text.ElideRight
                horizontalAlignment: Text.AlignHCenter
                font.bold: preview.active
            }
        }
    }
}
