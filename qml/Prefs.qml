import QtQuick
import QtCore
import "logic.js" as L

QtObject {
    id: prefs

    // file: URL of the config file.
    required property string location

    readonly property var defaults: ({
        style: { look: "notch", accent: "#0a84ff", coverTint: false, liveBars: true, theme: "dark", translucent: false, color: "", opacity: -1, systemIcons: false, glass: false, glassTint: 50, systemFont: false,
                 appliedTheme: "default", textColor: "", dimTextColor: "", cardColor: "", buttonColor: "", background: "" },
        shape: { height: 32, idleWidth: 180, compactWidth: 260, radius: 12, ears: 8 },
        behaviour: { screen: "", cycleSeconds: 6, swipeHoldSeconds: 15, pausedMinutes: 5, dropMs: 560, openOnHover: false, coverLookup: true, lyrics: true, pillLyrics: true, lyricSourcesOff: [], pauseOnUnplug: true },
        weather: { city: "", latitude: 0, longitude: 0, fahrenheit: false, country: "" },
        prayer: { enabled: false, method: "auto", adzan: false, adjust: [0, 0, 0, 0, 0] },
        quickButtons: { battery: true, volume: true, wifi: true, bluetooth: true, dnd: true, awake: true, screenshot: true, lock: true, shutdown: false, reboot: false },
        panel: { time: true, date: true, hour12: false },
        show: { levels: true, notifications: true, privacy: true, devices: true, meetings: true, power: true, jobs: true, internet: true, disk: true, events: true, quakes: true, vpn: true, memory: true, heat: true },
        idle: { mode: "glances", events: true, battery: true, time: true, date: false, dateFormat: "ddd d MMM", weather: true, updates: false, todo: true, animateOnHoverOnly: true },
        history: { save: true, days: 7, system: true, apps: true, others: true, off: [] },
        fullScreen: { levels: true, jobs: true, privacy: true, devices: true, power: true, allNotifications: false, urgent: [], prayer: true }
    })

    // look: "notch" (joined to the top edge) or "pill" (floating below it).
    property Settings style: Settings {
        location: prefs.location
        category: "style"
        property string look: prefs.defaults.style.look
        property string accent: prefs.defaults.style.accent
        // Music controls take the cover's main colour.
        property bool coverTint: prefs.defaults.style.coverTint
        // The pill's level bars follow the sound instead of a loop.
        property bool liveBars: prefs.defaults.style.liveBars
        // The mode: "dark", "light" or "system" (follows Plasma's colour scheme).
        property string theme: prefs.defaults.style.theme
        // Blur what shows through when the island isn't fully opaque.
        property bool translucent: prefs.defaults.style.translucent
        // "" for the dark or light one, else "#rrggbb".
        property string color: prefs.defaults.style.color
        // Percent, 20..100; -1 until first set (see L.islandOpacity).
        property int opacity: prefs.defaults.style.opacity
        // The icon theme's icons instead of the island's own set.
        property bool systemIcons: prefs.defaults.style.systemIcons
        // Solid at the top, clear and blurred glass at the bottom; replaces the opacity. Tint is 0..100.
        property bool glass: prefs.defaults.style.glass
        property int glassTint: prefs.defaults.style.glassTint
        // The system's font instead of Inter.
        property bool systemFont: prefs.defaults.style.systemFont
        // The last theme applied (ThemeStore's key). The settings here are what counts: they can be changed after it.
        property string appliedTheme: prefs.defaults.style.appliedTheme
        // "" to follow the island's colour, else "#rrggbb".
        property string textColor: prefs.defaults.style.textColor
        property string dimTextColor: prefs.defaults.style.dimTextColor
        property string cardColor: prefs.defaults.style.cardColor
        property string buttonColor: prefs.defaults.style.buttonColor
        // file: or qrc: URL of a picture behind everything, "" for none.
        property string background: prefs.defaults.style.background
    }

    property Settings shape: Settings {
        location: prefs.location
        category: "shape"
        property int height: prefs.defaults.shape.height
        property int idleWidth: prefs.defaults.shape.idleWidth
        property int compactWidth: prefs.defaults.shape.compactWidth
        property int radius: prefs.defaults.shape.radius
        property int ears: prefs.defaults.shape.ears
    }

    property Settings behaviour: Settings {
        location: prefs.location
        category: "behaviour"
        // The name of the monitor the island is on (DP-1, say), or "" for automatic.
        property string screen: prefs.defaults.behaviour.screen
        property int cycleSeconds: prefs.defaults.behaviour.cycleSeconds
        property int swipeHoldSeconds: prefs.defaults.behaviour.swipeHoldSeconds
        property int pausedMinutes: prefs.defaults.behaviour.pausedMinutes
        property bool openOnHover: prefs.defaults.behaviour.openOnHover
        property bool coverLookup: prefs.defaults.behaviour.coverLookup
        property bool lyrics: prefs.defaults.behaviour.lyrics
        // The pill shows the line being sung instead of the title.
        property bool pillLyrics: prefs.defaults.behaviour.pillLyrics
        // Lyrics sources turned off in Settings, by name (L.lyricSources).
        property var lyricSourcesOff: prefs.defaults.behaviour.lyricSourcesOff
        // Pause music when headphones or Bluetooth audio go away, so it doesn't move to the speakers.
        property bool pauseOnUnplug: prefs.defaults.behaviour.pauseOnUnplug
        // How long the island's drop animation takes when Meta+Shift+N shows it (hiding takes three
        // quarters of it); 0 is instant.
        property int dropMs: prefs.defaults.behaviour.dropMs
        // The first-run tour has been seen or skipped.
        property bool tourSeen: false
        // Hidden with Meta+Shift+N until shown again, restarts included; reset leaves it alone.
        property bool hidden: false
    }

    // Calendar links are not part of reset: they are the user's data, not a look.
    property Settings calendar: Settings {
        location: prefs.location
        category: "calendar"
        property var icsUrls: []
        property var disabled: []
        property int refreshMinutes: 15
        // A country key from L.HOLIDAY_COUNTRIES, "" for none, or "auto" (from the system language).
        property string holidays: "auto"
        // Festivals and religious days, besides public holidays.
        property bool observances: true
        // "auto" (from the system locale), or a key from L.WEEK_STARTS.
        property string weekStart: "auto"
    }

    // An empty city means: find the location from the internet connection.
    property Settings weather: Settings {
        location: prefs.location
        category: "weather"
        property string city: prefs.defaults.weather.city
        property real latitude: prefs.defaults.weather.latitude
        property real longitude: prefs.defaults.weather.longitude
        property bool fahrenheit: prefs.defaults.weather.fahrenheit
        // ISO country code of the city picked in Settings, "" when found by IP.
        property string country: prefs.defaults.weather.country
    }

    // Off by default. method is "auto" (picked from the country) or a key of L.PRAYER_METHODS;
    // adjust holds minutes per prayer. lastPlace is JSON { lat, lon, country } of the last known
    // location, kept for starts without internet, so reset leaves it alone.
    property Settings prayer: Settings {
        location: prefs.location
        category: "prayer"
        property bool enabled: prefs.defaults.prayer.enabled
        property string method: prefs.defaults.prayer.method
        property bool adzan: prefs.defaults.prayer.adzan
        property var adjust: prefs.defaults.prayer.adjust
        property string lastPlace: ""
        // file: URL of the user's own call to prayer, "" for the built-in one; kept on reset.
        property string adzanFile: ""
        // Subuh's own call (it adds "as-salatu khayrun minan naum"); "" uses adzanFile.
        property string adzanSubuhFile: ""
    }

    property Settings quickButtons: Settings {
        location: prefs.location
        category: "quickButtons"
        property bool battery: prefs.defaults.quickButtons.battery
        property bool volume: prefs.defaults.quickButtons.volume
        property bool wifi: prefs.defaults.quickButtons.wifi
        property bool bluetooth: prefs.defaults.quickButtons.bluetooth
        property bool dnd: prefs.defaults.quickButtons.dnd
        property bool awake: prefs.defaults.quickButtons.awake
        property bool screenshot: prefs.defaults.quickButtons.screenshot
        property bool lock: prefs.defaults.quickButtons.lock
        property bool shutdown: prefs.defaults.quickButtons.shutdown
        property bool reboot: prefs.defaults.quickButtons.reboot
    }

    // Reactive snapshot shared by Main.qml and SettingsWindow.qml.
    readonly property var quickButtonStates: ({
        battery: quickButtons.battery,
        volume: quickButtons.volume,
        wifi: quickButtons.wifi,
        bluetooth: quickButtons.bluetooth,
        dnd: quickButtons.dnd,
        awake: quickButtons.awake,
        screenshot: quickButtons.screenshot,
        lock: quickButtons.lock,
        shutdown: quickButtons.shutdown,
        reboot: quickButtons.reboot
    })

    // The animation file is kept on reset, like calendar links: it's the user's own pick.
    property Settings idle: Settings {
        location: prefs.location
        category: "idle"
        property string mode: prefs.defaults.idle.mode
        property bool events: prefs.defaults.idle.events
        property bool battery: prefs.defaults.idle.battery
        property bool time: prefs.defaults.idle.time
        property bool date: prefs.defaults.idle.date
        property string dateFormat: prefs.defaults.idle.dateFormat
        property bool weather: prefs.defaults.idle.weather
        property bool updates: prefs.defaults.idle.updates
        property bool todo: prefs.defaults.idle.todo
        property bool animateOnHoverOnly: prefs.defaults.idle.animateOnHoverOnly
        property string animation: ""
    }

    property Settings show: Settings {
        location: prefs.location
        category: "show"
        property bool levels: prefs.defaults.show.levels
        property bool notifications: prefs.defaults.show.notifications
        property bool privacy: prefs.defaults.show.privacy
        property bool devices: prefs.defaults.show.devices
        property bool meetings: prefs.defaults.show.meetings
        property bool power: prefs.defaults.show.power
        property bool jobs: prefs.defaults.show.jobs
        property bool internet: prefs.defaults.show.internet
        property bool disk: prefs.defaults.show.disk
        property bool events: prefs.defaults.show.events
        property bool quakes: prefs.defaults.show.quakes
        property bool vpn: prefs.defaults.show.vpn
        property bool memory: prefs.defaults.show.memory
        property bool heat: prefs.defaults.show.heat
    }

    // Notification history. off holds the keys of apps switched off. known is JSON text of the apps
    // seen so far, [{ key, name, icon, kind }]; it and lastSeen are data, so reset leaves them alone.
    property Settings history: Settings {
        location: prefs.location
        category: "history"
        property bool save: prefs.defaults.history.save
        property int days: prefs.defaults.history.days
        property bool system: prefs.defaults.history.system
        property bool apps: prefs.defaults.history.apps
        property bool others: prefs.defaults.history.others
        property var off: prefs.defaults.history.off
        property string known: "[]"
        property real lastSeen: 0
    }

    // What comes in front of a full-screen app. urgent holds notification keys (L.notifKey).
    property Settings fullScreen: Settings {
        location: prefs.location
        category: "fullScreen"
        property bool levels: prefs.defaults.fullScreen.levels
        property bool jobs: prefs.defaults.fullScreen.jobs
        property bool privacy: prefs.defaults.fullScreen.privacy
        property bool devices: prefs.defaults.fullScreen.devices
        property bool power: prefs.defaults.fullScreen.power
        property bool allNotifications: prefs.defaults.fullScreen.allNotifications
        property var urgent: prefs.defaults.fullScreen.urgent
        property bool prayer: prefs.defaults.fullScreen.prayer
    }

    // The user's own data, so reset leaves it alone. Links are JSON: [{ name, url }].
    property Settings tools: Settings {
        location: prefs.location
        category: "tools"
        property string links: "[]"
        property var colors: []
    }

    property Settings panel: Settings {
        location: prefs.location
        category: "panel"
        property string extraTool: "clipboard"
        // The clock and date at the top of the open panel.
        property bool time: prefs.defaults.panel.time
        property bool date: prefs.defaults.panel.date
        // Times of day as 3:45 PM instead of 15:45, everywhere on the island.
        property bool hour12: prefs.defaults.panel.hour12
    }

    function reset() {
        for (const group in defaults)
            for (const key in defaults[group])
                prefs[group][key] = defaults[group][key]
    }

    Component.onCompleted: {
        // One-time migration from the old quickButtons.hidden list to individual booleans.
        const legacy = quickButtons.value("hidden")
        if (legacy === undefined || legacy === null || legacy === "")
            return
        const hidden = L.toList(legacy)
        for (const b of L.QUICK_BUTTONS) {
            if (b.defaultOn && hidden.includes(b.key)) {
                quickButtons[b.key] = false
                quickButtons.setValue(b.key, false)
            }
        }
        // Clear the old key so re-enabling a button later won't be undone on next launch.
        quickButtons.setValue("hidden", "")
        quickButtons.sync()
    }
}
