import QtQuick
import QtCore
import QtTest
import "../qml"
import "../qml/logic.js" as L

TestCase {
    id: tc
    name: "Prefs"

    property string file: StandardPaths.writableLocation(StandardPaths.TempLocation) + "/island-prefs-test-" + Date.now() + ".conf"

    Component {
        id: prefsComp
        Prefs { location: tc.file }
    }

    function test_values_survive_restart() {
        const a = createTemporaryObject(prefsComp, tc)
        a.shape.height = 36
        a.calendar.icsUrls = ["https://a.example/x.ics", "https://b.example/y.ics"]
        a.quickButtons.lock = false
        a.quickButtons.shutdown = true                                 // +
        a.calendar.weekStart = "monday"
        // Settings writes changes to the file after a short delay.
        wait(700)
        const b = createTemporaryObject(prefsComp, tc)
        compare(b.shape.height, 36)
        compare(L.toList(b.calendar.icsUrls), ["https://a.example/x.ics", "https://b.example/y.ics"])
        compare(b.calendar.weekStart, "monday")
        compare(b.quickButtons.lock, false)
        compare(b.quickButtons.shutdown, true)                         // +
        compare(b.quickButtons.reboot, false)                          // +
    }

    Component {
        id: legacyQuickButtonsComp
        Settings {
            category: "quickButtons"
            property var hidden: []
        }
    }

    function test_quick_buttons_migrates_legacy_hidden() {
        const f = tc.file + "-qb-migrate"
        const legacy = legacyQuickButtonsComp.createObject(tc, { location: f })
        legacy.hidden = ["lock", "battery"]
        wait(700)
        legacy.destroy()

        const p = createTemporaryObject(prefsComp, tc, { location: f })
        compare(p.quickButtons.lock, false)
        compare(p.quickButtons.battery, false)
        compare(p.quickButtons.wifi, true)
        compare(p.quickButtons.shutdown, false)
        compare(p.quickButtons.reboot, false)

        // Re-enabling a migrated button sticks across restart.
        p.quickButtons.lock = true
        wait(700)
        const p2 = createTemporaryObject(prefsComp, tc, { location: f })
        compare(p2.quickButtons.lock, true)
        compare(p2.quickButtons.battery, false)
    }

    function test_hidden_survives_restart_and_reset() {
        const a = createTemporaryObject(prefsComp, tc, { location: tc.file + "-hidden" })
        compare(a.behaviour.hidden, false)
        a.behaviour.hidden = true
        a.reset()
        compare(a.behaviour.hidden, true)
        wait(700)
        const b = createTemporaryObject(prefsComp, tc, { location: tc.file + "-hidden" })
        compare(b.behaviour.hidden, true)
    }

    function test_full_screen_defaults() {
        const p = createTemporaryObject(prefsComp, tc, { location: tc.file + "-fs" })
        verify(p.fullScreen.levels)
        verify(p.fullScreen.jobs)
        verify(p.fullScreen.privacy)
        verify(p.fullScreen.devices)
        verify(p.fullScreen.power)
        verify(!p.fullScreen.allNotifications)
        compare(L.toList(p.fullScreen.urgent), [])
    }

    function test_prayer_defaults_off() {
        const p = createTemporaryObject(prefsComp, tc, { location: tc.file + "-prayer" })
        compare(p.prayer.enabled, false)
        compare(p.prayer.adzan, false)
        compare(p.prayer.method, "auto")
        compare(L.toList(p.prayer.adjust).map(Number), [0, 0, 0, 0, 0])
        compare(p.prayer.lastPlace, "")
        verify(p.fullScreen.prayer)
        compare(p.weather.country, "")
    }

    function test_reset_keeps_last_place() {
        const p = createTemporaryObject(prefsComp, tc, { location: tc.file + "-prayer-reset" })
        p.prayer.enabled = true
        p.prayer.lastPlace = '{"lat":1,"lon":2,"country":"ID"}'
        p.reset()
        compare(p.prayer.enabled, false)
        compare(p.prayer.lastPlace, '{"lat":1,"lon":2,"country":"ID"}')
    }

    function test_reset_clears_the_theme() {
        const p = createTemporaryObject(prefsComp, tc, { location: tc.file + "-theme" })
        p.style.appliedTheme = "nord"
        p.style.cardColor = "#3b4252"
        p.style.background = "file:///x.png"
        p.reset()
        compare(p.style.appliedTheme, "default")
        compare(p.style.cardColor, "")
        compare(p.style.background, "")
    }

    function test_reset_keeps_calendars() {
        const p = createTemporaryObject(prefsComp, tc)
        p.calendar.icsUrls = ["https://a.example/x.ics"]
        p.shape.idleWidth = 220
        p.behaviour.openOnHover = true
        p.reset()
        compare(p.shape.idleWidth, 180)
        compare(p.behaviour.openOnHover, false)
        compare(L.toList(p.calendar.icsUrls), ["https://a.example/x.ics"])
    }
}
