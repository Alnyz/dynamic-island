import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Shapes
import "logic.js" as L
import "weather.js" as W

Item {
    id: island

    property var player: null
    // The position to show, counted on between the player's own updates.
    readonly property real livePosition: clock.value
    readonly property LivePosition songClock: clock
    LivePosition { id: clock; player: island.player; active: island.mode === "peek" || island.mode === "open" || island.wantsLyrics }
    // Players to pick from in the Music tab (PlayerSource.choices), and the pick.
    property var playerChoices: []
    signal playerPicked(var p)
    // The player's cover as PlayerSource holds it; player.artUrl itself can blink out.
    property string artUrl: ""
    // The cover's colour (CoverColor), when there is one; music controls use musicTint.
    // Light or dark colours for everything inside, and a see-through fill KWin blurs behind.
    property bool lightTheme: false
    // A background colour of the user's own (transparent for the dark or light one), how opaque the island
    // is (0..1), and whether KWin blurs what shows through.
    property color customColor: "transparent"
    property real fillOpacity: 1
    property bool blurBehind: false
    // Glass: solid at the top and clear at the bottom, instead of one opacity all over.
    property bool glass: false
    property real glassTint: 50
    readonly property bool translucent: glass || fillOpacity < 0.999
    readonly property var solidTheme: L.themeColors(lightTheme, customColor.a > 0 ? customColor : "")
    // A theme's own colours ("" follows the island's colour) and picture.
    property var ownColors: ({ text: "", dim: "", card: "", button: "" })
    property url background: ""
    readonly property var theme: L.ownColors(glass ? L.glassColors(solidTheme) : solidTheme, ownColors, glass)
    // Dark text on a custom colour counts as the light look (it gets the faint edge too).
    readonly property bool lightLook: customColor.a > 0 ? theme.light === true : lightTheme
    palette.window: theme.window
    palette.windowText: theme.windowText
    palette.text: theme.text
    palette.placeholderText: theme.placeholderText
    palette.mid: theme.mid
    palette.base: theme.base
    palette.alternateBase: theme.alternateBase
    palette.button: theme.button
    palette.dark: theme.dark
    palette.brightText: theme.brightText
    // What the window's blur should cover: the island's shape while it's visible.
    readonly property real blurRadius: notch.r
    readonly property real blurTopRadius: notch.topR
    readonly property real blurEar: notch.ear
    // The speakers' level (0..1) for the bars, or -1; wantsLevel says when it's needed.
    property real audioLevel: -1
    readonly property bool wantsLevel: playing && mode === "compact" && activity === "music"
    // The current lyric line takes the title's place on the pill. wantsLyrics says when lyrics
    // are worth asking for; LyricsSource does the asking (and only then).
    property bool pillLyrics: true
    readonly property bool wantsLyrics: pillLyrics && playing && mode === "compact" && activity === "music"
    readonly property bool showsLyricLine: wantsLyrics && lyrics !== null && lyrics.state === "synced"
    readonly property string pillLyric: showsLyricLine ? L.lyricTextAt(lyrics.lines, clock.value / 1000) : ""
    // The line's own width, so the pill can grow to fit it rather than scroll it.
    TextMetrics {
        id: lyricMetrics
        font.pixelSize: 12
        font.weight: Font.DemiBold
        text: island.pillLyric
    }
    // The width the compact pill needs for the line, and the most it may take on the screen.
    // 8 + 18 for the cover, 8 either side of the words, 18 for the bars and 10 at the edge.
    readonly property int compactPillWidth: {
        if (!showsLyricLine)
            return compactWidth
        const room = Math.ceil(lyricMetrics.advanceWidth) + 8 + 18 + 8 + 8 + 18 + 10 + 4
        if (room <= compactWidth)
            return compactWidth
        // A line that needs a wider pill gets a little air on either side of it.
        const most = Math.max(compactWidth, (parent ? parent.width : 900) - 20 - indicatorWidth)
        return Math.min(room + 24, most)
    }
    property bool coverTinted: false
    property color coverTint: "transparent"
    readonly property color musicTint: coverTinted ? coverTint : palette.accent
    Behavior on coverTint { ColorAnimation { duration: 400 } }
    property var timer: null
    property var weather: null
    property var calendar: null
    property var sound: null
    property var clipboard: null
    property var notes: null
    property var todos: null
    property var lyrics: null
    // Holiday calendar (CalendarSource) for the panel's calendar and Up next.
    property var holidays: null
    property bool observances: true
    property int weekStart: 0
    // Ticks a task off from the idle pill.
    signal todoDone(string id)
    // NotificationHistory for the Notifications tab, and its new count for the tab's badge.
    property var history: null
    property int newNotifications: 0
    // The amber chip only joins the glances: an animation or an empty pill stays as it is.
    readonly property bool showHistoryChip: mode === "idle" && idleMode === "glances" && newNotifications > 0
    readonly property real historyChipWidth: showHistoryChip ? historyChip.width + 8 : 0
    signal notificationsLeft()
    property string extraTool: "clipboard"
    // The clipboard and notes tabs need typing; the rest of the time the island never takes the keyboard.
    readonly property bool wantsKeyboard: open && panelLoader.item !== null && (panelLoader.item.wantsKeyboard || openedByKeyboard)
    property bool systemControls: true
    property bool open: false
    readonly property bool hovered: hover.hovered
    // Not named `state`: Item already has a `state` property.
    readonly property bool timerActive: timer !== null && (timer.running || timer.paused)
    readonly property var activities: L.activities(island.playing, timerActive, jobs.count > 0)
    property int current: 0
    readonly property string activity: activities.length > 0 ? activities[current % activities.length] : ""
    property int cycleInterval: 6000
    property int swipeHold: 15000
    property int idleWidth: 180
    property int compactWidth: 260
    property int barHeight: 32
    property int cornerRadius: 12
    property int earSize: 8
    // Floating capsule instead of a notch joined to the top edge.
    property bool pill: false
    // Follows the notch/pill morph, so the gap from the screen edge opens with it.
    readonly property real pillAmount: notch.p
    property bool openOnHover: false
    property var quickButtons: ({})
    // Running jobs as JobsModel.summary gives them: { shown, count, percent }.
    property var jobs: ({ shown: [], count: 0, percent: 0 })
    // At most 4 rows when pointed at; past that, 3 rows and a "+N more" row.
    readonly property int jobRows: Math.min(jobs.count, 4)
    property bool panelTime: true
    property bool panelDate: true
    property bool hour12: false
    property string dateFormat: "ddd d MMM"
    property var now: () => new Date()
    property int battery: -1
    property bool charging: false
    // For the battery ring's tooltip.
    property string batteryState: ""
    property int batteryMinutes: -1
    // "glances", "animation" or "nothing".
    property string idleMode: "glances"
    property var glances: ({ events: true, battery: true, time: true, date: false, weather: true, updates: false, todo: true })
    // Repo packages waiting for an update; -1 while unknown. updatePackages lists them.
    property int updates: -1
    property var updatePackages: []
    // Connected Bluetooth devices (BluetoothWatcher.devices).
    property var btDevices: []
    signal upgradeRequested()
    // A file URL, or "builtin:<name>" for one of IdleArt's animations.
    property string idleAnimation: "builtin:aurora"
    property bool animateOnHoverOnly: true
    // Nobody is using the computer, so nobody is watching the animation.
    property bool userIdle: false
    // { day(offset), next(nowMs) } for the Home tab's prayer times, or null while they're off.
    property var prayers: null
    property int glanceTick: 0
    readonly property var glance: {
        // Read only so refreshGlance() re-evaluates this binding.
        glanceTick
        const next = calendar && calendar.upNext ? calendar.upNext(1) : []
        return L.idleGlance({
            now: now(), hour12: hour12, show: glances, event: next.length ? next[0] : null,
            battery: battery, charging: charging,
            temperature: weather ? weather.temperature : NaN, updates: updates, devices: btDevices,
            todo: todos && todos.nextOpen && todos.nextOpen.id ? todos.nextOpen : null
        })
    }
    readonly property int clockRowWidth: {
        const items = (glance.showTime ? 1 : 0) + (glance.showDate ? 1 : 0)
                    + (glance.showWeather ? 1 : 0) + (glance.updates > 0 ? 1 : 0)
        const seps = Math.max(0, items - 1) * 15 // spacing 7 + linea 1 + spacing 7
        return (glance.showTime ? Math.ceil(glanceTime.implicitWidth) : 0)
            + (glance.showDate ? Math.ceil(glanceDate.implicitWidth) : 0)
            + (glance.showWeather ? 21 + Math.ceil(glanceWeather.implicitWidth) : 0) // icona 14 + spacing 7
            + (glance.updates > 0 ? 21 + Math.ceil(updatesCount.implicitWidth) : 0)
            + seps
            + (glance.showBattery ? 24 : 0)
            + 32 // 16px di respiro per lato per non toccare gli angoli arrotondati
    }
    function refreshGlance() { glanceTick++ }
    signal settingsRequested()
    // Bring the app forward (its window showing the site, for a browser), starting it if it isn't open.
    signal notificationClicked(string desktopEntry, string origin)
    // First-run tour: a card per step of L.TOUR, until finished or skipped.
    property bool tourActive: false
    property int tourStep: 0
    signal tourFinished()
    function startTour() {
        open = false
        menuOpen = false
        tourStep = 0
        tourActive = true
    }
    function nextTourStep() {
        if (tourStep + 1 < L.TOUR.length) {
            tourStep++
        } else {
            tourActive = false
            tourFinished()
        }
    }
    function skipTour() {
        tourActive = false
        tourFinished()
    }

    // Right-click menu. Its timer rows start the timer here; the rest go out as menuAction(key).
    property bool menuOpen: false
    property bool dnd: false
    // Folded into a sliver at the top edge, like behind a full-screen app, until shown again.
    property bool hiddenByUser: false
    readonly property var menuRows: L.pillMenu({ dnd: dnd, hidden: hiddenByUser })
    signal menuAction(string key)
    // For `--trace`: a press on the pill, and the panel finished building.
    signal pressedForTrace()
    signal panelReady()
    function pickMenu(key, minutes) {
        menuOpen = false
        if (key === "timers") {
            if (timer)
                timer.start(minutes)
            return
        }
        menuAction(key)
    }
    // One of a notification's own actions: a button on its alert, or "default" for a click on it.
    signal notificationAction(int serverId, string key, string desktopEntry, string origin)
    // Scrolling up or down over the closed pill: steps of 5% speaker volume, positive is louder.
    signal volumeStep(int steps)
    signal linkRequested(string url)
    signal diskUsageRequested()

    // A short alert (volume, notification, device, charger, colour) that takes over the closed pill.
    property var alert: null
    function showAlert(a, ms) {
        sliverWidth = L.alertSize(a.kind, barHeight, cornerRadius, a).w * 0.4
        alert = a
        alertTimer.interval = ms
        alertTimer.restart()
    }
    // Opened with Meta+N: the pointer is usually elsewhere, so hover-out only closes it once
    // the pointer has been on the panel (touched).
    property bool openedByKeyboard: false
    property bool touched: false
    // Opens straight to a tab from a shortcut (clipboard history), or closes when it's showing.
    function openTabFromKeyboard(tab) {
        if (open && panelLoader.item && panelLoader.item.tab === tab) {
            open = false
            return
        }
        openedByKeyboard = true
        requestedTab = tab
        if (open && panelLoader.item)
            panelLoader.item.tab = tab
        open = true
        if (panelLoader.item)
            panelLoader.item.focusTab()
    }
    function toggleFromKeyboard() {
        if (open) {
            open = false
            return
        }
        openedByKeyboard = true
        open = true
    }
    onHoveredChanged: if (open && hovered) touched = true
    onOpenChanged: {
        if (!open) {
            openedByKeyboard = false
            touched = false
        }
        if (open) {
            alert = null
            menuOpen = false
        } else {
            requestedTab = ""
            if (flyer.visible)
                landCover()
        }
    }
    Timer {
        id: alertTimer
        // A notification stays while the pointer is on it.
        onTriggered: island.hovered && island.alert && island.alert.kind === "notification" ? restart() : island.alert = null
    }

    property var micApps: []
    property var cameraApps: []
    // File URLs dropped on the island, held until dragged out or removed.
    property var shelf: []
    property var links: []
    property var colors: []
    signal colorPickRequested()
    signal copyRequested(string text)
    property string requestedTab: ""
    function addToShelf(urls) {
        shelf = shelf.concat(urls.filter(u => !shelf.includes(u)))
        extraTool = "shelf"
        requestedTab = "shelf"
        open = true
        if (panelLoader.item)
            panelLoader.item.tab = "shelf"
    }
    // With the battery ring showing, the mic dot sits inside it instead of taking its own space.
    readonly property bool micInRing: micApps.length > 0 && batteryRing.visible
    readonly property bool showIndicators: (micApps.length > 0 && !micInRing) || cameraApps.length > 0 || shelf.length > 0
    readonly property real indicatorWidth: showIndicators ? indicators.implicitWidth + 10 : 0
    readonly property bool cyclePaused: swipePause.running
    property int wheelAccum: 0
    property bool swipeUsed: false
    readonly property string mode: dropping ? "drop" : L.islandState(activities.length > 0, hovered, open, alert !== null, menuOpen, tourActive)
    readonly property bool playing: player !== null && player.playbackStatus === L.Status.Playing

    // The music peek is taller when the song has a length, to fit its seek bar.
    readonly property bool peekHasBar: activity === "music" && player !== null && player.length > 0

    readonly property var sizes: ({
        idle: { w: (idleMode !== "glances" ? idleWidth
                    : glance.kind === "event" ? Math.max(idleWidth, glance.link ? 290 : 230)
                    : glance.kind === "todo" ? Math.max(idleWidth, 250)
                    : glance.kind === "deviceLow" ? Math.max(idleWidth, 230)
                    : glance.kind === "clock" && glance.showDate ? Math.max(idleWidth, clockRowWidth)
                    : glance.kind === "clock" && glance.showBattery && glance.showTime && glance.showWeather ? Math.max(idleWidth, 200) + (glance.updates > 0 ? 44 : 0)
                    : glance.kind === "clock" && glance.updates > 0 ? idleWidth + 44
                    : idleWidth) + indicatorWidth + historyChipWidth, h: barHeight, r: cornerRadius },
        compact: { w: compactPillWidth + indicatorWidth, h: barHeight, r: cornerRadius },
        // Music is wider for its previous / play-pause / next buttons.
        peek: activity === "jobs" ? { w: 360, h: 22 + jobRows * 42, r: 20 } : { w: activity === "music" ? 390 : 330, h: peekHasBar ? 78 : 60, r: peekHasBar ? 24 : 20 },
        // 14 + 18: panelLoader's top and bottom margins.
        tour: { w: 420, h: 116, r: 26 },
        menu: { w: 290, h: 16 + menuRows.length * 36, r: 22 },
        open: { w: 860, h: panelLoader.item && panelLoader.item.fitHeight > 0 ? panelLoader.item.fitHeight + 14 + 18 : 420, r: 30 }
    })
    // Behind a full-screen app the pill folds into a sliver at the top edge; an alert grows out of it.
    property bool coveredByFullScreen: false
    property real sliverWidth: 120
    readonly property bool tucked: (coveredByFullScreen || hiddenByUser) && (mode === "idle" || mode === "compact" || mode === "peek")
    // Hidden by its shortcut (gone), the island is drawn up into the top edge like a drop, and drops
    // back out when shown. "Hide for 1 hour" (hiddenByUser) instead leaves a sliver for alerts.
    // drop is 1 for the whole island and 0 once it's gone.
    property bool gone: false
    property real drop: 1
    // gone, once the shape it left from has been noted.
    property bool hiding: false
    // The panel, peek or alert it was hidden from; null to drop back into the closed pill.
    property var dropFrom: null
    // Off until Main has loaded, so an island hidden at login doesn't animate away.
    property bool dropAnimated: false
    // How long dropping back takes; drawing up takes three quarters of it.
    property int dropMs: 560
    // Opening the panel cuts the drop short, and it grows from where it was.
    readonly property bool dropping: !open && (hiding || drop < 1)
    // What it drops out of and back into: the closed pill, not hovered.
    readonly property string restMode: L.islandState(activities.length > 0, false, false, false, false, false)
    // The pill look rounds more than the notch; the drop has to land on the same corners.
    readonly property var restShape: ({ w: sizes[restMode].w, h: sizes[restMode].h,
                                        r: pill ? Math.max(sizes[restMode].r, barHeight / 2) : sizes[restMode].r })
    onGoneChanged: {
        // Turned round part way, it goes back along the shape it came from.
        if (drop === 1)
            dropFrom = { w: width, h: height, r: notch.r }
        else if (drop === 0)
            dropFrom = null
        hiding = gone
        dropAnim.stop()
        dropAnim.to = gone ? 0 : 1
        // Behind a full-screen app it is folded away already, so there is nothing to see.
        if (!dropAnimated || coveredByFullScreen) {
            drop = dropAnim.to
            return
        }
        dropAnim.duration = dropMs * (gone ? 0.75 : 1) * Math.abs(dropAnim.to - drop)
        dropAnim.start()
    }
    NumberAnimation { id: dropAnim; target: island; property: "drop" }
    readonly property var size: dropping ? L.dropShape(drop, dropFrom || restShape, barHeight)
                              : mode === "alert" ? L.alertSize(alert.kind, barHeight, cornerRadius, alert)
                              : tucked ? { w: sliverWidth, h: 0, r: 6 }
                              : sizes[mode]
    // In front of the full-screen app while it has something to show, until it has folded away.
    readonly property bool wantsFront: coveredByFullScreen && (open || alert !== null || height > 0.5)
    // Where the island sits in its parent; the window's input region must track position too, not just size.
    readonly property rect inputRect: Qt.rect(x, y, width, height)

    width: size.w
    height: size.h
    // Tucked behind a full-screen app the pill is a zero-height sliver; its contents mustn't spill out.
    clip: tucked || dropping

    // Folding away uses no spring, so it never dips below the top edge. A pill growing or
    // shrinking for a lyric line settles quietly instead.
    // A drop sets its own shape frame by frame.
    Behavior on width {
        enabled: !island.dropping
        NumberAnimation {
            duration: island.showsLyricLine ? 240 : (island.tucked ? 260 : 420)
            easing.type: island.showsLyricLine ? Easing.OutCubic : (island.tucked ? Easing.InCubic : Easing.OutBack)
            easing.overshoot: 1.2
        }
    }
    Behavior on height {
        enabled: !island.dropping
        NumberAnimation { duration: island.tucked ? 260 : 420; easing.type: island.tucked ? Easing.InCubic : Easing.OutBack; easing.overshoot: 1.2 }
    }

    // The position timer only runs while playing, so fetch once on open.
    onModeChanged: {
        if ((mode === "open" || mode === "peek") && player && player.updatePosition)
            player.updatePosition()
        // Whether the cover was on the pill just before the panel opened, for its flight in.
        if (mode !== "open" && mode !== "alert")
            musicWasShown = musicShown
    }

    function step(dir) {
        if (activities.length > 1)
            current = ((current + dir) % activities.length + activities.length) % activities.length
    }

    HoverHandler { id: hover }

    // Keeps the clock and "in N min" current; cheap enough not to align to the minute.
    Timer {
        interval: 15000
        repeat: true
        running: island.mode === "idle" && island.idleMode === "glances"
        onTriggered: island.refreshGlance()
    }
    Connections {
        target: island.calendar && island.calendar.changed ? island.calendar : null
        ignoreUnknownSignals: true
        function onChanged() { island.refreshGlance() }
    }

    Timer {
        interval: island.cycleInterval
        repeat: true
        running: island.activities.length > 1 && island.mode === "compact" && !island.cyclePaused
        onTriggered: island.step(1)
    }

    // A swipe holds the chosen activity on screen for a while before cycling resumes.
    Timer {
        id: swipePause
        interval: island.swipeHold
    }

    // A swipe ends once wheel events stop for a moment; until then it can step only once.
    Timer {
        id: swipeEnd
        interval: 250
        onTriggered: {
            island.swipeUsed = false
            island.wheelAccum = 0
        }
    }

    // Layer-shell surfaces get no clicks outside their input region, so the open
    // island closes when the pointer stays away for a moment instead.
    Timer {
        interval: 300
        running: island.openOnHover && island.hovered && !island.gone && !island.open && !island.menuOpen && island.mode !== "tour"
        onTriggered: island.open = true
    }

    // The menu closes once the pointer has left it for a moment.
    Timer {
        interval: 500
        running: island.menuOpen && !island.hovered
        onTriggered: island.menuOpen = false
    }

    Timer {
        id: closeTimer
        interval: 600
        // Stays open while typing a note or a search, even with the pointer elsewhere.
        running: island.open && !island.hovered && !(panelLoader.item && panelLoader.item.typing)
                 && (!island.openedByKeyboard || island.touched)
        onTriggered: island.open = false
    }

    Timer {
        interval: 1000
        repeat: true
        // The music peek has a seek bar too.
        running: (island.mode === "open" || island.musicShown && island.mode === "peek") && island.playing
        onTriggered: island.player.updatePosition()
    }

    // One line of light inside the glass's edge: a thin ring, open at the top, that fades in downwards.
    component GlassEdge: ShapePath {
        id: edge
        property real inset: 0
        property real thickness: 1
        property real light: 0
        readonly property real inner: inset + thickness
        readonly property real outerR: Math.max(0.1, notch.r - inset)
        readonly property real innerR: Math.max(0.1, notch.r - inner)
        strokeWidth: -1
        fillColor: "transparent"
        fillGradient: island.glass ? shine : null
        readonly property LinearGradient shine: LinearGradient {
            x1: 0; y1: edge.startY; x2: 0; y2: island.height * 0.7
            GradientStop { position: 0; color: "#00ffffff" }
            GradientStop { position: 1; color: Qt.rgba(1, 1, 1, edge.light * (1 - notch.glassEnd)) }
        }
        startX: island.width - inset; startY: Math.min(island.height - notch.r, Math.max(notch.corner, island.height * 0.14))
        PathLine { x: island.width - edge.inset; y: island.height - notch.r }
        PathArc { x: island.width - notch.r; y: island.height - edge.inset; radiusX: edge.outerR; radiusY: edge.outerR }
        PathLine { x: notch.r; y: island.height - edge.inset }
        PathArc { x: edge.inset; y: island.height - notch.r; radiusX: edge.outerR; radiusY: edge.outerR }
        PathLine { x: edge.inset; y: edge.startY }
        PathLine { x: edge.inner; y: edge.startY }
        PathLine { x: edge.inner; y: island.height - notch.r }
        PathArc { x: notch.r; y: island.height - edge.inner; radiusX: edge.innerR; radiusY: edge.innerR; direction: PathArc.Counterclockwise }
        PathLine { x: island.width - notch.r; y: island.height - edge.inner }
        PathArc { x: island.width - edge.inner; y: island.height - notch.r; radiusX: edge.innerR; radiusY: edge.innerR; direction: PathArc.Counterclockwise }
        PathLine { x: island.width - edge.inner; y: edge.startY }
    }

    // A theme's picture over the island's colour, as wide as the shape with its curves. Never shown
    // itself: the shape below is filled with it.
    Loader {
        id: picture
        active: island.background.toString() !== ""
        readonly property Item fill: item && item.ready ? item : null
        sourceComponent: ShaderEffect {
            readonly property bool ready: image.status === Image.Ready
            readonly property real topAlpha: island.glass ? 1 : island.fillOpacity
            readonly property real endAlpha: island.glass ? notch.glassEnd : island.fillOpacity
            readonly property Item source: Item {
                parent: picture
                width: island.width + 2 * notch.ear
                height: island.height
                visible: false
                layer.enabled: true
                Rectangle { anchors.fill: parent; color: island.palette.window }
                Image {
                    id: image
                    anchors.fill: parent
                    source: island.background
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    // An updated theme keeps its file name.
                    cache: false
                }
            }
            width: source.width
            height: source.height
            visible: false
            layer.enabled: true
            fragmentShader: "qrc:/shaders/picture.frag.qsb"
        }
    }

    // Notch: flush with the screen top, with small curves into the panel. Pill: four rounded corners.
    // Switching shrinks the curves away first, then rounds the top corners.
    Shape {
        id: notch
        objectName: "islandShape"
        // 0 is notch, 1 is pill.
        property real p: island.pill ? 1 : 0
        Behavior on p { NumberAnimation { duration: 450; easing.type: Easing.InOutCubic } }
        property real notchR: island.size.r
        property real pillR: island.dropping ? island.size.r
                             : Math.min(island.size.h / 2, Math.max(island.size.r, island.barHeight / 2))
        Behavior on notchR { enabled: !island.dropping; NumberAnimation { duration: 350 } }
        Behavior on pillR { enabled: !island.dropping; NumberAnimation { duration: 350 } }
        readonly property real r: notchR + (pillR - notchR) * p
        // The curves shrink along with a low drop, or they would reach below it.
        readonly property real earScale: island.dropping ? Math.min(1, island.height / island.barHeight) : 1
        readonly property real ear: island.earSize * Math.max(0, 1 - 2 * p) * earScale
        readonly property real topR: r * Math.max(0, 2 * p - 1)
        // Only one of the two is ever non-zero, so one arc serves both.
        readonly property real corner: ear + topR
        readonly property int turn: topR > 0 ? PathArc.Clockwise : PathArc.Counterclockwise
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        readonly property real glassEnd: L.glassAlpha(island.glassTint, island.height)
        function glassAt(a) { return Qt.rgba(island.palette.window.r, island.palette.window.g, island.palette.window.b, a) }
        LinearGradient {
            id: glassFill
            objectName: "glassFill"
            x1: 0; y1: 0; x2: 0; y2: island.height
            GradientStop { position: 0; color: notch.glassAt(1) }
            GradientStop { position: 0.14; color: notch.glassAt(1) }
            GradientStop { position: 0.7; color: notch.glassAt(notch.glassEnd) }
            GradientStop { position: 1; color: notch.glassAt(notch.glassEnd) }
        }

        ShapePath {
            objectName: "islandFill"
            fillColor: Qt.rgba(island.palette.window.r, island.palette.window.g, island.palette.window.b, island.fillOpacity)
            fillGradient: island.glass && !picture.fill ? glassFill : null
            fillItem: picture.fill
            fillTransform: PlanarTransform.fromTranslate(-notch.ear, 0)
            // A thin edge in the cover's colour while the music turn shows; a faint one on a light island.
            readonly property bool tintEdge: island.coverTinted && island.musicShown
            strokeWidth: tintEdge || island.lightLook ? 1 : -1
            strokeColor: tintEdge ? Qt.rgba(island.coverTint.r, island.coverTint.g, island.coverTint.b, 0.55) : Qt.rgba(0, 0, 0, 0.14)
            startX: notch.topR - notch.ear; startY: 0
            PathLine { x: island.width + notch.ear - notch.topR; y: 0 }
            PathArc { x: island.width; y: notch.corner; radiusX: notch.corner; radiusY: notch.corner; direction: notch.turn }
            PathLine { x: island.width; y: island.height - notch.r }
            PathArc { x: island.width - notch.r; y: island.height; radiusX: notch.r; radiusY: notch.r }
            PathLine { x: notch.r; y: island.height }
            PathArc { x: 0; y: island.height - notch.r; radiusX: notch.r; radiusY: notch.r }
            PathLine { x: 0; y: notch.corner }
            PathArc { x: notch.topR - notch.ear; y: 0; radiusX: notch.corner; radiusY: notch.corner; direction: notch.turn }
        }
        // Light catching the edge of the glass, down the sides and along the bottom: a bright line,
        // then a glow that dies away inwards.
        GlassEdge { objectName: "glassRim"; light: 0.5 }
        GlassEdge { inset: 1; thickness: 2; light: 0.16 }
        GlassEdge { inset: 3; thickness: 2; light: 0.08 }
        GlassEdge { inset: 5; thickness: 2; light: 0.035 }
    }

    readonly property bool musicShown: activity === "music" && player !== null && (mode === "compact" || mode === "peek")
    property real verticalAccum: 0
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        onPressed: island.pressedForTrace()
        onClicked: mouse => {
            // On its way up it takes no more clicks, or the panel would open and then vanish.
            if (island.mode === "tour" || island.gone)
                return
            if (mouse.button === Qt.RightButton) {
                if (!island.open) {
                    island.menuOpen = !island.menuOpen
                }
                return
            }
            if (island.mode === "menu") {
                island.menuOpen = false
                return
            }
            if (mouse.button === Qt.MiddleButton) {
                if (island.player && !island.open)
                    island.player.PlayPause()
                return
            }
            if (island.mode === "alert" && island.alert.kind === "notification") {
                // The app's own default action opens the right chat or page; otherwise just the app.
                if (island.alert.hasDefault && island.alert.serverId > 0)
                    island.notificationAction(island.alert.serverId, "default", island.alert.desktopEntry || "", island.alert.origin || "")
                else
                    island.notificationClicked(island.alert.desktopEntry || "", island.alert.origin || "")
                island.alert = null
                return
            }
            if (island.mode === "alert" && island.alert.kind === "prayer") {
                island.alert = null
                return
            }
            if (island.mode === "alert" && (island.alert.kind === "event" || island.alert.kind === "quake") && island.alert.link) {
                island.linkRequested(island.alert.link)
                island.alert = null
                return
            }
            if (island.mode === "alert" && island.alert.kind === "disk") {
                island.diskUsageRequested()
                island.alert = null
                return
            }
            if (island.mode === "alert" && island.alert.kind === "job") {
                if (island.alert.ok && island.alert.folder)
                    island.linkRequested(island.alert.folder)
                island.alert = null
                return
            }
            island.open = true
        }
        onWheel: wheel => {
            if (island.open) {
                wheel.accepted = false
                return
            }
            // Up and down: volume, or minutes on the timer's turn. Sideways: switch turns.
            if (Math.abs(wheel.angleDelta.y) > Math.abs(wheel.angleDelta.x)) {
                const v = L.wheelSteps(island.verticalAccum, L.scrollAmount(wheel.angleDelta.y, wheel.inverted))
                island.verticalAccum = v.accum
                if (v.steps === 0)
                    return
                if (island.activity === "timer" && island.timerActive && (island.mode === "compact" || island.mode === "peek")) {
                    const t = island.timer
                    const add = L.timerStepMinutes(t.paused ? t.pausedRemainingMs : t.remainingMs, v.steps)
                    if (add !== 0)
                        t.addMinutes(add)
                } else {
                    island.volumeStep(v.steps)
                }
                return
            }
            swipeEnd.restart()
            if (island.swipeUsed)
                return
            const r = L.wheelSteps(island.wheelAccum, -wheel.angleDelta.x)
            island.wheelAccum = r.accum
            if (r.steps !== 0) {
                island.swipeUsed = true
                island.step(r.steps > 0 ? 1 : -1)
                swipePause.restart()
            }
        }
    }

    Slide {
        shown: island.mode === "idle" && island.idleMode !== "nothing"

        Row {
            objectName: "glanceRow"
            visible: island.idleMode === "glances" && island.glance.kind !== "none"
            anchors.centerIn: parent
            anchors.horizontalCenterOffset: -(island.indicatorWidth + island.historyChipWidth) / 2 - (batteryRing.visible ? 10 : 0)
            spacing: 7
            readonly property string kind: island.glance.kind
            readonly property color tint: kind === "event" ? palette.accent : kind === "batteryLow" || kind === "deviceLow" ? "#ff6b6b" : palette.windowText

            // The next task: tick the circle to mark it done.
            Rectangle {
                objectName: "glanceTodoCheck"
                visible: parent.kind === "todo"
                anchors.verticalCenter: parent.verticalCenter
                width: 14
                height: 14
                radius: 7
                color: todoCheckArea.containsMouse ? palette.accent : "transparent"
                border.color: palette.accent
                border.width: 1.5
                Text {
                    anchors.centerIn: parent
                    visible: todoCheckArea.containsMouse
                    text: "✓"
                    color: "#ffffff"
                    font.pixelSize: 9
                }
                MouseArea {
                    id: todoCheckArea
                    anchors.fill: parent
                    anchors.margins: -6
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: island.todoDone(island.glance.id)
                }
            }
            GlyphIcon {
                visible: parent.kind !== "clock" && parent.kind !== "todo"
                anchors.verticalCenter: parent.verticalCenter
                width: 14
                height: 14
                name: parent.kind === "event" ? "view-calendar"
                      : parent.kind === "deviceLow" ? island.glance.icon
                      : "battery-010"
                color: parent.tint
            }
            Text {
                objectName: "glanceTitle"
                visible: parent.kind !== "clock"
                width: Math.min(implicitWidth, island.width - 110 - island.historyChipWidth)
                anchors.verticalCenter: parent.verticalCenter
                text: island.glance.title || ""
                color: parent.kind === "batteryLow" || parent.kind === "deviceLow" ? "#ff8a8a" : palette.windowText
                font.pixelSize: 12
                font.weight: Font.DemiBold
                font.features: { "tnum": 1 }
                elide: Text.ElideRight
            }
            Text {
                objectName: "glanceDetail"
                visible: parent.kind !== "clock"
                anchors.verticalCenter: parent.verticalCenter
                text: island.glance.detail || ""
                color: palette.placeholderText
                font.pixelSize: 12
            }

            Rectangle {
                objectName: "glanceJoin"
                visible: parent.kind === "event" && !!island.glance.link && island.glances.meetings !== false
                anchors.verticalCenter: parent.verticalCenter
                width: joinText.implicitWidth + 20
                height: 20
                radius: 10
                color: joinArea.containsMouse ? Qt.lighter(palette.accent, 1.15) : palette.accent
                Text {
                    id: joinText
                    anchors.centerIn: parent
                    text: "Join"
                    color: "#ffffff"
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                }
                MouseArea {
                    id: joinArea
                    anchors.fill: parent
                    anchors.margins: -4
                    hoverEnabled: true
                    onClicked: island.linkRequested(island.glance.link)
                }
            }

            Text {
                id: glanceTime
                objectName: "glanceTime"
                visible: parent.kind === "clock" && island.glance.showTime
                anchors.verticalCenter: parent.verticalCenter
                text: island.glance.time || ""
                color: palette.windowText
                font.pixelSize: 12
                font.weight: Font.DemiBold
                font.features: { "tnum": 1 }
            }
            Rectangle {
                visible: parent.kind === "clock" && island.glance.showTime && island.glance.showDate
                anchors.verticalCenter: parent.verticalCenter
                width: 1
                height: 12
                color: palette.dark
            }
            Text {
                id: glanceDate
                objectName: "glanceDate"
                visible: parent.kind === "clock" && island.glance.showDate
                anchors.verticalCenter: parent.verticalCenter
                text: island.glance.showDate && island.glance.date ? Qt.formatDate(island.glance.date, island.dateFormat.trim() || "ddd d MMM") : ""
                color: palette.windowText
                font.pixelSize: 12
                font.weight: Font.DemiBold
                font.features: { "tnum": 1 }
            }
            Rectangle {
                visible: parent.kind === "clock" && island.glance.showWeather && (island.glance.showTime || island.glance.showDate)
                anchors.verticalCenter: parent.verticalCenter
                width: 1
                height: 12
                color: palette.dark
            }
            GlyphIcon {
                visible: parent.kind === "clock" && island.glance.showWeather
                anchors.verticalCenter: parent.verticalCenter
                width: 14
                height: 14
                name: W.describe(island.weather ? island.weather.code : -1).icon
                color: palette.windowText
            }
            Text {
                id: glanceWeather
                objectName: "glanceWeather"
                visible: parent.kind === "clock" && island.glance.showWeather
                anchors.verticalCenter: parent.verticalCenter
                text: island.weather ? island.weather.temperature + "°" : ""
                color: palette.windowText
                font.pixelSize: 12
                font.weight: Font.DemiBold
                font.features: { "tnum": 1 }
            }
            Rectangle {
                visible: parent.kind === "clock" && island.glance.updates > 0 && (island.glance.showTime || island.glance.showWeather)
                anchors.verticalCenter: parent.verticalCenter
                width: 1
                height: 12
                color: palette.dark
            }
            GlyphIcon {
                visible: parent.kind === "clock" && island.glance.updates > 0
                anchors.verticalCenter: parent.verticalCenter
                width: 14
                height: 14
                name: "update-none"
                fallback: "view-refresh"
                color: palette.windowText
            }
            Item {
                visible: parent.kind === "clock" && island.glance.updates > 0
                anchors.verticalCenter: parent.verticalCenter
                width: updatesCount.implicitWidth
                height: updatesCount.implicitHeight
                Text {
                    id: updatesCount
                    objectName: "glanceUpdates"
                    text: island.glance.updates || ""
                    color: palette.windowText
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                    font.features: { "tnum": 1 }
                }
                // Opens the list of updates; covers the icon before the count too.
                MouseArea {
                    objectName: "glanceUpdatesArea"
                    anchors.fill: parent
                    anchors.margins: -8
                    anchors.leftMargin: -26
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        island.requestedTab = "updates"
                        island.open = true
                    }
                }
            }
        }

        // Battery level as a ring at the right end; green while plugged in.
        Shape {
            id: batteryRing
            objectName: "batteryRing"
            visible: island.idleMode === "glances" && island.glance.kind === "clock" && !!island.glance.showBattery
            anchors.verticalCenter: parent.verticalCenter
            anchors.right: parent.right
            anchors.rightMargin: 12 + island.indicatorWidth
            width: 14
            height: 14
            preferredRendererType: Shape.CurveRenderer
            readonly property string tip: L.batteryTooltip(island.battery, island.batteryState, island.batteryMinutes)
                + (island.micInRing ? "\n" + L.privacyText(island.micApps, []) : "")
            // Point at the ring for the battery's details.
            HoverHandler {
                id: batteryHover
                margin: 6
            }
            readonly property bool tipShown: batteryHover.hovered
            QQC.ToolTip.visible: tipShown
            QQC.ToolTip.text: tip
            QQC.ToolTip.delay: 300
            ShapePath {
                fillColor: "transparent"
                strokeColor: palette.dark
                strokeWidth: 2.2
                PathAngleArc { centerX: 7; centerY: 7; radiusX: 5.5; radiusY: 5.5; startAngle: 0; sweepAngle: 360 }
            }
            ShapePath {
                fillColor: "transparent"
                strokeColor: island.charging ? "#30d158" : palette.windowText
                strokeWidth: 2.2
                capStyle: ShapePath.RoundCap
                PathAngleArc {
                    centerX: 7; centerY: 7; radiusX: 5.5; radiusY: 5.5
                    startAngle: -90
                    sweepAngle: 360 * Math.max(0, Math.min(100, island.battery)) / 100
                    Behavior on sweepAngle { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }
                }
            }
            // The mic dot, drawn by the ring itself so both share the exact centre.
            ShapePath {
                fillColor: island.micInRing ? "#ff9f0a" : "transparent"
                strokeColor: "transparent"
                PathAngleArc { centerX: 7; centerY: 7; radiusX: 2.6; radiusY: 2.6; startAngle: 0; sweepAngle: 360 }
            }
        }

        // Same shape as the jobs chip, in amber, so new notifications never read as a download or the battery.
        Rectangle {
            id: historyChip
            objectName: "historyChip"
            visible: island.showHistoryChip
            anchors.verticalCenter: parent.verticalCenter
            anchors.right: batteryRing.visible ? batteryRing.left : parent.right
            anchors.rightMargin: batteryRing.visible ? 8 : 12 + island.indicatorWidth
            width: historyRow.implicitWidth + 12
            height: 18
            radius: 9
            color: historyArea.containsMouse ? "#4a3815" : "#33270f"
            // Opens the Notifications tab.
            MouseArea {
                id: historyArea
                objectName: "historyChipArea"
                anchors.fill: parent
                anchors.margins: -5
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    island.requestedTab = "notifications"
                    island.open = true
                }
            }
            Row {
                id: historyRow
                anchors.centerIn: parent
                spacing: 4
                GlyphIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 11
                    height: 11
                    name: "notifications"
                    color: "#ffb340"
                }
                Text {
                    objectName: "historyChipText"
                    anchors.verticalCenter: parent.verticalCenter
                    text: island.newNotifications
                    color: "#ffb340"
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                    font.features: { "tnum": 1 }
                }
            }
        }

        IdleArt {
            objectName: "idleArt"
            visible: island.idleMode === "animation" && island.idleAnimation.startsWith("builtin:")
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            name: visible ? island.idleAnimation.slice(8) : ""
            playing: visible && !island.userIdle && (!island.animateOnHoverOnly || island.hovered)
        }

        AnimatedImage {
            objectName: "idleAnimation"
            visible: island.idleMode === "animation" && !island.idleAnimation.startsWith("builtin:")
            anchors.centerIn: parent
            width: island.width - 24
            height: island.height - 8
            fillMode: Image.PreserveAspectFit
            source: visible ? island.idleAnimation : ""
            // Playing all day keeps the GPU awake, so by default it only plays under the pointer.
            playing: visible && !island.userIdle && (!island.animateOnHoverOnly || island.hovered)
            asynchronous: true
        }
    }

    readonly property bool showMusic: activity === "music" && (mode === "compact" || mode === "peek")
    readonly property bool showTimer: activity === "timer" && (mode === "compact" || mode === "peek")
    readonly property bool showJobs: activity === "jobs" && (mode === "compact" || mode === "peek")
    readonly property color jobInk: Qt.lighter(palette.accent, 1.45)
    readonly property color jobTile: Qt.rgba(palette.accent.r, palette.accent.g, palette.accent.b, 0.22)
    // Pomodoro phases colour the countdown: tomato while focusing, green on a break.
    readonly property color timerTint: timer && timer.pomodoro ? (timer.phase === "work" ? "#ff6b5a" : "#30d158") : palette.brightText
    readonly property string timerText: timerActive ? L.countdownText(timer.paused ? timer.pausedRemainingMs : timer.remainingMs) : ""

    // Jobs never use a circle, so they can't be mistaken for the idle battery ring.
    component JobTile: Rectangle {
        width: 18
        height: 18
        radius: 6
        color: island.jobTile
        GlyphIcon {
            anchors.centerIn: parent
            width: 12
            height: 12
            name: "download-symbolic"
            color: island.jobInk
        }
    }

    // Shown on the music and timer turns while jobs run.
    component JobChip: Rectangle {
        objectName: "jobChip"
        visible: island.jobs.count > 0 && island.mode === "compact"
        anchors.verticalCenter: parent.verticalCenter
        width: chipRow.implicitWidth + 12
        height: 18
        radius: 9
        color: island.jobTile
        Row {
            id: chipRow
            anchors.centerIn: parent
            spacing: 4
            GlyphIcon {
                anchors.verticalCenter: parent.verticalCenter
                width: 10
                height: 10
                name: "download-symbolic"
                color: island.jobInk
            }
            Text {
                objectName: "jobChipText"
                anchors.verticalCenter: parent.verticalCenter
                text: (island.jobs.count > 1 ? island.jobs.count + " · " : "") + island.jobs.percent + "%"
                color: island.jobInk
                font.pixelSize: 11
                font.weight: Font.DemiBold
                font.features: { "tnum": 1 }
            }
        }
    }


    Slide {
        shown: island.showMusic

        CoverArt {
            id: art
            property real side: island.mode === "peek" ? 38 : 18
            Behavior on side { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            // Fades in what only the peek shows.
            property real peekFade: island.mode === "peek" ? 1 : 0
            Behavior on peekFade { NumberAnimation { duration: 220; easing.type: Easing.OutQuad } }
            width: side
            height: side
            radius: Math.round(side * 0.36)
            x: island.mode === "peek" ? 16 : 8
            Behavior on x { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            y: (island.height - side - (island.mode === "peek" && island.peekHasBar ? 18 : 0) * peekFade) / 2
            source: island.player ? island.artUrl : ""
            fallbackIcon: island.player ? island.player.iconName || island.player.desktopEntry || "" : ""
        }

        Bars {
            id: musicBars
            objectName: "bars"
            visible: island.mode === "compact"
            running: island.playing
            level: island.audioLevel
            color: island.coverTinted ? island.coverTint : palette.brightText
            anchors.right: parent.right
            anchors.rightMargin: 10 + island.indicatorWidth
            anchors.verticalCenter: parent.verticalCenter
        }

        // The song title between the cover and the bars, or the lyric line being sung when there
        // is one. A line too long for the gap scrolls slowly right to left, pausing at the start
        // of each pass.
        Item {
            id: compactTitle
            objectName: "compactTitle"
            visible: island.mode === "compact"
            anchors.left: art.right
            anchors.leftMargin: 8
            anchors.right: musicBars.left
            anchors.rightMargin: 8
            anchors.verticalCenter: art.verticalCenter
            height: compactTitleText.implicitHeight
            clip: true

            readonly property bool lyric: island.showsLyricLine && island.pillLyric !== ""
            readonly property string title: lyric ? island.pillLyric : (island.player ? island.player.track || "" : "")
            readonly property int gap: 40
            // The room the words will have once the pill has settled: while it grows for a lyric
            // line this is already the end width, so a line that fits never starts scrolling.
            readonly property real room: lyric ? Math.max(0, island.compactPillWidth - 70) : width
            readonly property bool scrolls: compactTitleText.implicitWidth > room
            readonly property real distance: compactTitleText.implicitWidth + gap
            // 0 at the start of a pass; the marquee moves it left while a line scrolls.
            property real scrollX: 0
            onTitleChanged: {
                restartScroll()
                lineFade.restart()
            }
            onScrollsChanged: restartScroll()
            onVisibleChanged: restartScroll()

            function restartScroll() {
                marqueeScroll.stop()
                scrollX = 0
                if (scrolls && visible)
                    marqueeScroll.start()
            }

            Row {
                id: marquee
                // A lyric line sits in the middle of the gap between the cover and the bars.
                x: compactTitle.scrolls ? compactTitle.scrollX
                   : compactTitle.lyric ? (compactTitle.width - compactTitleText.implicitWidth) / 2
                   : 0
                spacing: compactTitle.gap
                Text {
                    id: compactTitleText
                    objectName: "compactTitleText"
                    text: compactTitle.title
                    color: palette.windowText
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                }
                // A second copy follows the first, so the loop has no jump.
                Text {
                    visible: compactTitle.scrolls
                    text: compactTitle.title
                    color: palette.windowText
                    font: compactTitleText.font
                }
            }

            // Each new lyric line comes in softly instead of snapping over the old one.
            NumberAnimation {
                id: lineFade
                target: marquee
                property: "opacity"
                from: 0
                to: 1
                duration: 180
                easing.type: Easing.OutQuad
            }

            SequentialAnimation {
                id: marqueeScroll
                loops: Animation.Infinite
                PauseAnimation { duration: 1500 }
                NumberAnimation {
                    target: compactTitle
                    property: "scrollX"
                    from: 0
                    to: -compactTitle.distance
                    // About 30 pixels a second, or 80 for a lyric line, which won't stay long.
                    duration: compactTitle.distance / (compactTitle.lyric ? 80 : 30) * 1000
                }
            }
        }

        Column {
            visible: island.mode === "peek"
            opacity: art.peekFade
            anchors.left: art.right
            anchors.leftMargin: 12
            anchors.right: peekPrevious.left
            anchors.rightMargin: 6
            anchors.verticalCenter: art.verticalCenter

            Text {
                objectName: "title"
                width: parent.width
                text: island.player ? island.player.track : ""
                color: palette.windowText
                font.pixelSize: 13
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }
            Text {
                objectName: "artist"
                width: parent.width
                text: island.player ? island.player.artist : ""
                color: palette.placeholderText
                font.pixelSize: 12
                elide: Text.ElideRight
            }
        }

        PeekSeekBar {
            island: island
            visible: island.mode === "peek" && island.peekHasBar
            opacity: art.peekFade
            // Clear of the round corners, the same distance from both sides.
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 18
            anchors.rightMargin: 18
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 7
            height: 14
        }

        ControlButton {
            id: peekPrevious
            objectName: "peekPrevious"
            visible: island.mode === "peek"
            enabled: island.player !== null && island.player.canGoPrevious !== false
            opacity: (enabled ? 1 : 0.4) * art.peekFade
            anchors.right: peekPlayPause.left
            anchors.verticalCenter: art.verticalCenter
            iconName: "media-skip-backward"
            onClicked: island.player.Previous()
        }

        ControlButton {
            id: peekPlayPause
            objectName: "peekPlayPause"
            visible: island.mode === "peek"
            anchors.right: peekNext.left
            anchors.verticalCenter: art.verticalCenter
            opacity: art.peekFade
            iconName: island.playing ? "media-playback-pause" : "media-playback-start"
            onClicked: island.player.PlayPause()
        }

        ControlButton {
            id: peekNext
            objectName: "peekNext"
            visible: island.mode === "peek"
            enabled: island.player !== null && island.player.canGoNext !== false
            opacity: (enabled ? 1 : 0.4) * art.peekFade
            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.verticalCenter: art.verticalCenter
            iconName: "media-skip-forward"
            onClicked: island.player.Next()
        }

        JobChip {
            anchors.right: musicBars.left
            anchors.rightMargin: 8
        }
    }

    Slide {
        shown: island.showTimer

        GlyphIcon {
            id: timerIcon
            readonly property int side: island.mode === "peek" ? 24 : 16
            x: island.mode === "peek" ? 16 : 10
            anchors.verticalCenter: parent.verticalCenter
            width: side
            height: side
            name: "chronometer"
            color: island.timer && island.timer.pomodoro ? island.timerTint : palette.windowText
        }

        Text {
            id: timerCountdown
            objectName: "timerText"
            visible: island.mode === "compact"
            anchors.right: parent.right
            anchors.rightMargin: 12 + island.indicatorWidth
            anchors.verticalCenter: parent.verticalCenter
            text: island.timerText
            color: island.timerTint
            font.pixelSize: 13
            font.weight: Font.DemiBold
            font.features: { "tnum": 1 }
        }

        Column {
            visible: island.mode === "peek"
            anchors.left: timerIcon.right
            anchors.leftMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            Text {
                text: island.timerActive && island.timer.paused ? "Timer paused" : "Timer"
                color: palette.placeholderText
                font.pixelSize: 12
            }
            Text {
                objectName: "peekTimerText"
                text: island.timerText
                color: island.timer && island.timer.pomodoro ? island.timerTint : palette.windowText
                font.pixelSize: 15
                font.weight: Font.DemiBold
                font.features: { "tnum": 1 }
            }
        }

        ControlButton {
            objectName: "peekTimerToggle"
            visible: island.mode === "peek"
            anchors.right: parent.right
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            iconName: island.timerActive && island.timer.running ? "media-playback-pause" : "media-playback-start"
            onClicked: island.timer.running ? island.timer.pause() : island.timer.resume()
        }

        JobChip {
            anchors.right: timerCountdown.left
            anchors.rightMargin: 8
        }
    }

    Slide {
        shown: island.showJobs

        JobTile {
            id: jobsTile
            visible: island.mode === "compact"
            x: 8
            anchors.verticalCenter: parent.verticalCenter
        }
        Text {
            objectName: "jobsTitle"
            visible: island.mode === "compact"
            anchors.left: jobsTile.right
            anchors.leftMargin: 8
            anchors.right: jobsPercent.left
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            text: island.jobs.count === 1 ? L.jobName(island.jobs.shown[0]) : island.jobs.count + " jobs"
            color: palette.windowText
            font.pixelSize: 12
            font.weight: Font.DemiBold
            elide: Text.ElideRight
        }
        Text {
            id: jobsPercent
            objectName: "jobsPercent"
            visible: island.mode === "compact"
            anchors.right: parent.right
            anchors.rightMargin: 12 + island.indicatorWidth
            anchors.verticalCenter: parent.verticalCenter
            text: island.jobs.percent + "%"
            color: palette.placeholderText
            font.pixelSize: 12
            font.features: { "tnum": 1 }
        }
        // Combined progress along the bottom edge.
        Rectangle {
            visible: island.mode === "compact"
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.leftMargin: 12
            anchors.rightMargin: 12
            anchors.bottomMargin: 1
            height: 2
            radius: 1
            color: palette.button
            Rectangle {
                objectName: "jobsLine"
                width: parent.width * island.jobs.percent / 100
                height: parent.height
                radius: 1
                color: palette.accent
                Behavior on width { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }
            }
        }

        Column {
            objectName: "jobsList"
            visible: island.mode === "peek"
            anchors.fill: parent
            anchors.topMargin: 12
            anchors.leftMargin: 16
            anchors.rightMargin: 16
            Repeater {
                model: island.mode === "peek" ? island.jobs.shown.slice(0, island.jobs.count > 4 ? 3 : 4) : []
                delegate: Item {
                    id: row
                    required property var modelData
                    width: parent.width
                    height: 42
                    JobTile { id: rowTile; y: 2 }
                    Column {
                        anchors.left: rowTile.right
                        anchors.leftMargin: 10
                        anchors.right: rowPercent.left
                        anchors.rightMargin: 10
                        spacing: 3
                        Text {
                            width: parent.width
                            text: L.jobName(row.modelData)
                            color: palette.windowText
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                        }
                        Text {
                            readonly property string timeLeft: L.jobTimeLeft(row.modelData)
                            width: parent.width
                            text: island.jobs.count === 1 && row.modelData.totalBytes > 0
                                  ? L.formatSize(row.modelData.processedBytes || 0) + " of " + L.formatSize(row.modelData.totalBytes)
                                    + (row.modelData.speed > 0 ? " · " + L.formatSize(row.modelData.speed) + "/s" : "") + (timeLeft ? " · " + timeLeft + " left" : "")
                                  : L.jobVerb(row.modelData) + (timeLeft ? " · " + timeLeft + " left" : "")
                            color: palette.placeholderText
                            font.pixelSize: 11
                            elide: Text.ElideRight
                        }
                        Rectangle {
                            width: parent.width
                            height: 3
                            radius: 1.5
                            color: palette.button
                            Rectangle {
                                width: parent.width * (row.modelData.percent || 0) / 100
                                height: parent.height
                                radius: 1.5
                                color: palette.accent
                            }
                        }
                    }
                    Text {
                        id: rowPercent
                        anchors.right: parent.right
                        y: 4
                        text: (row.modelData.percent || 0) + "%"
                        color: palette.placeholderText
                        font.pixelSize: 12
                        font.features: { "tnum": 1 }
                    }
                }
            }
            Text {
                objectName: "jobsMore"
                visible: island.jobs.count > 4
                height: 30
                verticalAlignment: Text.AlignVCenter
                leftPadding: 28
                text: "+" + (island.jobs.count - 3) + " more"
                color: palette.placeholderText
                font.pixelSize: 12
            }
        }
    }

    Row {
        objectName: "dots"
        visible: island.activities.length > 1 && island.mode === "compact"
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 3
        spacing: 4
        Repeater {
            model: island.activities.length
            delegate: Rectangle {
                id: dot
                required property int index
                width: 4
                height: 4
                radius: 2
                color: dot.index === island.current % island.activities.length ? palette.windowText : palette.mid
            }
        }
    }

    TourCard { island: island }


    PillMenu { island: island }

    AlertView {
        alert: island.alert
        shown: island.mode === "alert"
        onButtonClicked: key => {
            if (island.alert && island.alert.serverId > 0)
                island.notificationAction(island.alert.serverId, key, island.alert.desktopEntry || "", island.alert.origin || "")
            island.alert = null
        }
    }

    // Mic and camera dots, plus the shelf count; they sit at the right end of the closed pill.
    Row {
        id: indicators
        objectName: "indicators"
        visible: island.showIndicators && (island.mode === "idle" || island.mode === "compact")
        anchors.right: parent.right
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        spacing: 6
        HoverHandler { id: indicatorHover }
        QQC.ToolTip.visible: indicatorHover.hovered && L.privacyText(island.micApps, island.cameraApps) !== ""
        QQC.ToolTip.text: L.privacyText(island.micApps, island.cameraApps)
        QQC.ToolTip.delay: 300

        Row {
            visible: island.shelf.length > 0
            anchors.verticalCenter: parent.verticalCenter
            spacing: 3
            GlyphIcon {
                anchors.verticalCenter: parent.verticalCenter
                width: 12
                height: 12
                name: "folder-download-symbolic"
                color: palette.placeholderText
            }
            Text {
                objectName: "shelfCount"
                anchors.verticalCenter: parent.verticalCenter
                text: island.shelf.length
                color: palette.placeholderText
                font.pixelSize: 11
                font.features: { "tnum": 1 }
            }
        }
        Rectangle {
            objectName: "micDot"
            visible: island.micApps.length > 0 && !island.micInRing
            anchors.verticalCenter: parent.verticalCenter
            width: 7
            height: 7
            radius: 3.5
            color: "#ff9f0a"
        }
        Rectangle {
            objectName: "cameraDot"
            visible: island.cameraApps.length > 0
            anchors.verticalCenter: parent.verticalCenter
            width: 7
            height: 7
            radius: 3.5
            color: "#30d158"
        }
    }

    DropArea {
        anchors.fill: parent
        onEntered: drag => drag.accepted = drag.hasUrls && !island.open
        onDropped: drop => island.addToShelf(drop.urls.map(u => String(u)))
    }

    // Opening from the music turn: the pill's cover flies to its place in the panel while the
    // island grows.
    property bool animateOpen: true
    CoverFlyer {
        id: flyer
        island: island
    }
    function landCover() { flyer.land() }
    property bool musicWasShown: false
    onMusicShownChanged: if (musicShown) musicWasShown = true
    function flyCoverIn() {
        if (!animateOpen || !musicWasShown || !panelLoader.item || !island.parent)
            return
        const target = panelLoader.item.coverTarget()
        if (target)
            flyer.fly(art, target, panelLoader.item)
    }

    Loader {
        id: panelLoader
        active: island.open
        NumberAnimation { id: panelFade; target: panelLoader; property: "opacity"; from: 0; to: 1; duration: 260; easing.type: Easing.OutQuad }
        onLoaded: {
            island.panelReady()
            island.flyCoverIn()
            if (island.animateOpen)
                panelFade.start()
        }
        focus: true
        anchors.fill: parent
        anchors.margins: 18
        anchors.topMargin: 14
        sourceComponent: HomePanel {
            tab: island.requestedTab || "home"
            songClock: island.songClock
            onCloseRequested: island.open = false
            showJoin: island.glances.meetings !== false
            onLinkRequested: url => {
                island.open = false
                island.linkRequested(url)
            }
            shelf: island.shelf
            onShelfChanged: island.shelf = shelf
            links: island.links
            colors: island.colors
            onColorPickRequested: {
                island.open = false
                island.colorPickRequested()
            }
            onCopyRequested: text => island.copyRequested(text)
            clipboard: island.clipboard
            notes: island.notes
            todos: island.todos
            updatePackages: island.updatePackages
            btDevices: island.btDevices
            onUpgradeRequested: {
                island.open = false
                island.upgradeRequested()
            }
            lyrics: island.lyrics
            holidays: island.holidays
            observances: island.observances
            weekStart: island.weekStart
            history: island.history
            newNotifications: island.newNotifications
            onNotificationsLeft: island.notificationsLeft()
            onNotificationClicked: (entry, origin) => {
                island.open = false
                island.notificationClicked(entry, origin)
            }
            extraTool: island.extraTool
            onExtraToolChanged: island.extraTool = extraTool
            player: island.player
            playerChoices: island.playerChoices
            onPlayerPicked: p => island.playerPicked(p)
            artUrl: island.artUrl
            musicTint: island.coverTinted ? island.coverTint : palette.brightText
            accentTint: island.musicTint
            timer: island.timer
            weather: island.weather
            calendar: island.calendar
            prayers: island.prayers
            now: island.now
            showQuickButtons: island.systemControls
            quickButtons: island.quickButtons
            showTime: island.panelTime
            showDate: island.panelDate
            hour12: island.hour12
            sound: island.sound
            onSettingsRequested: {
                island.open = false
                island.settingsRequested()
            }
        }
    }
}
