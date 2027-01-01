import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import QtQuick.Dialogs
import QtCore
import org.kde.kirigami as Kirigami
import "logic.js" as L

QQC.ApplicationWindow {
    id: win

    required property var prefs
    property var calendar: null
    // { lat, lon, country } the prayer times are for; country picks the automatic method.
    property var prayerPlace: null
    // The AppConfig singleton; passed in so the window also loads without the C++ module (tests).
    property var appConfig: null
    // BlurSettings: KWin's blur strength. Passed in, like appConfig, so tests load without it.
    property var blur: null
    // ThemeStore, passed in for the same reason; without it the themes aren't shown.
    property var themeStore: null
    signal tourRequested()

    title: "Dynamic Island settings"
    width: 760
    height: 600
    minimumWidth: 620
    minimumHeight: 400
    // The island is a layer-shell surface, which can't parent a normal window.
    transientParent: null

    readonly property var calendarUrls: L.toList(prefs.calendar.icsUrls)
    readonly property var disabledUrls: L.toList(prefs.calendar.disabled)
    readonly property var lyricSourcesOff: L.toList(prefs.behaviour.lyricSourcesOff)
    readonly property int activeQuickCount: L.quickButtonsShown(win.prefs.quickButtonStates).length
    readonly property bool quickLimitReached: activeQuickCount >= L.QUICK_BUTTONS_MAX
    readonly property var links: L.parseLinks(prefs.tools.links)
    readonly property var knownApps: L.parseKnownApps(prefs.history.known)
    readonly property var offApps: L.toList(prefs.history.off)
    readonly property var urgentApps: L.toList(prefs.fullScreen.urgent)

    function saveLinks(list) { prefs.tools.links = JSON.stringify(list) }
    function moved(list, from, to) {
        const out = list.slice()
        out.splice(to, 0, out.splice(from, 1)[0])
        return out
    }

    function toggled(list, item, on) {
        const rest = list.filter(x => x !== item)
        return on ? rest.concat([item]) : rest
    }

    property int page: 0

    // Search: matches the text of every label, switch, check box and button on the pages.
    property string query: ""
    // Filled when the query changes, not as a binding: the labels' text isn't bindable from here.
    property var results: []
    onQueryChanged: results = query.trim().length >= 2 ? searchFor(query) : []
    function searchFor(q) {
        const words = q.toLowerCase().trim().split(/\s+/)
        const out = []
        const seen = {}
        for (let i = 0; i < stack.children.length; ++i) {
            const pg = stack.children[i]
            collectText(pg, i, pg.title, words, out, seen)
        }
        return out.slice(0, 40)
    }
    function collectText(item, pageIndex, pageTitle, words, out, seen) {
        // Text fields hold what the user typed, not a setting's name.
        const editable = item.cursorPosition !== undefined
        if (!editable && typeof item.text === "string" && item.text.length > 1 && item.objectName !== "searchSkip") {
            const label = item.text.replace(/:$/, "").replace(/&/g, "")
            const hay = (label + " " + pageTitle).toLowerCase()
            const key = pageIndex + "|" + label
            if (!seen[key] && label !== pageTitle && words.every(w => hay.includes(w))) {
                seen[key] = true
                out.push({ label: label, page: pageIndex, pageTitle: pageTitle, item: item })
            }
        }
        for (let c = 0; c < item.children.length; ++c)
            collectText(item.children[c], pageIndex, pageTitle, words, out, seen)
    }
    // Opens a result's page, scrolls it into view and flashes it.
    function reveal(r) {
        query = ""
        page = r.page
        const pg = stack.children[r.page]
        Qt.callLater(() => {
            const flick = pg.contentItem
            const p = r.item.mapToItem(flick.contentItem, 0, 0)
            flick.contentY = Math.max(0, Math.min(p.y - 40, flick.contentHeight - flick.height))
            const q = r.item.mapToItem(win.contentItem, 0, 0)
            flash.x = q.x - 6
            flash.y = q.y - 4
            flash.width = r.item.width + 12
            flash.height = r.item.height + 8
            flash.target = r.item
            flashAnim.restart()
        })
    }
    readonly property var pages: [
            { label: "Look", icon: "preferences-desktop-theme-global" },
            { label: "Themes", icon: "preferences-desktop-color" },
            { label: "Behaviour", icon: "preferences-system-windows-behavior" },
            { label: "Alerts", icon: "preferences-desktop-notification" },
            { label: "When idle", icon: "preferences-desktop-screensaver" },
            { label: "Calendar", icon: "view-calendar" },
            { label: "Weather", icon: "weather-few-clouds" },
            { label: "Prayer times", icon: "chronometer" },
            { label: "Quick buttons", icon: "view-grid" },
            { label: "Quick links", icon: "link" },
            { label: "General", icon: "preferences-system" }
    ]

    RowLayout {
        anchors.fill: parent
        spacing: 0

        // One page per topic, so no single page turns into a long scroll.
        ColumnLayout {
            Layout.fillHeight: true
            Layout.preferredWidth: 190
            Layout.maximumWidth: 190
            spacing: 0
        Kirigami.SearchField {
            id: search
            objectName: "settingsSearch"
            Layout.fillWidth: true
            Layout.margins: Kirigami.Units.smallSpacing
            placeholderText: "Search settings"
            text: win.query
            onTextChanged: win.query = text
            Keys.onReturnPressed: if (win.results.length) win.reveal(win.results[0])
            Keys.onEscapePressed: win.query = ""
        }
        QQC.Label {
            objectName: "searchEmpty"
            visible: win.query.trim().length >= 2 && win.results.length === 0
            Layout.fillWidth: true
            Layout.margins: Kirigami.Units.largeSpacing
            text: "Nothing matches."
            opacity: 0.7
            wrapMode: Text.WordWrap
        }
        QQC.ScrollView {
            visible: win.results.length > 0
            Layout.fillWidth: true
            Layout.fillHeight: true
            ListView {
                objectName: "searchResults"
                model: win.results
                delegate: QQC.ItemDelegate {
                    required property var modelData
                    required property int index
                    objectName: "searchResult" + index
                    width: ListView.view.width
                    contentItem: Column {
                        QQC.Label {
                            width: parent.width
                            text: modelData.label
                            elide: Text.ElideRight
                        }
                        QQC.Label {
                            width: parent.width
                            text: modelData.pageTitle
                            font: Kirigami.Theme.smallFont
                            opacity: 0.7
                        }
                    }
                    onClicked: win.reveal(modelData)
                }
            }
        }
        QQC.ScrollView {
            visible: win.query.trim().length < 2
            Layout.fillWidth: true
            Layout.fillHeight: true
            ListView {
                topMargin: Kirigami.Units.smallSpacing
                model: win.pages
                delegate: QQC.ItemDelegate {
                    required property var modelData
                    required property int index
                    width: ListView.view.width
                    text: modelData.label
                    icon.name: modelData.icon
                    highlighted: win.page === index
                    onClicked: win.page = index
                }
            }
        }
        }
        Kirigami.Separator { Layout.fillHeight: true }
        StackLayout {
            id: stack
            Layout.fillWidth: true
            Layout.fillHeight: true
            currentIndex: win.page
            Page {
                title: "Look"
                Kirigami.FormLayout {
                    Layout.fillWidth: true
                    QQC.ButtonGroup { id: lookGroup }
                    QQC.RadioButton {
                        Kirigami.FormData.label: "Style:"
                        text: "Notch, joined to the top edge"
                        QQC.ButtonGroup.group: lookGroup
                        checked: win.prefs.style.look === "notch"
                        onToggled: win.prefs.style.look = "notch"
                    }
                    QQC.RadioButton {
                        text: "Pill, floating below the edge"
                        QQC.ButtonGroup.group: lookGroup
                        checked: win.prefs.style.look === "pill"
                        onToggled: win.prefs.style.look = "pill"
                    }
                    RowLayout {
                        Kirigami.FormData.label: "Accent colour:"
                        spacing: 8
                        Repeater {
                            model: ["#0a84ff", "#5e5ce6", "#bf5af2", "#ff375f", "#ff453a", "#ff9f0a", "#ffd60a", "#30d158", "#64d2ff", "#8e8e93"]
                            delegate: Rectangle {
                                required property string modelData
                                readonly property bool current: win.prefs.style.accent.toLowerCase() === modelData
                                width: 26
                                height: 26
                                radius: 13
                                color: modelData
                                border.width: current ? 3 : 0
                                border.color: Kirigami.Theme.textColor
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: win.prefs.style.accent = parent.modelData
                                }
                            }
                        }
                        QQC.Button {
                            text: "Custom…"
                            icon.name: "color-picker"
                            onClicked: accentDialog.open()
                        }
                    }
                    QQC.CheckBox {
                        objectName: "coverTint"
                        text: "Tint music controls with the cover's colour"
                        checked: win.prefs.style.coverTint
                        onToggled: win.prefs.style.coverTint = checked
                    }
                    QQC.CheckBox {
                        objectName: "systemIcons"
                        Kirigami.FormData.label: "Icons:"
                        text: "Use system icons"
                        checked: win.prefs.style.systemIcons
                        onToggled: win.prefs.style.systemIcons = checked
                    }
                    QQC.CheckBox {
                        objectName: "systemFont"
                        Kirigami.FormData.label: "Font:"
                        text: "Use system font"
                        checked: win.prefs.style.systemFont
                        onToggled: win.prefs.style.systemFont = checked
                    }
                    QQC.ComboBox {
                        objectName: "modePicker"
                        Kirigami.FormData.label: "Colours:"
                        textRole: "label"
                        valueRole: "key"
                        model: [{ key: "dark", label: "Dark" }, { key: "light", label: "Light" }, { key: "system", label: "Follow Plasma" }]
                        currentIndex: Math.max(0, model.findIndex(m => m.key === win.prefs.style.theme))
                        onActivated: win.prefs.style.theme = currentValue
                    }
                    RowLayout {
                        Kirigami.FormData.label: "Island colour:"
                        spacing: 8
                        Repeater {
                            model: ["", "#000000", "#1c1c1e", "#0b1f33", "#1e1033", "#0f2a1d", "#2a1512", "#f2f2f7", "#fff4dc"]
                            delegate: Rectangle {
                                required property string modelData
                                required property int index
                                objectName: "islandColor" + index
                                readonly property bool current: (win.prefs.style.color || "").toLowerCase() === modelData
                                width: 26
                                height: 26
                                radius: 13
                                // The first one follows dark or light, shown half dark, half light.
                                color: modelData || "#000000"
                                border.width: current ? 3 : 1
                                border.color: current ? Kirigami.Theme.highlightColor : Kirigami.Theme.disabledTextColor
                                Rectangle {
                                    visible: parent.modelData === ""
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.rightMargin: parent.border.width
                                    width: parent.width / 2 - parent.border.width
                                    height: parent.height - 2 * parent.border.width
                                    radius: height / 2
                                    color: "#f2f2f7"
                                }
                                QQC.ToolTip.visible: swatchArea.containsMouse
                                QQC.ToolTip.text: modelData === "" ? "Follow dark or light" : modelData
                                MouseArea {
                                    id: swatchArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: win.prefs.style.color = parent.modelData
                                }
                            }
                        }
                        QQC.Button {
                            objectName: "islandColorCustom"
                            text: "Custom…"
                            icon.name: "color-picker"
                            onClicked: islandColorDialog.open()
                        }
                    }
                    ColorDialog {
                        id: islandColorDialog
                        title: "Choose the island's colour"
                        selectedColor: win.prefs.style.color || "#000000"
                        onAccepted: win.prefs.style.color = selectedColor.toString().slice(0, 7)
                    }
                    QQC.CheckBox {
                        objectName: "glass"
                        Kirigami.FormData.label: "Glass:"
                        text: "Clear glass below a solid top"
                        checked: win.prefs.style.glass
                        onToggled: win.prefs.style.glass = checked
                    }
                    SliderRow {
                        objectName: "glassTint"
                        Kirigami.FormData.label: "Glass tint:"
                        visible: win.prefs.style.glass
                        from: 0; to: 100; suffix: "%"
                        value: win.prefs.style.glassTint
                        onMoved: v => win.prefs.style.glassTint = v
                    }
                    QQC.CheckBox {
                        objectName: "refraction"
                        visible: win.prefs.style.glass && win.blur !== null && win.blur.canRefract
                        text: "Bend what is behind the edges, like a lens"
                        checked: win.blur !== null && win.blur.refraction
                        onToggled: win.blur.refraction = checked
                    }
                    QQC.Label {
                        visible: win.prefs.style.glass && win.blur !== null && win.blur.canRefract
                        Layout.maximumWidth: 380
                        wrapMode: Text.WordWrap
                        opacity: 0.7
                        font: Kirigami.Theme.smallFont
                        text: "Better Blur DX does this, for every blurred window. It blurs too: set the blur strength to 1 for the clearest glass."
                    }
                    SliderRow {
                        objectName: "islandOpacity"
                        // Glass sets its own opacity and blur.
                        visible: !win.prefs.style.glass
                        Kirigami.FormData.label: "Opacity:"
                        from: 20; to: 100; suffix: "%"
                        value: L.islandOpacity(win.prefs.style.opacity, win.prefs.style.translucent)
                        onMoved: v => win.prefs.style.opacity = v
                    }
                    QQC.CheckBox {
                        objectName: "translucent"
                        visible: !win.prefs.style.glass
                        text: "Blur what shows through"
                        enabled: L.islandOpacity(win.prefs.style.opacity, win.prefs.style.translucent) < 100
                        checked: win.prefs.style.translucent
                        onToggled: {
                            // Old configs have no opacity yet; keep the one they see instead of letting it follow this box.
                            if (win.prefs.style.opacity < 0)
                                win.prefs.style.opacity = L.islandOpacity(-1, win.prefs.style.translucent)
                            win.prefs.style.translucent = checked
                        }
                    }
                    SliderRow {
                        objectName: "blurStrength"
                        Kirigami.FormData.label: "Blur strength:"
                        visible: win.blur !== null
                        enabled: win.blur !== null && win.blur.effect !== "" && (win.prefs.style.glass ? win.blur.refraction : win.prefs.style.translucent)
                        from: 1; to: 15; suffix: ""
                        value: win.blur ? win.blur.strength : 12
                        onMoved: v => win.blur.strength = v
                    }
                    QQC.Label {
                        visible: win.blur !== null
                        Layout.maximumWidth: 380
                        wrapMode: Text.WordWrap
                        opacity: 0.7
                        font: Kirigami.Theme.smallFont
                        text: win.blur && win.blur.effect === "" ? "No blur effect is running in KWin."
                            : "KWin has one blur strength for every window, so this changes the blur everywhere"
                              + (win.blur && win.blur.effect === "better_blur_dx" ? " (Better Blur DX's setting)." : ".")
                    }
                    QQC.CheckBox {
                        objectName: "liveBars"
                        text: "Level bars follow the sound"
                        checked: win.prefs.style.liveBars
                        onToggled: win.prefs.style.liveBars = checked
                    }
                    ColorDialog {
                        id: accentDialog
                        title: "Choose an accent colour"
                        selectedColor: win.prefs.style.accent
                        onAccepted: win.prefs.style.accent = selectedColor.toString()
                    }
                    Item { Kirigami.FormData.isSection: true }
                    SliderRow {
                        Kirigami.FormData.label: "Height:"
                        from: 24; to: 48; suffix: " px"
                        value: win.prefs.shape.height
                        onMoved: v => win.prefs.shape.height = v
                    }
                    SliderRow {
                        Kirigami.FormData.label: "Width when empty:"
                        from: 100; to: 320; suffix: " px"
                        value: win.prefs.shape.idleWidth
                        onMoved: v => win.prefs.shape.idleWidth = v
                    }
                    SliderRow {
                        Kirigami.FormData.label: "Width with music or timer:"
                        from: 160; to: 420; suffix: " px"
                        value: win.prefs.shape.compactWidth
                        onMoved: v => win.prefs.shape.compactWidth = v
                    }
                    SliderRow {
                        Kirigami.FormData.label: "Corner roundness:"
                        from: 0; to: 20; suffix: " px"
                        value: win.prefs.shape.radius
                        onMoved: v => win.prefs.shape.radius = v
                    }
                    SliderRow {
                        Kirigami.FormData.label: "Curves at the top:"
                        enabled: win.prefs.style.look === "notch"
                        from: 0; to: 16; suffix: " px"
                        value: win.prefs.shape.ears
                        onMoved: v => win.prefs.shape.ears = v
                    }
                    Item { Kirigami.FormData.isSection: true }
                    QQC.CheckBox {
                        Kirigami.FormData.label: "Top of the open panel:"
                        text: "Time"
                        checked: win.prefs.panel.time
                        onToggled: win.prefs.panel.time = checked
                    }
                    QQC.CheckBox {
                        text: "Date"
                        checked: win.prefs.panel.date
                        onToggled: win.prefs.panel.date = checked
                    }
                    QQC.CheckBox {
                        objectName: "hour12"
                        Kirigami.FormData.label: "Clock:"
                        text: "12-hour (3:45 PM)"
                        checked: win.prefs.panel.hour12
                        onToggled: win.prefs.panel.hour12 = checked
                    }
                }
            }
            Page {
                title: "Themes"
                ThemePicker {
                    id: themePicker
                    objectName: "themePicker"
                    Layout.fillWidth: true
                    Layout.leftMargin: Kirigami.Units.largeSpacing * 3
                    Layout.rightMargin: Kirigami.Units.largeSpacing * 3
                    prefs: win.prefs
                    store: win.themeStore
                }
                Kirigami.FormLayout {
                    Layout.fillWidth: true
                    Item {
                        Kirigami.FormData.isSection: true
                        Kirigami.FormData.label: "Make your own"
                    }
                    QQC.Label {
                        Layout.maximumWidth: 380
                        wrapMode: Text.WordWrap
                        opacity: 0.7
                        font: Kirigami.Theme.smallFont
                        text: "A theme saves these and everything about the style, colours and sizes in Look."
                    }
                    ColorRow { Kirigami.FormData.label: "Text colour:"; key: "textColor" }
                    ColorRow { Kirigami.FormData.label: "Secondary text:"; key: "dimTextColor" }
                    ColorRow { Kirigami.FormData.label: "Card colour:"; key: "cardColor" }
                    ColorRow { Kirigami.FormData.label: "Button colour:"; key: "buttonColor" }
                    RowLayout {
                        id: pictureRow
                        objectName: "backgroundPicture"
                        Kirigami.FormData.label: "Background picture:"
                        visible: win.themeStore !== null
                        spacing: 8
                        property string error: ""
                        function choose(url) {
                            error = win.themeStore.checkPicture(url)
                            if (!error)
                                win.prefs.style.background = url.toString()
                        }
                        QQC.Label {
                            Layout.maximumWidth: 200
                            elide: Text.ElideMiddle
                            text: decodeURIComponent(win.prefs.style.background.split("?")[0].split("/").pop()) || "None"
                        }
                        QQC.Button {
                            text: "Choose…"
                            icon.name: "document-open"
                            onClicked: pictureDialog.open()
                        }
                        QQC.Button {
                            objectName: "removePicture"
                            visible: win.prefs.style.background !== ""
                            text: "Remove"
                            icon.name: "edit-clear"
                            onClicked: win.prefs.style.background = ""
                        }
                    }
                    QQC.Label {
                        objectName: "pictureError"
                        visible: pictureRow.error !== ""
                        Layout.maximumWidth: 380
                        wrapMode: Text.WordWrap
                        color: Kirigami.Theme.negativeTextColor
                        text: pictureRow.error
                    }
                    FileDialog {
                        id: pictureDialog
                        title: "Choose a background picture"
                        nameFilters: ["Pictures (*.png *.jpg *.jpeg *.webp)"]
                        onAccepted: pictureRow.choose(selectedFile)
                    }
                }
            }
            Page {
                title: "Behaviour"
                Kirigami.FormLayout {
                    Layout.fillWidth: true
                    QQC.ComboBox {
                        objectName: "screenPicker"
                        Kirigami.FormData.label: "Show on:"
                        textRole: "label"
                        valueRole: "key"
                        readonly property string picked: win.prefs.behaviour.screen
                        readonly property var choices: {
                            const list = Array.from(Qt.application.screens, s => ({ key: s.name, label: s.manufacturer ? s.name + " (" + s.manufacturer + ")" : s.name }))
                            if (picked && !list.some(s => s.key === picked))
                                list.push({ key: picked, label: picked + " (not connected)" })
                            return [{ key: "", label: "Automatic" }].concat(list)
                        }
                        model: choices
                        currentIndex: Math.max(0, choices.findIndex(c => c.key === picked))
                        onActivated: win.prefs.behaviour.screen = currentValue
                    }
                    SliderRow {
                        Kirigami.FormData.label: "Switch music and timer every:"
                        from: 3; to: 30; suffix: " s"
                        value: win.prefs.behaviour.cycleSeconds
                        onMoved: v => win.prefs.behaviour.cycleSeconds = v
                    }
                    SliderRow {
                        Kirigami.FormData.label: "After a swipe, hold for:"
                        from: 5; to: 60; suffix: " s"
                        value: win.prefs.behaviour.swipeHoldSeconds
                        onMoved: v => win.prefs.behaviour.swipeHoldSeconds = v
                    }
                    SliderRow {
                        Kirigami.FormData.label: "Keep paused music for:"
                        from: 1; to: 60; suffix: " min"
                        value: win.prefs.behaviour.pausedMinutes
                        onMoved: v => win.prefs.behaviour.pausedMinutes = v
                    }
                    SliderRow {
                        objectName: "dropSlider"
                        Kirigami.FormData.label: "Hide and show animation:"
                        from: 0; to: 2000; suffix: " ms"
                        value: win.prefs.behaviour.dropMs
                        onMoved: v => win.prefs.behaviour.dropMs = v
                    }
                    QQC.CheckBox {
                        Kirigami.FormData.label: "Headphones:"
                        text: "Pause music when headphones or Bluetooth audio disconnect"
                        checked: win.prefs.behaviour.pauseOnUnplug
                        onToggled: win.prefs.behaviour.pauseOnUnplug = checked
                    }
                    QQC.CheckBox {
                        Kirigami.FormData.label: "Missing song covers:"
                        text: "Look up on iTunes (sends the artist and title to Apple)"
                        checked: win.prefs.behaviour.coverLookup
                        onToggled: win.prefs.behaviour.coverLookup = checked
                    }
                    QQC.CheckBox {
                        objectName: "lyricsSwitch"
                        Kirigami.FormData.label: "Lyrics:"
                        text: "Show lyrics in the Music tab (sends the song to the sources below when shown)"
                        checked: win.prefs.behaviour.lyrics
                        onToggled: win.prefs.behaviour.lyrics = checked
                    }
                    QQC.CheckBox {
                        objectName: "pillLyricsSwitch"
                        text: "Show the line being sung in place of the title on the pill"
                        enabled: win.prefs.behaviour.lyrics
                        checked: win.prefs.behaviour.pillLyrics
                        onToggled: win.prefs.behaviour.pillLyrics = checked
                    }
                    Repeater {
                        model: L.lyricSources
                        delegate: QQC.CheckBox {
                            required property var modelData
                            required property int index
                            objectName: "lyricSource_" + modelData.key
                            Kirigami.FormData.label: index === 0 ? "Lyrics sources:" : ""
                            text: modelData.label + " (" + modelData.note + ")"
                            enabled: win.prefs.behaviour.lyrics
                            checked: !win.lyricSourcesOff.includes(modelData.key)
                            onToggled: win.prefs.behaviour.lyricSourcesOff = win.toggled(win.lyricSourcesOff, modelData.key, !checked)
                        }
                    }
                    QQC.ButtonGroup { id: openGroup }
                    QQC.RadioButton {
                        Kirigami.FormData.label: "Open the panel:"
                        text: "On click"
                        QQC.ButtonGroup.group: openGroup
                        checked: !win.prefs.behaviour.openOnHover
                        onToggled: win.prefs.behaviour.openOnHover = false
                    }
                    QQC.RadioButton {
                        text: "When the pointer rests on it"
                        QQC.ButtonGroup.group: openGroup
                        checked: win.prefs.behaviour.openOnHover
                        onToggled: win.prefs.behaviour.openOnHover = true
                    }
                }
            }
            Page {
                title: "Alerts"
                Kirigami.FormLayout {
                    Layout.fillWidth: true
                    Repeater {
                        model: [
                            { key: "levels", label: "Volume and brightness (hides Plasma's box)" },
                            { key: "notifications", label: "Notifications (hides Plasma's popups)" },
                            { key: "privacy", label: "Microphone and camera in use" },
                            { key: "devices", label: "Bluetooth devices connecting" },
                            { key: "meetings", label: "Join button for meetings" },
                            { key: "power", label: "Charger plugged in or out" },
                            { key: "jobs", label: "Downloads and file copies" },
                            { key: "internet", label: "Internet down or back" },
                            { key: "disk", label: "Drive almost full" },
                            { key: "events", label: "Calendar events 5 minutes before" },
                            { key: "quakes", label: "Earthquakes felt near you (Indonesia, from BMKG)" },
                            { key: "vpn", label: "VPN connecting or dropping" },
                            { key: "memory", label: "Memory almost full" },
                            { key: "heat", label: "Processor too hot" }
                        ]
                        delegate: QQC.CheckBox {
                            required property var modelData
                            required property int index
                            Kirigami.FormData.label: index === 0 ? "Show:" : ""
                            text: modelData.label
                            checked: win.prefs.show[modelData.key]
                            onToggled: win.prefs.show[modelData.key] = checked
                        }
                    }

                    // What still comes in front of a full-screen game or film.
                    Item { Kirigami.FormData.isSection: true }
                    Repeater {
                        model: [
                            { key: "levels", label: "Volume and brightness" },
                            { key: "jobs", label: "Downloads and file copies" },
                            { key: "privacy", label: "Microphone and camera in use" },
                            { key: "devices", label: "Bluetooth devices connecting" },
                            { key: "power", label: "Charger plugged in or out" },
                            { key: "prayer", label: "Prayer times" },
                            { key: "allNotifications", label: "Show all notifications" }
                        ]
                        delegate: QQC.CheckBox {
                            required property var modelData
                            required property int index
                            objectName: "fullScreen-" + modelData.key
                            Kirigami.FormData.label: index === 0 ? "Over full-screen apps:" : ""
                            text: modelData.label
                            checked: win.prefs.fullScreen[modelData.key]
                            onToggled: win.prefs.fullScreen[modelData.key] = checked
                        }
                    }
                    ColumnLayout {
                        Kirigami.FormData.label: "Urgent apps:"
                        spacing: 0
                        QQC.Label {
                            visible: win.knownApps.length === 0
                            text: "Apps show up here once they send a notification."
                            opacity: 0.7
                        }
                        Repeater {
                            model: win.knownApps
                            delegate: RowLayout {
                                id: urgent
                                required property var modelData
                                QQC.CheckBox {
                                    id: urgentBox
                                    objectName: "urgentApp-" + urgent.modelData.key
                                    enabled: !win.prefs.fullScreen.allNotifications
                                    checked: win.urgentApps.includes(urgent.modelData.key)
                                    onToggled: win.prefs.fullScreen.urgent = win.toggled(win.urgentApps, urgent.modelData.key, checked)
                                }
                                Kirigami.Icon {
                                    enabled: urgentBox.enabled
                                    implicitWidth: Kirigami.Units.iconSizes.small
                                    implicitHeight: Kirigami.Units.iconSizes.small
                                    source: urgent.modelData.icon || "preferences-desktop-notification"
                                    fallback: "preferences-desktop-notification"
                                }
                                QQC.Label {
                                    enabled: urgentBox.enabled
                                    text: urgent.modelData.name
                                }
                            }
                        }
                    }

                    Item { Kirigami.FormData.isSection: true }
                    QQC.CheckBox {
                        objectName: "historySave"
                        Kirigami.FormData.label: "History:"
                        text: "Save notifications"
                        checked: win.prefs.history.save
                        onToggled: win.prefs.history.save = checked
                    }
                    QQC.ComboBox {
                        objectName: "historyDays"
                        Kirigami.FormData.label: "Keep them for:"
                        enabled: win.prefs.history.save
                        textRole: "label"
                        valueRole: "days"
                        readonly property var choices: [
                            { days: 1, label: "1 day" },
                            { days: 7, label: "7 days" },
                            { days: 30, label: "30 days" }
                        ]
                        model: choices
                        // indexOfValue() gives -1 before the model loads, so the index is found by hand.
                        currentIndex: Math.max(0, choices.findIndex(c => c.days === win.prefs.history.days))
                        onActivated: win.prefs.history.days = currentValue
                    }
                    // Switching a kind or an app off only stops new ones; what is saved stays.
                    Repeater {
                        model: [
                            { key: "system", label: "System" },
                            { key: "apps", label: "Apps" },
                            { key: "others", label: "Others" }
                        ]
                        delegate: ColumnLayout {
                            id: kind
                            required property var modelData
                            required property int index
                            Kirigami.FormData.label: index === 0 ? "Save from:" : ""
                            spacing: 0
                            QQC.CheckBox {
                                objectName: "historyKind-" + kind.modelData.key
                                text: kind.modelData.label
                                enabled: win.prefs.history.save
                                checked: win.prefs.history[kind.modelData.key]
                                onToggled: win.prefs.history[kind.modelData.key] = checked
                            }
                            Repeater {
                                model: win.knownApps.filter(a => a.kind === kind.modelData.key)
                                delegate: RowLayout {
                                    id: app
                                    required property var modelData
                                    Layout.leftMargin: Kirigami.Units.gridUnit * 1.5
                                    QQC.CheckBox {
                                        id: appBox
                                        objectName: "historyApp-" + app.modelData.key
                                        enabled: win.prefs.history.save && win.prefs.history[kind.modelData.key]
                                        checked: !win.offApps.includes(app.modelData.key)
                                        onToggled: win.prefs.history.off = win.toggled(win.offApps, app.modelData.key, !checked)
                                    }
                                    Kirigami.Icon {
                                        enabled: appBox.enabled
                                        implicitWidth: Kirigami.Units.iconSizes.small
                                        implicitHeight: Kirigami.Units.iconSizes.small
                                        source: app.modelData.icon || "preferences-desktop-notification"
                                        fallback: "preferences-desktop-notification"
                                    }
                                    QQC.Label {
                                        enabled: appBox.enabled
                                        text: app.modelData.name
                                    }
                                }
                            }
                        }
                    }
                }
            }
            Page {
                title: "When idle"
                Kirigami.FormLayout {
                    Layout.fillWidth: true
                    QQC.ButtonGroup { id: idleGroup }
                    Repeater {
                        model: [
                            { key: "glances", label: "Glances" },
                            { key: "animation", label: "My animation" },
                            { key: "nothing", label: "Nothing" }
                        ]
                        delegate: QQC.RadioButton {
                            required property var modelData
                            required property int index
                            Kirigami.FormData.label: index === 0 ? "Show:" : ""
                            text: modelData.label
                            QQC.ButtonGroup.group: idleGroup
                            checked: win.prefs.idle.mode === modelData.key
                            onToggled: win.prefs.idle.mode = modelData.key
                        }
                    }
                    QQC.CheckBox {
                        visible: win.prefs.idle.mode === "glances"
                        Kirigami.FormData.label: "Glances:"
                        text: "Events starting in 30 minutes or less"
                        checked: win.prefs.idle.events
                        onToggled: win.prefs.idle.events = checked
                    }
                    QQC.CheckBox {
                        visible: win.prefs.idle.mode === "glances"
                        text: "Battery (warns at 15% or less)"
                        checked: win.prefs.idle.battery
                        onToggled: win.prefs.idle.battery = checked
                    }
                    QQC.CheckBox {
                        visible: win.prefs.idle.mode === "glances"
                        text: "Time"
                        checked: win.prefs.idle.time
                        onToggled: win.prefs.idle.time = checked
                    }
                    QQC.CheckBox {
                        visible: win.prefs.idle.mode === "glances"
                        text: "Date"
                        checked: win.prefs.idle.date
                        onToggled: win.prefs.idle.date = checked
                    }
                    ColumnLayout {
                        id: dateFormatBox
                        visible: win.prefs.idle.mode === "glances" && win.prefs.idle.date
                        Kirigami.FormData.label: "Date format:"
                        spacing: Kirigami.Units.smallSpacing

                        readonly property var presets: ["ddd d MMM", "d MMM", "ddd d", "dd/MM", "MM/dd", "yyyy-MM-dd"]
                        property bool customOpen: presets.indexOf(win.prefs.idle.dateFormat) < 0
                        readonly property date sampleDate: new Date()

                        QQC.ComboBox {
                            objectName: "dateFormatCombo"
                            Layout.preferredWidth: 240
                            model: dateFormatBox.presets.map(p => ({
                                key: p,
                                label: Qt.formatDate(dateFormatBox.sampleDate, p) + " (" + p + ")"
                            })).concat([{ key: "__custom__", label: "Custom…" }])
                            textRole: "label"
                            valueRole: "key"
                            currentIndex: dateFormatBox.customOpen
                                ? model.length - 1
                                : Math.max(0, dateFormatBox.presets.indexOf(win.prefs.idle.dateFormat))
                            onActivated: {
                                if (currentValue === "__custom__") {
                                    customFormat.text = win.prefs.idle.dateFormat
                                    dateFormatBox.customOpen = true
                                    customFormat.forceActiveFocus()
                                } else {
                                    dateFormatBox.customOpen = false
                                    win.prefs.idle.dateFormat = currentValue
                                }
                            }
                        }

                        QQC.TextField {
                            id: customFormat
                            objectName: "dateFormatCustom"
                            visible: dateFormatBox.customOpen
                            Layout.preferredWidth: 240
                            placeholderText: "ddd d MMM"
                            text: win.prefs.idle.dateFormat
                            onTextEdited: win.prefs.idle.dateFormat = text
                        }

                        ColumnLayout {
                            visible: dateFormatBox.customOpen
                            spacing: 2

                            QQC.Label {
                                Layout.preferredWidth: 240
                                wrapMode: Text.WordWrap
                                opacity: 0.7
                                font: Kirigami.Theme.smallFont
                                text: "Preview: " + Qt.formatDate(dateFormatBox.sampleDate, win.prefs.idle.dateFormat.trim() || "ddd d MMM")
                            }

                            Kirigami.UrlButton {
                                font: Kirigami.Theme.smallFont
                                text: "Format reference"
                                url: "https://doc.qt.io/qt-6/qml-qtqml-qt.html#formatDateTime-method"
                            }
                        }

                    }
                    QQC.CheckBox {
                        visible: win.prefs.idle.mode === "glances"
                        text: "Weather"
                        checked: win.prefs.idle.weather
                        onToggled: win.prefs.idle.weather = checked
                    }
                    QQC.CheckBox {
                        visible: win.prefs.idle.mode === "glances"
                        text: "Pending system updates"
                        checked: win.prefs.idle.updates
                        onToggled: win.prefs.idle.updates = checked
                    }
                    QQC.CheckBox {
                        visible: win.prefs.idle.mode === "glances"
                        text: "Next task from the To-Do list"
                        checked: win.prefs.idle.todo
                        onToggled: win.prefs.idle.todo = checked
                    }
                    QQC.ComboBox {
                        id: artPicker
                        visible: win.prefs.idle.mode === "animation"
                        Kirigami.FormData.label: "Animation:"
                        readonly property string current: win.prefs.idle.animation || "builtin:aurora"
                        textRole: "label"
                        valueRole: "key"
                        model: [
                            { key: "builtin:aurora", label: "Aurora" },
                            { key: "builtin:wave", label: "Wave" },
                            { key: "builtin:fireflies", label: "Fireflies" },
                            { key: "builtin:cat", label: "Cat" },
                            { key: "file", label: "My own GIF or WebP…" }
                        ]
                        currentIndex: current.startsWith("builtin:") ? Math.max(0, indexOfValue(current)) : 4
                        onActivated: {
                            if (currentValue === "file")
                                animationDialog.open()
                            else
                                win.prefs.idle.animation = currentValue
                        }
                    }
                    RowLayout {
                        visible: win.prefs.idle.mode === "animation" && !artPicker.current.startsWith("builtin:")
                        Kirigami.FormData.label: "File:"
                        QQC.Label {
                            Layout.maximumWidth: 200
                            elide: Text.ElideMiddle
                            text: decodeURIComponent(artPicker.current.split("/").pop())
                        }
                        QQC.Button {
                            text: "Change…"
                            icon.name: "document-open"
                            onClicked: animationDialog.open()
                        }
                    }
                    QQC.Label {
                        visible: win.prefs.idle.mode === "animation"
                        text: "Point at the island to see it play."
                        opacity: 0.7
                        font: Kirigami.Theme.smallFont
                    }
                    QQC.CheckBox {
                        visible: win.prefs.idle.mode === "animation"
                        text: "Only play when the pointer is on the island"
                        checked: win.prefs.idle.animateOnHoverOnly
                        onToggled: win.prefs.idle.animateOnHoverOnly = checked
                    }
                    FileDialog {
                        id: animationDialog
                        title: "Choose an animation"
                        nameFilters: ["Animations (*.gif *.webp)"]
                        onAccepted: win.prefs.idle.animation = selectedFile.toString()
                        onRejected: artPicker.currentIndex = artPicker.current.startsWith("builtin:") ? artPicker.indexOfValue(artPicker.current) : 4
                    }
                }
            }
            Page {
                title: "Calendar"
                Kirigami.FormLayout {
                    Layout.fillWidth: true
                    QQC.ComboBox {
                        objectName: "holidayCountry"
                        Kirigami.FormData.label: "Holidays and festivals:"
                        textRole: "label"
                        valueRole: "key"
                        readonly property string autoKey: L.holidayCountry("auto", Qt.locale().name, win.prayerPlace ? win.prayerPlace.country : "")
                        model: [{ key: "auto", label: "Automatic" + (autoKey ? " (" + L.holidayLabel(autoKey) + ")" : "") }, { key: "", label: "None" }]
                               .concat(L.HOLIDAY_COUNTRIES.map(c => ({ key: c.key, label: c.label })))
                        currentIndex: Math.max(0, model.findIndex(m => m.key === win.prefs.calendar.holidays))
                        onActivated: win.prefs.calendar.holidays = currentValue
                    }
                    QQC.CheckBox {
                        objectName: "observances"
                        text: "Include festivals and religious days, not only public holidays"
                        enabled: L.holidayCountry(win.prefs.calendar.holidays, Qt.locale().name, win.prayerPlace ? win.prayerPlace.country : "") !== ""
                        checked: win.prefs.calendar.observances
                        onToggled: win.prefs.calendar.observances = checked
                    }
                    QQC.ComboBox {
                        objectName: "weekStart"
                        Kirigami.FormData.label: "Week starts on:"
                        textRole: "label"
                        valueRole: "key"
                        readonly property int autoDay: L.weekStartDay("auto", Qt.locale().firstDayOfWeek)
                        model: [{ key: "auto", label: "Automatic (" + L.weekStartLabel(autoDay) + ")" }]
                               .concat(L.WEEK_STARTS.map(w => ({ key: w.key, label: w.label })))
                        currentIndex: Math.max(0, model.findIndex(m => m.key === win.prefs.calendar.weekStart))
                        onActivated: win.prefs.calendar.weekStart = currentValue
                    }
                    SliderRow {
                        Kirigami.FormData.label: "Check for changes every:"
                        from: 5; to: 120; suffix: " min"
                        value: win.prefs.calendar.refreshMinutes
                        onMoved: v => win.prefs.calendar.refreshMinutes = v
                    }
                    // One child for the whole list: rows added later would otherwise land at the end of the form.
                    ColumnLayout {
                        Kirigami.FormData.label: "Calendars:"
                        Kirigami.FormData.labelAlignment: Qt.AlignTop
                        QQC.Label {
                            visible: win.calendarUrls.length === 0
                            text: "None yet"
                            opacity: 0.7
                        }
                        Repeater {
                            model: win.calendarUrls
                            delegate: RowLayout {
                                required property string modelData
                                QQC.Switch {
                                    text: L.calendarLabel(modelData)
                                    checked: !win.disabledUrls.includes(modelData)
                                    onToggled: win.prefs.calendar.disabled = win.toggled(win.disabledUrls, modelData, !checked)
                                }
                                QQC.ToolButton {
                                    icon.name: "edit-delete-remove"
                                    text: "Remove"
                                    display: QQC.AbstractButton.IconOnly
                                    QQC.ToolTip.text: text
                                    QQC.ToolTip.visible: hovered
                                    onClicked: {
                                        win.prefs.calendar.icsUrls = win.calendarUrls.filter(u => u !== modelData)
                                        win.prefs.calendar.disabled = win.disabledUrls.filter(u => u !== modelData)
                                    }
                                }
                            }
                        }
                    }
                    RowLayout {
                        Kirigami.FormData.label: "Add a calendar:"
                        QQC.TextField {
                            id: newUrl
                            Layout.preferredWidth: 240
                            // It's a secret link, so keep it off the screen.
                            echoMode: TextInput.Password
                            placeholderText: "Secret address in iCal format"
                            onAccepted: addButton.clicked()
                        }
                        QQC.Button {
                            id: addButton
                            text: "Add"
                            enabled: /^https?:\/\//.test(newUrl.text.trim()) && !win.calendarUrls.includes(newUrl.text.trim())
                            onClicked: {
                                win.prefs.calendar.icsUrls = win.calendarUrls.concat([newUrl.text.trim()])
                                newUrl.clear()
                            }
                        }
                    }
                    QQC.Label {
                        text: "Google Calendar → Settings → your calendar → Integrate calendar → Secret address in iCal format."
                        wrapMode: Text.Wrap
                        Layout.maximumWidth: 300
                        opacity: 0.7
                        font: Kirigami.Theme.smallFont
                    }
                    RowLayout {
                        visible: win.calendar !== null && win.calendarUrls.length > 0
                        QQC.Button {
                            text: "Refresh now"
                            icon.name: "view-refresh"
                            onClicked: win.calendar.refresh()
                        }
                        QQC.Label {
                            opacity: 0.7
                            text: !win.calendar || !win.calendar.loaded ? ""
                                : win.calendar.ok ? "Updated " + L.clockTime(win.calendar.lastSuccess, win.prefs.panel.hour12)
                                : "Couldn't reach the calendar"
                        }
                    }
                }
            }
            Page {
                title: "Weather"
                Kirigami.FormLayout {
                    Layout.fillWidth: true
                    QQC.ButtonGroup { id: placeGroup }
                    QQC.RadioButton {
                        id: autoPlace
                        Kirigami.FormData.label: "Location:"
                        text: "Find automatically"
                        QQC.ButtonGroup.group: placeGroup
                        checked: win.prefs.weather.city === ""
                        onToggled: win.prefs.weather.city = ""
                    }
                    QQC.RadioButton {
                        id: manualPlace
                        text: win.prefs.weather.city !== "" ? "Use " + win.prefs.weather.city : "Use a city I choose"
                        QQC.ButtonGroup.group: placeGroup
                        checked: win.prefs.weather.city !== ""
                    }
                    RowLayout {
                        visible: manualPlace.checked
                        QQC.TextField {
                            id: cityField
                            Layout.preferredWidth: 200
                            placeholderText: "City name"
                            onAccepted: findButton.clicked()
                        }
                        QQC.Button {
                            id: findButton
                            text: "Find"
                            enabled: cityField.text.trim() !== ""
                            onClicked: win.findCity(cityField.text.trim())
                        }
                    }
                    QQC.Label {
                        id: cityStatus
                        visible: manualPlace.checked && text !== ""
                        opacity: 0.7
                    }
                    QQC.ButtonGroup { id: unitGroup }
                    QQC.RadioButton {
                        Kirigami.FormData.label: "Temperature:"
                        text: "Celsius (°C)"
                        QQC.ButtonGroup.group: unitGroup
                        checked: !win.prefs.weather.fahrenheit
                        onToggled: win.prefs.weather.fahrenheit = false
                    }
                    QQC.RadioButton {
                        text: "Fahrenheit (°F)"
                        QQC.ButtonGroup.group: unitGroup
                        checked: win.prefs.weather.fahrenheit
                        onToggled: win.prefs.weather.fahrenheit = true
                    }
                }
            }
            Page {
                title: "Prayer times"
                Kirigami.FormLayout {
                    Layout.fillWidth: true
                    readonly property bool on: win.prefs.prayer.enabled
                    readonly property string autoMethod: L.prayerMethodFor(win.prayerPlace ? win.prayerPlace.country : "")
                    readonly property string method: win.prefs.prayer.method === "auto" ? autoMethod : win.prefs.prayer.method
                    QQC.CheckBox {
                        objectName: "prayerEnabled"
                        Kirigami.FormData.label: "Prayer times:"
                        text: "Show prayer times"
                        checked: win.prefs.prayer.enabled
                        onToggled: win.prefs.prayer.enabled = checked
                    }
                    QQC.Label {
                        text: "Worked out on this computer for the place in Weather. A short reminder every 5 minutes from half an hour before each prayer, and an alert at its time."
                        wrapMode: Text.Wrap
                        Layout.maximumWidth: 380
                        opacity: 0.7
                    }
                    QQC.ComboBox {
                        objectName: "prayerMethod"
                        Kirigami.FormData.label: "Method:"
                        enabled: parent.on
                        textRole: "label"
                        valueRole: "key"
                        readonly property var choices: [{ key: "auto", label: "Automatic (" + L.PRAYER_METHODS[parent.autoMethod].name + ")" }]
                            .concat(Object.keys(L.PRAYER_METHODS).map(k => ({ key: k, label: L.PRAYER_METHODS[k].name })))
                        model: choices
                        currentIndex: Math.max(0, choices.findIndex(c => c.key === win.prefs.prayer.method))
                        onActivated: win.prefs.prayer.method = currentValue
                    }
                    Repeater {
                        model: 5
                        delegate: QQC.SpinBox {
                            required property int index
                            readonly property var method: L.PRAYER_METHODS[parent.method]
                            objectName: "prayerAdjust-" + L.PRAYER_KEYS[index]
                            Kirigami.FormData.label: (index === 0 ? "Adjust (minutes): " : "") + (method.localNames ? L.PRAYER_LOCAL_NAMES : L.PRAYER_NAMES)[index]
                            enabled: parent.on
                            from: -30
                            to: 30
                            value: Number(L.toList(win.prefs.prayer.adjust)[index]) || 0
                            onValueChanged: if (value !== (Number(L.toList(win.prefs.prayer.adjust)[index]) || 0)) win.setPrayerAdjust(index, value)
                        }
                    }
                    QQC.CheckBox {
                        objectName: "prayerAdzan"
                        Kirigami.FormData.label: "Sound:"
                        text: "Play the call to prayer"
                        enabled: parent.on
                        checked: win.prefs.prayer.adzan
                        onToggled: win.prefs.prayer.adzan = checked
                    }
                    RowLayout {
                        Kirigami.FormData.label: "Recording:"
                        enabled: parent.on && win.prefs.prayer.adzan
                        QQC.Label {
                            objectName: "adzanFileName"
                            text: win.prefs.prayer.adzanFile ? L.lastSegment(win.prefs.prayer.adzanFile) : "Built-in recording"
                            elide: Text.ElideMiddle
                            Layout.maximumWidth: 220
                        }
                        QQC.Button {
                            text: "Use my own…"
                            onClicked: adzanDialog.openFor("adzanFile")
                        }
                        QQC.Button {
                            objectName: "adzanBuiltIn"
                            visible: win.prefs.prayer.adzanFile !== ""
                            text: "Use built-in"
                            onClicked: win.prefs.prayer.adzanFile = ""
                        }
                    }
                    RowLayout {
                        Kirigami.FormData.label: "Subuh:"
                        enabled: parent.on && win.prefs.prayer.adzan
                        QQC.Label {
                            objectName: "adzanSubuhFileName"
                            text: win.prefs.prayer.adzanSubuhFile ? L.lastSegment(win.prefs.prayer.adzanSubuhFile) : "Same as the others"
                            elide: Text.ElideMiddle
                            Layout.maximumWidth: 220
                        }
                        QQC.Button {
                            text: "Choose…"
                            onClicked: adzanDialog.openFor("adzanSubuhFile")
                        }
                        QQC.Button {
                            objectName: "adzanSubuhBuiltIn"
                            visible: win.prefs.prayer.adzanSubuhFile !== ""
                            text: "Use the same"
                            onClicked: win.prefs.prayer.adzanSubuhFile = ""
                        }
                    }
                    FileDialog {
                        id: adzanDialog
                        // The prefs.prayer key the chosen file goes to.
                        property string key: "adzanFile"
                        function openFor(k) {
                            key = k
                            open()
                        }
                        title: key === "adzanSubuhFile" ? "Choose the call to prayer for Subuh" : "Choose a call to prayer"
                        nameFilters: ["Audio (*.mp3 *.ogg *.oga *.opus *.flac *.wav)"]
                        onAccepted: win.prefs.prayer[key] = selectedFile.toString()
                    }
                }
            }
            Page {
                title: "Quick buttons"
                Kirigami.FormLayout {
                    Layout.fillWidth: true
                    Repeater {
                        model: L.QUICK_BUTTONS
                        delegate: QQC.CheckBox {
                            required property var modelData
                            required property int index
                            objectName: "qbSetting-" + modelData.key
                            Kirigami.FormData.label: index === 0 ? "Show:" : ""
                            text: modelData.label
                            checked: !!win.prefs.quickButtonStates[modelData.key]
                            enabled: !modelData.counts || checked || !win.quickLimitReached
                            onToggled: win.prefs.quickButtons[modelData.key] = checked
                        }
                    }
                    QQC.Label {
                        objectName: "quickLimitLabel"
                        Layout.fillWidth: true
                        wrapMode: Text.WordWrap
                        opacity: win.quickLimitReached ? 1.0 : 0.7
                        color: win.quickLimitReached ? Kirigami.Theme.neutralTextColor : Kirigami.Theme.textColor
                        font: Kirigami.Theme.smallFont
                        text: win.quickLimitReached
                            ? "Action buttons: " + win.activeQuickCount + "/" + L.QUICK_BUTTONS_MAX + " (limit reached). Uncheck one to show another."
                            : "Action buttons: " + win.activeQuickCount + "/" + L.QUICK_BUTTONS_MAX + " (Battery doesn't count toward the limit)."
                    }
                }
            }
            Page {
                title: "Quick links"
                Kirigami.FormLayout {
                    Layout.fillWidth: true
                    // One child for the whole list: rows added later would otherwise land at the end of the form.
                    ColumnLayout {
                        Kirigami.FormData.label: "Links:"
                        Kirigami.FormData.labelAlignment: Qt.AlignTop
                        QQC.Label {
                            visible: win.links.length === 0
                            text: "None yet"
                            opacity: 0.7
                        }
                        Repeater {
                            model: win.links
                            delegate: RowLayout {
                                required property var modelData
                                required property int index
                                QQC.Label {
                                    Layout.preferredWidth: 220
                                    elide: Text.ElideRight
                                    text: (modelData.name || L.linkName(modelData.url)) + "  ·  " + L.linkName(modelData.url)
                                }
                                QQC.ToolButton {
                                    icon.name: "go-up"
                                    text: "Move up"
                                    display: QQC.AbstractButton.IconOnly
                                    enabled: index > 0
                                    QQC.ToolTip.text: text
                                    QQC.ToolTip.visible: hovered
                                    onClicked: win.saveLinks(win.moved(win.links, index, index - 1))
                                }
                                QQC.ToolButton {
                                    icon.name: "edit-delete-remove"
                                    text: "Remove"
                                    display: QQC.AbstractButton.IconOnly
                                    QQC.ToolTip.text: text
                                    QQC.ToolTip.visible: hovered
                                    onClicked: win.saveLinks(win.links.filter((_, i) => i !== index))
                                }
                            }
                        }
                    }
                    QQC.TextField {
                        id: linkAddress
                        Kirigami.FormData.label: "Add a link:"
                        Layout.preferredWidth: 280
                        placeholderText: "Site or folder, e.g. ~/Documents"
                        onAccepted: addLink.clicked()
                    }
                    RowLayout {
                        QQC.TextField {
                            id: linkName
                            Layout.preferredWidth: 200
                            placeholderText: "Name (optional)"
                            onAccepted: addLink.clicked()
                        }
                        QQC.Button {
                            id: addLink
                            text: "Add"
                            icon.name: "list-add"
                            enabled: linkAddress.text.trim() !== ""
                            onClicked: {
                                const url = L.linkUrl(linkAddress.text, StandardPaths.writableLocation(StandardPaths.HomeLocation).toString())
                                win.saveLinks(win.links.concat([{ name: linkName.text.trim(), url: url }]))
                                linkAddress.clear()
                                linkName.clear()
                            }
                        }
                    }
                    QQC.Label {
                        text: "They open from the island: ⋯ → Quick links."
                        opacity: 0.7
                        font: Kirigami.Theme.smallFont
                    }
                }
            }
            Page {
                title: "General"
                Kirigami.FormLayout {
                    Layout.fillWidth: true
                    QQC.Switch {
                        Kirigami.FormData.label: "Start at login:"
                        enabled: win.appConfig !== null
                        checked: win.appConfig ? win.appConfig.autostart : false
                        onToggled: if (win.appConfig) win.appConfig.autostart = checked
                    }
                    QQC.Button {
                        objectName: "tourAgain"
                        Kirigami.FormData.label: "Getting started:"
                        text: "Show the tour again"
                        icon.name: "help-hint"
                        onClicked: win.tourRequested()
                    }
                    QQC.Button {
                        text: "Reset to defaults"
                        icon.name: "edit-reset"
                        onClicked: win.prefs.reset()
                    }
                    QQC.Label {
                        text: "Your calendars and animation file are kept."
                        opacity: 0.7
                        font: Kirigami.Theme.smallFont
                    }
                }
            }
        }
    }

    function setPrayerAdjust(index, value) {
        const list = L.toList(win.prefs.prayer.adjust).map(Number)
        while (list.length < 5)
            list.push(0)
        list[index] = value
        win.prefs.prayer.adjust = list
    }

    function findCity(name) {
        cityStatus.text = "Looking…"
        const xhr = new XMLHttpRequest()
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE)
                return
            let hit = null
            try {
                const results = JSON.parse(xhr.responseText).results
                hit = results && results.length ? results[0] : null
            } catch (e) {}
            if (xhr.status !== 200 || !hit) {
                cityStatus.text = xhr.status === 200 ? "No city found with that name" : "Couldn't search right now"
                return
            }
            win.prefs.weather.latitude = hit.latitude
            win.prefs.weather.longitude = hit.longitude
            win.prefs.weather.country = hit.country_code || ""
            win.prefs.weather.city = hit.name
            cityStatus.text = "Using " + hit.name + (hit.country ? ", " + hit.country : "")
            cityField.clear()
        }
        xhr.open("GET", "https://geocoding-api.open-meteo.com/v1/search?count=1&name=" + encodeURIComponent(name))
        xhr.send()
    }

    // The setting a search result led to, flashed for a moment.
    Rectangle {
        id: flash
        property var target: null
        parent: win.contentItem
        z: 100
        radius: 6
        color: "transparent"
        border.color: Kirigami.Theme.highlightColor
        border.width: 2
        opacity: 0
        SequentialAnimation {
            id: flashAnim
            NumberAnimation { target: flash; property: "opacity"; to: 1; duration: 120 }
            PauseAnimation { duration: 900 }
            NumberAnimation { target: flash; property: "opacity"; to: 0; duration: 400 }
        }
    }

    component Page: QQC.ScrollView {
        id: pageView
        property string title
        default property alias content: column.data
        contentWidth: availableWidth
        ColumnLayout {
            id: column
            width: pageView.availableWidth
            spacing: Kirigami.Units.largeSpacing
            Kirigami.Heading {
                Layout.topMargin: Kirigami.Units.largeSpacing * 2
                Layout.leftMargin: Kirigami.Units.largeSpacing * 3
                text: pageView.title
                level: 2
            }
        }
    }

    // One of the theme's own colours; "" follows the island's colour.
    component ColorRow: RowLayout {
        id: colorRow
        required property string key
        readonly property string value: win.prefs.style[key]
        signal picked(string c)
        onPicked: c => win.prefs.style[key] = c
        objectName: key
        spacing: 8
        Rectangle {
            visible: colorRow.value !== ""
            Layout.preferredWidth: 26
            Layout.preferredHeight: 26
            radius: 13
            color: colorRow.value || "transparent"
            border.width: 1
            border.color: Kirigami.Theme.disabledTextColor
        }
        QQC.Label {
            visible: colorRow.value === ""
            text: "Automatic"
        }
        QQC.Button {
            text: "Custom…"
            icon.name: "color-picker"
            onClicked: colorDialog.open()
        }
        QQC.Button {
            objectName: "automatic"
            visible: colorRow.value !== ""
            text: "Automatic"
            onClicked: colorRow.picked("")
        }
        ColorDialog {
            id: colorDialog
            title: "Choose a colour"
            selectedColor: colorRow.value || "#808080"
            onAccepted: colorRow.picked(selectedColor.toString().slice(0, 7))
        }
    }

    component SliderRow: RowLayout {
        id: row
        property int from
        property int to
        property int value
        property string suffix
        signal moved(int v)
        QQC.Slider {
            Layout.preferredWidth: 200
            from: row.from
            to: row.to
            stepSize: 1
            value: row.value
            onMoved: row.moved(Math.round(value))
        }
        QQC.Label {
            text: row.value + row.suffix
            Layout.minimumWidth: 60
        }
    }
}
