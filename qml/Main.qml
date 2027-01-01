import QtQuick
import org.kde.kirigami as Kirigami
import Island
import "logic.js" as L

Window {
    id: root

    width: 900
    height: 460
    visible: false
    color: "transparent"
    flags: Qt.FramelessWindowHint
    // Read by GlyphIcon.
    readonly property bool systemIcons: prefs.style.systemIcons

    // `dynamic-island --trace` logs how long opening the panel takes, step by step.
    readonly property bool trace: Qt.application.arguments.indexOf("--trace") >= 0
    property real traceStart: 0
    function traceStep(what) {
        if (!trace)
            return
        if (what === "click")
            traceStart = Date.now()
        console.log("trace", new Date().toISOString().slice(11, 23), "+" + (traceStart ? Date.now() - traceStart : 0) + " ms", what)
    }
    property bool traceFrame: false
    onFrameSwapped: if (traceFrame) {
        traceFrame = false
        traceStep("first frame drawn")
    }

    function updateInputRegion() {
        InputRegion.set(root, island.inputRect)
        updateBlur()
    }
    function updateBlur() {
        InputRegion.setBlur(root, island.inputRect, island.blurRadius, island.blurTopRadius, island.blurEar, island.blurBehind && island.translucent && island.height > 0.5)
    }

    Prefs {
        id: prefs
        location: "file://" + AppConfig.path
    }

    BlurSettings { id: blurSettings }

    ThemeStore { id: themeStore }

    IslandFont { system: prefs.style.systemFont }

    SettingsWindow {
        id: settingsWindow
        prefs: prefs
        calendar: calendarSource
        prayerPlace: prayerTimes.place
        appConfig: AppConfig
        blur: blurSettings
        themeStore: themeStore
        onTourRequested: {
            settingsWindow.close()
            prefs.behaviour.hidden = false
            island.startTour()
        }
    }

    MprisPlayers { id: mpris }

    SoundSource {
        id: soundSource
        monitorOutput: prefs.style.liveBars && island.wantsLevel && !root.hidden
    }

    ClipboardHistory { id: clipboardHistory }

    NotesStore { id: notesStore }

    TodoStore { id: todoStore }

    NotificationLog { id: notificationLog }

    NotificationHistory {
        id: history
        items: notificationLog.items
        lastSeen: prefs.history.lastSeen
        settings: ({ save: prefs.history.save, system: prefs.history.system, apps: prefs.history.apps, others: prefs.history.others,
                     off: L.toList(prefs.history.off), days: prefs.history.days })
        apps: L.parseKnownApps(prefs.history.known)
        onItemsEdited: items => notificationLog.save(items)
        onAppsEdited: apps => prefs.history.known = JSON.stringify(apps)
        onLastSeenChanged: prefs.history.lastSeen = lastSeen
        Component.onCompleted: prune()
    }

    NotificationWatcher {
        id: notificationWatcher
        onNotified: n => {
            // Saved before the pop-up switch: history keeps notifications even with island pop-ups off.
            history.add(n)
            if (!root.islandNotifications)
                return
            PlasmaSettings.hidePopupsFor(n.desktopEntry)
            if (!island.open && !SystemStatus.dndActive(fullScreen.active))
                root.alert(Object.assign({ kind: "notification" }, n), 5000)
        }
    }

    BluetoothWatcher {
        id: btWatcher
        onDeviceChanged: d => {
            if (prefs.show.devices && !island.open)
                root.alert(Object.assign({ kind: "device" }, d), 4000)
        }
    }

    JobWatcher {
        enabled: prefs.show.jobs
        onUpdated: (key, props) => jobsModel.update(key, props)
        onEnded: (key, code, error) => jobsModel.end(key, code, error)
        onOwnerGone: sender => jobsModel.dropSender(sender)
    }

    JobsModel {
        id: jobsModel
        onFinished: job => {
            if (!SystemStatus.dndActive(fullScreen.active))
                root.queueAlert({ kind: "job", ok: true, title: L.jobDoneTitle(job), body: job.name, folder: job.folder }, 4000)
        }
        onFailed: (job, error) => root.queueAlert({ kind: "job", ok: false, title: L.jobFailTitle(job), body: job.name + (error ? " · " + error : ""), folder: job.folder }, 4000)
    }
    readonly property bool jobsOn: prefs.show.jobs
    onJobsOnChanged: if (!jobsOn) jobsModel.clear()

    // Every alert goes through here. Over a full-screen app only the kinds chosen in Settings show.
    FullScreenWatcher {
        id: fullScreen
        enabled: true
        screenName: root.screen ? root.screen.name : ""
    }
    // Clicking into another app closes the panel; the pointer may never have touched it.
    Connections {
        target: fullScreen
        function onSwitched() { island.open = false }
    }
    PanelShortcut {
        // Opening the panel brings a hidden island back.
        onActivated: {
            prefs.behaviour.hidden = false
            island.toggleFromKeyboard()
        }
        onClipboardActivated: {
            prefs.behaviour.hidden = false
            island.openTabFromKeyboard("clipboard")
        }
        // Showing also ends "Hide for 1 hour".
        onVisibilityActivated: {
            const show = root.hidden || island.hiddenByUser
            island.hiddenByUser = false
            prefs.behaviour.hidden = !show
        }
    }

    // Hidden by its shortcut, the island is out of the way altogether: no alerts, Plasma's own volume
    // box and popups come back, and the window goes once the island is drawn up into the edge.
    readonly property bool hidden: prefs.behaviour.hidden
    onHiddenChanged: if (hidden) {
        island.open = false
        island.menuOpen = false
        island.alert = null
    }
    // Plasma's edit mode takes the window away too. main.cpp reads this before showing it.
    readonly property bool away: (hidden && island.drop === 0) || SystemStatus.editMode
    onAwayChanged: {
        island.open = false
        visible = !away
        updateInputRegion()
    }

    // By name, since Qt reuses its screen objects when monitors come and go.
    readonly property string wantedScreen: L.pickScreen(Array.from(Qt.application.screens, s => s.name), prefs.behaviour.screen)
    onWantedScreenChanged: moveToScreen()
    // main.cpp shows the window first, once it is set up as a layer.
    property bool shownOnce: false
    onVisibleChanged: if (visible) shownOnce = true
    // A layer stays on the screen it was shown on, so it is hidden and shown again. That also brings
    // it back after its monitor was unplugged, which closes it.
    function moveToScreen() {
        const target = Array.from(Qt.application.screens).find(s => s.name === wantedScreen)
        if (!target)
            return
        visible = false
        screen = target
        if (shownOnce) {
            visible = !away
            updateInputRegion()
        }
    }

    function alert(a, ms) {
        if (hidden)
            return false
        // The prayer alert keeps the pill while it shows: others wait, and level boxes would be stale by then.
        if (island.alert && island.alert.kind === "prayer" && a.kind !== "prayer") {
            if (["volume", "brightness", "capslock", "numlock"].includes(a.kind))
                return false
            queuedAlerts = queuedAlerts.concat([{ alert: a, ms: ms }])
            return true
        }
        const f = prefs.fullScreen
        if (fullScreen.active && !L.fullScreenAllowed(a, { levels: f.levels, jobs: f.jobs, privacy: f.privacy, devices: f.devices, power: f.power,
                                                            allNotifications: f.allNotifications, urgent: L.toList(f.urgent), prayer: f.prayer }))
            return false
        island.showAlert(a, ms)
        return true
    }

    // Job and privacy alerts wait while the panel is open or another alert is up, then play one by one.
    property var queuedAlerts: []
    function queueAlert(a, ms) {
        queuedAlerts = queuedAlerts.concat([{ alert: a, ms: ms }])
        flushAlerts()
    }
    // A prayer alert goes ahead of any waiting ones.
    function urgentAlert(a, ms) {
        queuedAlerts = [{ alert: a, ms: ms }].concat(queuedAlerts)
        flushAlerts()
    }
    function flushAlerts() {
        if (!queuedAlerts.length || island.open || island.alert !== null)
            return
        const next = queuedAlerts[0]
        queuedAlerts = queuedAlerts.slice(1)
        // A prayer alert that waited past its call to prayer shows only briefly.
        if (next.alert.kind === "prayer" && !SoundPlayer.playing)
            next.ms = Math.min(next.ms, 5000)
        // A dropped one changes nothing that would flush the rest, so move on now.
        if (!root.alert(next.alert, next.ms)) {
            if (next.alert.kind === "prayer")
                SoundPlayer.stop()
            flushAlerts()
        }
    }
    Connections {
        target: island
        function onOpenChanged() { root.flushAlerts() }
        function onAlertChanged() { root.flushAlerts() }
    }

    // An alert per app that starts using the mic or camera. Before levelsReady, apps already
    // recording at startup are only remembered.
    property var lastMic: []
    property var lastCamera: []
    function privacyAlerts(now, last, device) {
        if (levelsReady && prefs.show.privacy && !island.open)
            for (const app of L.newApps(last, now))
                queueAlert({ kind: "privacy", app: app, device: device }, 3000)
        return now
    }
    Connections {
        target: soundSource
        function onRecordersChanged() { root.lastMic = root.privacyAlerts(soundSource.recorders, root.lastMic, "microphone") }
    }
    Connections {
        target: cameraWatcher
        function onAppsChanged() { root.lastCamera = root.privacyAlerts(cameraWatcher.apps, root.lastCamera, "camera") }
    }

    UpdatesWatcher {
        id: updatesWatcher
        enabled: prefs.idle.mode === "glances" && prefs.idle.updates
    }

    CameraWatcher {
        id: cameraWatcher
        enabled: prefs.show.privacy
    }

    // Plasma's Caps Lock and Num Lock boxes go with its other on-screen boxes when levels are on, so these take their place.
    CapsLockWatcher {
        id: capsLockWatcher
        enabled: prefs.show.levels
        onCapsLockPressed: if (root.levelsReady && !island.open)
            root.alert({ kind: "capslock", on: on }, 1500)
        onNumLockPressed: if (root.levelsReady && !island.open)
            root.alert({ kind: "numlock", on: numLock }, 1500)
    }

    // Plasma's own box and popups go away while the island shows the same thing.
    readonly property bool islandLevels: prefs.show.levels && !hidden
    readonly property bool islandNotifications: prefs.show.notifications && !hidden
    onIslandLevelsChanged: PlasmaSettings.setOsdEnabled(!islandLevels)
    onIslandNotificationsChanged: PlasmaSettings.setPopupsEnabled(!islandNotifications)

    // Volume reports a burst of changes while the sound devices load at startup.
    property bool levelsReady: false
    Timer {
        interval: 3000
        running: true
        onTriggered: root.levelsReady = true
    }
    // Not shown for the first reading at startup, only for a real plug or unplug.
    readonly property bool plugged: SystemStatus.charging
    onPluggedChanged: if (levelsReady && prefs.show.power && !island.open)
        root.alert({ kind: "power", value: SystemStatus.battery, plugged: plugged }, 3000)
    // Internet check: Arch's NetworkManager test page, once a minute while Wi-Fi is on. NetworkManager's
    // own check is often switched off, and then it calls any Wi-Fi link "full" internet.
    property int netFails: 0
    property var netRequest: null
    Timer {
        interval: 60000
        repeat: true
        triggeredOnStart: true
        running: prefs.show.internet && SystemStatus.wifi
        onRunningChanged: if (!running) root.netFails = 0
        onTriggered: {
            // A request still hanging after a minute counts as a miss.
            if (root.netRequest)
                root.netRequest.abort()
            const xhr = new XMLHttpRequest()
            root.netRequest = xhr
            xhr.onreadystatechange = function() {
                if (xhr.readyState !== XMLHttpRequest.DONE)
                    return
                if (root.netRequest === xhr)
                    root.netRequest = null
                const r = L.netCheck(root.netFails, xhr.status === 200 && xhr.responseText.trim() === "NetworkManager is online")
                root.netFails = r.fails
                if (r.alert)
                    root.queueAlert({ kind: "internet", online: r.alert === "up" }, r.alert === "up" ? 2500 : 4000)
            }
            xhr.open("GET", "http://ping.archlinux.org/nm-check.txt")
            xhr.send()
        }
    }

    property bool diskWarned: false
    Timer {
        interval: 10 * 60000
        repeat: true
        triggeredOnStart: true
        running: prefs.show.disk
        onTriggered: {
            const used = SystemStatus.diskUsedPercent()
            const r = L.diskCheck(used, root.diskWarned)
            root.diskWarned = r.warned
            if (r.alert)
                root.queueAlert({ kind: "disk", value: used }, 5000)
        }
    }

    // Headphones or Bluetooth audio going away: pause every player, so the music doesn't carry on
    // out of the speakers. Unplugging wired ones can change the port on the same sink, or the sink.
    readonly property var outputDevice: soundSource.defaultOutput
    readonly property bool privateOutput: outputDevice !== null && L.privateOutput(outputDevice.name,
        outputDevice.ports && outputDevice.ports.length ? outputDevice.ports[outputDevice.activePortIndex].name : "",
        outputDevice.properties ? outputDevice.properties["device.form_factor"] : "")
    onPrivateOutputChanged: if (!privateOutput && levelsReady && prefs.behaviour.pauseOnUnplug)
        for (const p of mpris.list)
            if (p.playbackStatus === L.Status.Playing)
                p.Pause()

    // Memory at 90% (again after under 80%), and the processor at 95°C for a whole minute (again
    // after under 85°C). Read every 15 seconds; both are small files the kernel keeps.
    property bool memoryWarned: false
    property bool heatWarned: false
    property var lastTemps: []
    Timer {
        interval: 15000
        repeat: true
        running: prefs.show.memory || prefs.show.heat
        onTriggered: {
            if (prefs.show.memory) {
                const used = SystemStatus.memoryUsedPercent()
                const m = L.levelCheck(used, root.memoryWarned, 90, 80)
                root.memoryWarned = m.warned
                if (m.alert)
                    root.queueAlert({ kind: "memory", value: used }, 6000)
            }
            const t = prefs.show.heat ? SystemStatus.cpuTemperature() : -1
            if (t < 0)
                return
            root.lastTemps = root.lastTemps.concat([t]).slice(-4)
            // The coolest of the last 4 readings: a minute of heat, not a short spike.
            const h = L.levelCheck(root.lastTemps.length < 4 ? 0 : Math.min(...root.lastTemps), root.heatWarned, 95, 85)
            root.heatWarned = h.warned
            if (h.alert)
                root.queueAlert({ kind: "heat", value: t }, 6000)
        }
    }

    // A reminder 5 minutes before each timed calendar event; clicking it joins the meeting, if there's a link.
    property var firedEvents: []
    Timer {
        interval: 30000
        repeat: true
        triggeredOnStart: true
        running: prefs.show.events && calendarSource.configured
        onTriggered: {
            const r = L.eventReminder(calendarSource.upNext(3), Date.now(), root.firedEvents)
            if (!r)
                return
            root.firedEvents = root.firedEvents.concat([r.id]).slice(-20)
            if (!SystemStatus.dndActive(fullScreen.active))
                root.queueAlert({ kind: "event", title: r.title, time: "in " + r.minutes + " min", link: r.link }, 8000)
        }
    }

    // Earthquakes felt near you, from BMKG's public list; Indonesia only. It's fetched whole, so
    // BMKG never learns where you are.
    property var firedQuakes: []
    Timer {
        interval: 2 * 60000
        repeat: true
        triggeredOnStart: true
        running: prefs.show.quakes && weatherSource.country === "ID" && !isNaN(weatherSource.latitude)
        onTriggered: {
            const xhr = new XMLHttpRequest()
            xhr.onreadystatechange = function() {
                if (xhr.readyState !== XMLHttpRequest.DONE || xhr.status !== 200)
                    return
                let list = []
                try { list = JSON.parse(xhr.responseText).Infogempa.gempa } catch (e) { return }
                for (const q of L.nearbyQuakes(list, weatherSource.latitude, weatherSource.longitude, Date.now(), root.firedQuakes)) {
                    root.firedQuakes = root.firedQuakes.concat([q.id]).slice(-30)
                    root.urgentAlert({ kind: "quake", magnitude: q.magnitude, km: q.km, place: q.place,
                                       link: "https://www.bmkg.go.id/gempabumi/gempabumi-dirasakan" }, 8000)
                }
            }
            xhr.open("GET", "https://www.bmkg.go.id/publik/gempa/dirasakan")
            // BMKG refuses Qt's usual "Mozilla/5.0" with a 403.
            xhr.setRequestHeader("User-Agent", "Qt")
            xhr.send()
        }
    }

    // A VPN coming up or dropping; the ones already up at startup are only remembered.
    property var lastVpns: []
    readonly property var vpns: SystemStatus.vpns
    onVpnsChanged: {
        if (levelsReady && prefs.show.vpn) {
            for (const name of L.newApps(lastVpns, vpns))
                queueAlert({ kind: "vpn", name: name, on: true }, 3000)
            for (const name of L.newApps(vpns, lastVpns))
                queueAlert({ kind: "vpn", name: name, on: false }, 4000)
        }
        lastVpns = vpns
    }

    function showLevel(kind, value, muted) {
        if (levelsReady && prefs.show.levels && !island.open)
            root.alert({ kind: kind, value: value, muted: muted }, 1500)
    }
    Connections {
        target: soundSource.defaultOutput
        function onVolumeChanged() { root.showLevel("volume", soundSource.defaultOutput.volume / 65536 * 100, soundSource.defaultOutput.muted) }
        function onMutedChanged() { root.showLevel("volume", soundSource.defaultOutput.volume / 65536 * 100, soundSource.defaultOutput.muted) }
    }

    TimerModel {
        id: timerModel
        onFinished: Notifier.timerDone()
        onPhaseFinished: (ended, next) => {
            const m = L.pomodoroMessage(ended, next, next === "work" ? workMinutes : next === "longBreak" ? longBreakMinutes : breakMinutes)
            Notifier.timerDone(m.title, m.body)
        }
    }

    WeatherSource {
        id: weatherSource
        override: prefs.weather.city !== ""
            ? { latitude: prefs.weather.latitude, longitude: prefs.weather.longitude, city: prefs.weather.city, country: prefs.weather.country }
            : null
        fahrenheit: prefs.weather.fahrenheit
        onLocated: (lat, lon, countryCode) => {
            prefs.prayer.lastPlace = JSON.stringify({ lat: lat, lon: lon, country: countryCode })
            if (prefs.weather.city && !prefs.weather.country && countryCode)
                prefs.weather.country = countryCode
        }
    }

    PrayerSource {
        id: prayerTimes
        prefs: prefs
        weather: weatherSource
    }

    // An alert at each prayer time. With the call to prayer on, the alert stays while it plays;
    // the sound starts on time even if the alert has to wait for the panel or another alert.
    property var firedPrayers: []
    // The call playing is the user's own file, so a failure falls back to the built-in one once.
    property bool ownAdzanPlaying: false
    Timer {
        interval: 15000
        repeat: true
        running: prefs.prayer.enabled
        onTriggered: {
            const now = Date.now()
            const soon = L.prayerReminder(prayerTimes.next(now), now, root.firedPrayers)
            if (soon) {
                root.firedPrayers = root.firedPrayers.concat([soon.id]).slice(-20)
                if (!island.open && !SystemStatus.dndActive(fullScreen.active))
                    root.alert({ kind: "prayerSoon", name: soon.name, time: "in " + soon.minutes + " min" }, 5000)
            }
            const due = L.prayerDue(prayerTimes.day(0), now, root.firedPrayers)
            if (!due)
                return
            root.firedPrayers = root.firedPrayers.concat([L.dayKeyOf(due.ms) + due.key]).slice(-20)
            // No sound without an alert to stop it: skipped together while hidden, under do not disturb or a full-screen app.
            if (root.hidden || SystemStatus.dndActive(fullScreen.active) || (fullScreen.active && !prefs.fullScreen.prayer))
                return
            const own = L.adzanFor(due.key, prefs.prayer.adzanFile, prefs.prayer.adzanSubuhFile)
            root.ownAdzanPlaying = prefs.prayer.adzan && !!own && SoundPlayer.play(own)
            const withSound = prefs.prayer.adzan && (root.ownAdzanPlaying || SoundPlayer.play("adzan.ogg"))
            const d = new Date(due.ms)
            root.urgentAlert({ kind: "prayer", name: due.name, time: L.clockTime(d, prefs.panel.hour12) },
                             withSound ? 600000 : 5000)
        }
    }
    // Closing the alert (a click, Meta+N opening the panel) stops the sound; the sound ending closes the alert.
    property bool prayerAlertShown: false
    Connections {
        target: island
        function onAlertChanged() {
            const shown = !!island.alert && island.alert.kind === "prayer"
            if (root.prayerAlertShown && !shown)
                SoundPlayer.stop()
            root.prayerAlertShown = shown
        }
    }
    Connections {
        target: SoundPlayer
        function onFinished(ok) {
            // The user's own file couldn't be played: the built-in call takes over.
            const retry = !ok && root.ownAdzanPlaying
            root.ownAdzanPlaying = false
            if (retry && island.alert && island.alert.kind === "prayer" && SoundPlayer.play("adzan.ogg"))
                return
            if (island.alert && island.alert.kind === "prayer")
                island.alert = null
        }
    }
    readonly property bool adzanWanted: prefs.prayer.enabled && prefs.prayer.adzan
    onAdzanWantedChanged: if (!adzanWanted) SoundPlayer.stop()

    // Public holidays and festivals, from Google's calendar for the chosen country.
    readonly property string holidayCountry: L.holidayCountry(prefs.calendar.holidays, Qt.locale().name, prayerTimes.place.country)
    CalendarSource {
        id: holidaySource
        urls: root.holidayCountry ? [L.holidayUrl(root.holidayCountry)] : []
        refreshMinutes: 24 * 60
    }

    CalendarSource {
        id: calendarSource
        urls: L.toList(prefs.calendar.icsUrls).filter(u => !L.toList(prefs.calendar.disabled).includes(u))
        refreshMinutes: prefs.calendar.refreshMinutes
    }

    LyricsSource {
        id: lyricsSource
        enabled: prefs.behaviour.lyrics && !root.hidden
        // The pill asks too, while it shows the current line in place of the title.
        wantedPill: island.wantsLyrics
        off: L.toList(prefs.behaviour.lyricSourcesOff)
        artist: source.player ? source.player.artist || "" : ""
        title: source.player ? source.player.track || "" : ""
        album: source.player ? source.player.album || "" : ""
        lengthUs: source.player ? source.player.length || 0 : 0
    }

    CoverColor {
        id: coverColor
        source: prefs.style.coverTint ? source.artUrl : ""
    }

    PlayerSource {
        id: source
        players: mpris.list
        pauseTimeoutMs: prefs.behaviour.pausedMinutes * 60000
        coverLookup: prefs.behaviour.coverLookup
    }

    // A song starting over (repeat one, previous) seeks to 0, which Plasma doesn't pass on when its
    // copy of the position already reads 0; the player's own Seeked signal is taken straight.
    Connections {
        target: MprisSeeks
        function onSeeked(identity, title, position) {
            if (source.player && source.player.identity === identity && (source.player.track || "") === title)
                island.songClock.moveTo(position)
        }
        // A new song can take a moment to start after it says it's at 0:00, and a player can stall,
        // so the counted time is checked against the player's own while it's shown. Smaller
        // differences are left alone, so the time never twitches.
        function onPositionRead(identity, title, position) {
            if (source.player && source.player.identity === identity && (source.player.track || "") === title && Math.abs(island.songClock.value - position) > 250000)
                island.songClock.moveTo(position)
        }
    }
    Timer {
        interval: 2000
        repeat: true
        triggeredOnStart: true
        running: island.songClock.active && island.songClock.player !== null
        onTriggered: if (source.player) MprisSeeks.askPosition(source.player.identity || "", source.player.track || "")
    }

    Island {
        id: island
        anchors.horizontalCenter: parent.horizontalCenter
        // The pill floats a little below the screen edge.
        y: 6 * island.pillAmount * Math.min(1, island.drop * 2)
        gone: root.hidden
        dropMs: prefs.behaviour.dropMs
        pill: prefs.style.look === "pill"
        palette.accent: prefs.style.accent
        player: source.player
        playerChoices: source.choices
        onPlayerPicked: p => source.pin(p)
        onVolumeStep: steps => {
            const out = soundSource.defaultOutput
            if (!out)
                return
            const v = L.volumeAfterSteps(out.volume, steps, 65536)
            const muted = L.mutedAfter(v, out.muted, steps > 0)
            out.volume = v
            if (muted !== out.muted)
                out.muted = muted
        }
        artUrl: source.artUrl
        lightTheme: prefs.style.theme === "light" || (prefs.style.theme === "system" && Kirigami.Theme.backgroundColor.hslLightness > 0.5)
        customColor: prefs.style.color || "transparent"
        fillOpacity: L.islandOpacity(prefs.style.opacity, prefs.style.translucent) / 100
        ownColors: ({ text: prefs.style.textColor, dim: prefs.style.dimTextColor, card: prefs.style.cardColor, button: prefs.style.buttonColor })
        background: prefs.style.background
        glass: prefs.style.glass
        glassTint: prefs.style.glassTint
        blurBehind: prefs.style.glass ? blurSettings.refraction : prefs.style.translucent
        onBlurRadiusChanged: root.updateBlur()
        onBlurTopRadiusChanged: root.updateBlur()
        onBlurEarChanged: root.updateBlur()
        onTranslucentChanged: root.updateBlur()
        onBlurBehindChanged: root.updateBlur()
        audioLevel: prefs.style.liveBars ? soundSource.outputLevel : -1
        pillLyrics: prefs.behaviour.pillLyrics
        coverTinted: coverColor.valid
        coverTint: coverColor.valid ? coverColor.color : "transparent"
        timer: timerModel
        weather: weatherSource
        calendar: calendarSource
        sound: soundSource
        micApps: prefs.show.privacy ? soundSource.recorders : []
        jobs: jobsModel.summary
        cameraApps: cameraWatcher.apps
        onNotificationClicked: (entry, origin) => WindowActivator.activate(entry, WindowActivator.originHint(origin), true)
        onNotificationAction: (serverId, key, entry, origin) => {
            notificationWatcher.invokeAction(serverId, key)
            // The app gets the click but can't raise itself on Wayland; bring its window forward
            // once it has switched to the right tab or chat.
            if (key === "default" && entry)
                Qt.callLater(() => activateLater.activateSoon(entry, origin))
        }
        onLinkRequested: url => Qt.openUrlExternally(url)
        onDiskUsageRequested: SystemStatus.openDiskUsage()
        clipboard: clipboardHistory
        notes: notesStore
        todos: todoStore
        lyrics: lyricsSource
        holidays: holidaySource
        observances: prefs.calendar.observances
        weekStart: L.weekStartDay(prefs.calendar.weekStart, Qt.locale().firstDayOfWeek)
        onTodoDone: id => todoStore.setDone(id, true)
        history: history
        newNotifications: history.newCount
        onNotificationsLeft: history.leave()
        links: L.parseLinks(prefs.tools.links)
        colors: L.toList(prefs.tools.colors)
        onColorPickRequested: SystemStatus.pickColor()
        onCopyRequested: text => clipboardHistory.copyText(text)
        extraTool: prefs.panel.extraTool
        onExtraToolChanged: prefs.panel.extraTool = extraTool
        focus: true
        onWantsKeyboardChanged: InputRegion.setKeyboard(root, wantsKeyboard, openedByKeyboard)
        onOpenedByKeyboardChanged: InputRegion.setKeyboard(root, wantsKeyboard, openedByKeyboard)
        barHeight: prefs.shape.height
        idleWidth: prefs.shape.idleWidth
        compactWidth: prefs.shape.compactWidth
        cornerRadius: prefs.shape.radius
        earSize: prefs.shape.ears
        cycleInterval: prefs.behaviour.cycleSeconds * 1000
        swipeHold: prefs.behaviour.swipeHoldSeconds * 1000
        openOnHover: prefs.behaviour.openOnHover
        quickButtons: prefs.quickButtonStates
        panelTime: prefs.panel.time
        panelDate: prefs.panel.date
        hour12: prefs.panel.hour12
        dateFormat: prefs.idle.dateFormat
        battery: SystemStatus.battery
        charging: SystemStatus.charging
        batteryState: SystemStatus.batteryState
        batteryMinutes: SystemStatus.batteryMinutes
        idleMode: prefs.idle.mode
        glances: ({ events: prefs.idle.events, battery: prefs.idle.battery, time: prefs.idle.time, date: prefs.idle.date, weather: prefs.idle.weather, updates: prefs.idle.updates, todo: prefs.idle.todo, meetings: prefs.show.meetings })
        prayers: prefs.prayer.enabled ? prayerTimes : null
        updates: updatesWatcher.count
        updatePackages: updatesWatcher.packages
        btDevices: btWatcher.devices
        onUpgradeRequested: updatesWatcher.upgrade()
        idleAnimation: prefs.idle.animation || "builtin:aurora"
        animateOnHoverOnly: prefs.idle.animateOnHoverOnly
        userIdle: SystemStatus.userIdle
        onSettingsRequested: root.showSettings()
        onTourFinished: prefs.behaviour.tourSeen = true
        dnd: SystemStatus.dnd
        onMenuAction: key => {
            if (key === "dnd-hour") {
                SystemStatus.setDnd(true)
                dndHour.restart()
            } else if (key === "dnd-off") {
                dndHour.stop()
                SystemStatus.setDnd(false)
            } else if (key === "hide-hour") {
                island.hiddenByUser = true
                hideHour.restart()
            } else if (key === "show") {
                island.hiddenByUser = false
            } else if (key === "settings") {
                root.showSettings()
            }
        }
        onPressedForTrace: root.traceStep("click")
        onPanelReady: {
            root.traceStep("panel built")
            root.traceFrame = root.trace
        }
        onOpenChanged: if (open) {
            root.traceStep("open")
            // Opening the panel (Meta+N) brings a hidden island back.
            hiddenByUser = false
            SystemStatus.refresh()
            calendarSource.refreshIfStale()
        }
        onInputRectChanged: root.updateInputRegion()
        coveredByFullScreen: fullScreen.active
        onWantsFrontChanged: InputRegion.setLayer(root, wantsFront)
    }

    // The tour waits until startup's burst of alerts is over.
    Timer {
        interval: 4000
        running: !prefs.behaviour.tourSeen && !root.hidden
        onTriggered: island.startTour()
    }

    Timer {
        id: activateLater
        interval: 200
        property string entry
        property string origin
        function activateSoon(e, o) {
            entry = e
            origin = o
            restart()
        }
        onTriggered: WindowActivator.activate(entry, WindowActivator.originHint(origin))
    }

    function showSettings() {
        settingsWindow.show()
        settingsWindow.raise()
        settingsWindow.requestActivate()
    }
    // "Pause notifications for 1 hour" and "Hide for 1 hour" from the pill's menu.
    Timer {
        id: dndHour
        interval: 3600000
        onTriggered: SystemStatus.setDnd(false)
    }
    // Turned off elsewhere (Plasma's tray): the hour is over, so it can't end a later pause.
    Connections {
        target: SystemStatus
        function onChanged() { if (!SystemStatus.dnd) dndHour.stop() }
    }
    Timer {
        id: hideHour
        interval: 3600000
        onTriggered: island.hiddenByUser = false
    }

    // A backstop for the charge level; plugging in and pulling the charger arrive from UPower at once.
    Timer {
        interval: 20000
        repeat: true
        running: true
        triggeredOnStart: true
        onTriggered: SystemStatus.refreshBattery()
    }

    // Plasma's edit mode puts its toolbar where the island sits. It sends no change signal, so ask once a second.
    Timer {
        interval: 1000
        repeat: true
        running: true
        onTriggered: SystemStatus.refreshEditMode()
    }

    Connections {
        target: SystemStatus
        function onAboutToScreenshot() { island.open = false }
        function onColorPicked(hex) {
            prefs.tools.colors = L.pushColor(L.toList(prefs.tools.colors), hex)
            clipboardHistory.copyText(L.colorFormats(hex).hex)
            root.alert({ kind: "color", value: hex }, 2500)
        }
        function onBrightnessChanged(percent) { root.showLevel("brightness", percent, false) }
    }

    Component.onCompleted: {
        // The first To-Do version's list, moved over once.
        todoStore.importLegacy()
        // Not before now: an island hidden at login starts out gone rather than animating away.
        island.dropAnimated = true
        updateInputRegion()
        PlasmaSettings.setOsdEnabled(!islandLevels)
        PlasmaSettings.setPopupsEnabled(!islandNotifications)
    }
}
