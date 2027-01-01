import QtQuick
import QtCore
import QtTest
import "../qml"
import "../qml/logic.js" as L

TestCase {
    id: tc
    name: "Settings"
    when: windowShown

    property string file: StandardPaths.writableLocation(StandardPaths.TempLocation) + "/island-settings-test-" + Date.now() + ".conf"

    Component {
        id: prefsComp
        Prefs { location: tc.file }
    }
    Component {
        id: winComp
        // Tall enough that the whole Alerts page fits without scrolling.
        SettingsWindow { page: 3; visible: true; height: 1400 }
    }

    // ThemeStore without the disk.
    Component {
        id: storeComp
        QtObject {
            property var themes: [entry("default", false, { name: "Default" }),
                entry("frosted-glass", false, { name: "Frosted Glass", style: { accent: "#64d2ff", cardColor: "#4a505a", opacity: 55, translucent: true }, shape: { radius: 16 } }),
                entry("nord", false, { name: "Nord", author: "Someone", style: { accent: "#88c0d0", color: "#2e3440" } })]
            property var saves: []
            property var removed: []
            property string saveError: ""
            property string pictureError: ""
            function entry(id, own, json) {
                return { key: (own ? "own:" : "") + id, id: id, own: own, text: JSON.stringify(json), background: json.style && json.style.background || "" }
            }
            function save(name, author, look, replace) {
                const id = name.toLowerCase().replace(/ /g, "-"), key = "own:" + id
                saves = saves.concat([{ name, author, look, replace }])
                if (saves.length > 20)
                    throw new Error("saving never ends")
                if (saveError)
                    return { key: "", error: saveError, exists: false }
                if (themes.some(s => s.key === key) && !replace)
                    return { key, error: "", exists: true }
                themes = themes.filter(s => s.key !== key).concat([entry(id, true, { name, author, style: look.style, shape: look.shape })])
                return { key, error: "", exists: false }
            }
            function remove(id) {
                removed = removed.concat([id])
                themes = themes.filter(s => s.key !== "own:" + id)
                return ""
            }
            function folderUrl(id) { return "" }
            function checkPicture(url) { return pictureError }
        }
    }
    function makeThemes() {
        const { prefs, win } = make()
        prefs.reset()
        const store = createTemporaryObject(storeComp, tc)
        win.page = 1
        win.themeStore = store
        waitForRendering(win.contentItem)
        // The row lays itself out again after a new theme joins it.
        const click = id => {
            waitForRendering(win.contentItem, 200)
            mouseClick(findChild(win.contentItem, "theme-" + id))
        }
        const saved = name => L.parseTheme(store.themes.find(s => s.key === "own:" + name).text, prefs.defaults).look
        return { prefs, win, store, click, saved, picker: findChild(win.contentItem, "themePicker") }
    }

    function make() {
        const prefs = createTemporaryObject(prefsComp, tc)
        prefs.history.known = JSON.stringify([{ key: "org.telegram.desktop", name: "Telegram", icon: "", kind: "apps" }])
        prefs.history.off = []
        prefs.history.apps = true
        prefs.history.save = true
        const win = createTemporaryObject(winComp, tc, { prefs: prefs })
        waitForRendering(win.contentItem)
        return { prefs, win }
    }

    function test_app_switch_edits_off_list() {
        const { prefs, win } = make()
        const box = findChild(win.contentItem, "historyApp-org.telegram.desktop")
        verify(box.checked)
        mouseClick(box)
        compare(L.toList(prefs.history.off), ["org.telegram.desktop"])
        verify(!box.checked)
        mouseClick(box)
        compare(L.toList(prefs.history.off), [])
    }

    function test_kind_off_disables_its_apps() {
        const { prefs, win } = make()
        const box = findChild(win.contentItem, "historyApp-org.telegram.desktop")
        verify(box.enabled)
        mouseClick(findChild(win.contentItem, "historyKind-apps"))
        compare(prefs.history.apps, false)
        verify(!box.enabled)
        prefs.history.apps = true
        mouseClick(findChild(win.contentItem, "historySave"))
        compare(prefs.history.save, false)
        verify(!box.enabled)
        verify(!findChild(win.contentItem, "historyKind-apps").enabled)
    }

    function test_urgent_app_switch() {
        const { prefs, win } = make()
        prefs.fullScreen.urgent = []
        prefs.fullScreen.allNotifications = false
        const box = findChild(win.contentItem, "urgentApp-org.telegram.desktop")
        verify(!box.checked)
        mouseClick(box)
        compare(L.toList(prefs.fullScreen.urgent), ["org.telegram.desktop"])
        prefs.fullScreen.allNotifications = true
        verify(!box.enabled)
    }

    function test_lyric_source_switch() {
        const { prefs, win } = make()
        prefs.behaviour.lyricSourcesOff = []
        win.page = 2
        waitForRendering(win.contentItem)
        const box = findChild(win.contentItem, "lyricSource_qq")
        verify(box.checked)
        mouseClick(box)
        compare(L.toList(prefs.behaviour.lyricSourcesOff), ["qq"])
        prefs.behaviour.lyrics = false
        verify(!box.enabled)
        prefs.behaviour.lyrics = true
        prefs.behaviour.lyricSourcesOff = []
    }

    function test_keep_for_days() {
        const { prefs, win } = make()
        const box = findChild(win.contentItem, "historyDays")
        compare(box.currentValue, 7)
        prefs.history.days = 30
        compare(box.currentText, "30 days")
    }

    function test_search_finds_and_reveals_a_setting() {
        const { win } = make()
        const field = findChild(win.contentItem, "settingsSearch")
        mouseClick(field)
        keyClick(Qt.Key_L); keyClick(Qt.Key_O); keyClick(Qt.Key_G); keyClick(Qt.Key_I); keyClick(Qt.Key_N)
        compare(win.query, "login")
        const hit = win.results.find(r => r.label === "Start at login")
        verify(hit !== undefined)
        compare(hit.pageTitle, "General")
        const row = findChild(win.contentItem, "searchResult" + win.results.indexOf(hit))
        verify(row)
        mouseClick(row)
        compare(win.page, 10)
        compare(win.query, "")
    }

    function test_search_matches_words_in_any_order_and_page_names() {
        const { win } = make()
        win.query = "brightness volume"
        verify(win.results.some(r => r.pageTitle === "Alerts" && r.label.indexOf("Volume and brightness") === 0))
        // A page's name counts as part of each of its settings.
        win.query = "weather fahrenheit"
        verify(win.results.length > 0)
        verify(win.results.every(r => r.pageTitle === "Weather"))
    }

    function test_search_nothing_matches() {
        const { win } = make()
        win.query = "zzqx"
        compare(win.results.length, 0)
        verify(findChild(win.contentItem, "searchEmpty").visible)
        // One letter isn't a search yet.
        win.query = "a"
        compare(win.results.length, 0)
        verify(!findChild(win.contentItem, "searchEmpty").visible)
    }

    function test_search_enter_opens_first_result() {
        const { win } = make()
        const field = findChild(win.contentItem, "settingsSearch")
        mouseClick(field)
        win.query = "tour"
        verify(win.results.length > 0)
        const first = win.results[0]
        keyClick(Qt.Key_Return)
        compare(win.page, first.page)
    }

    function test_cover_tint_switch() {
        const { prefs, win } = make()
        win.page = 0
        const box = findChild(win.contentItem, "coverTint")
        verify(!box.checked)
        mouseClick(box)
        compare(prefs.style.coverTint, true)
    }

    function test_animation_length() {
        const { prefs, win } = make()
        const row = findChild(win.contentItem, "dropSlider")
        compare(row.value, 560)
        row.moved(900)
        compare(prefs.behaviour.dropMs, 900)
        compare(row.value, 900)
    }

    function test_mode_settings() {
        const { prefs, win } = make()
        win.page = 0
        const picker = findChild(win.contentItem, "modePicker")
        compare(picker.currentValue, "dark")
        prefs.style.theme = "light"
        compare(picker.currentValue, "light")
        // The tests share one settings file; start from the defaults.
        prefs.style.translucent = false
        prefs.style.opacity = -1
        const box = findChild(win.contentItem, "translucent")
        verify(!box.checked)
        // Blur only matters once the island lets something show through.
        verify(!box.enabled)
        prefs.style.opacity = 70
        verify(box.enabled)
        mouseClick(box)
        compare(prefs.style.translucent, true)
    }

    function test_glass_settings() {
        const { prefs, win } = make()
        win.page = 0
        prefs.style.glass = false
        const box = findChild(win.contentItem, "glass")
        const tint = findChild(win.contentItem, "glassTint")
        const opacity = findChild(win.contentItem, "islandOpacity")
        verify(!box.checked && !tint.visible && opacity.visible)
        mouseClick(box)
        compare(prefs.style.glass, true)
        // Glass has its own tint in place of the opacity.
        verify(tint.visible && !opacity.visible)
        prefs.style.glass = false
    }

    function test_island_colour_and_opacity() {
        const { prefs, win } = make()
        win.page = 0
        prefs.style.color = ""
        verify(findChild(win.contentItem, "islandColor0").current)
        mouseClick(findChild(win.contentItem, "islandColor3"))
        compare(prefs.style.color, "#0b1f33")
        verify(findChild(win.contentItem, "islandColor3").current)
        mouseClick(findChild(win.contentItem, "islandColor0"))
        compare(prefs.style.color, "")
        // Opacity: unset shows 100%, or the old see-through 78%.
        prefs.style.opacity = -1
        prefs.style.translucent = false
        compare(findChild(win.contentItem, "islandOpacity").value, 100)
        prefs.style.translucent = true
        compare(findChild(win.contentItem, "islandOpacity").value, 78)
        // Without KWin's blur settings passed in, the strength row stays hidden.
        compare(findChild(win.contentItem, "blurStrength").visible, false)
    }

    function test_holiday_settings() {
        const { prefs, win } = make()
        win.page = 5
        const picker = findChild(win.contentItem, "holidayCountry")
        prefs.calendar.holidays = "auto"
        compare(picker.currentValue, "auto")
        prefs.calendar.holidays = "indian"
        compare(picker.currentText, "India")
        prefs.calendar.holidays = ""
        compare(picker.currentText, "None")
        compare(findChild(win.contentItem, "observances").enabled, false)
        prefs.calendar.holidays = "usa"
        compare(findChild(win.contentItem, "observances").enabled, true)
        prefs.calendar.holidays = "auto"
    }

    function test_week_start_settings() {
        const { prefs, win } = make()
        win.page = 5
        const picker = findChild(win.contentItem, "weekStart")
        prefs.calendar.weekStart = "auto"
        compare(picker.currentValue, "auto")
        verify(picker.currentText.startsWith("Automatic ("))
        prefs.calendar.weekStart = "monday"
        compare(picker.currentValue, "monday")
        compare(picker.currentText, "Monday")
        prefs.calendar.weekStart = "sunday"
        compare(picker.currentValue, "sunday")
        compare(picker.currentText, "Sunday")
        prefs.calendar.weekStart = "saturday"
        compare(picker.currentValue, "saturday")
        compare(picker.currentText, "Saturday")
        prefs.calendar.weekStart = "auto"
    }

    function test_screen_picker() {
        const { prefs, win } = make()
        win.page = 2
        const picker = findChild(win.contentItem, "screenPicker")
        verify(picker)
        compare(picker.currentText, "Automatic")
        prefs.behaviour.screen = "GONE-1"
        compare(picker.currentValue, "GONE-1")
        compare(picker.currentText, "GONE-1 (not connected)")
        prefs.behaviour.screen = ""
        compare(picker.currentText, "Automatic")
    }

    function test_prayer_settings() {
        const { prefs, win } = make()
        win.prayerPlace = { lat: -6.18, lon: 106.63, country: "ID" }
        win.page = 7
        const on = findChild(win.contentItem, "prayerEnabled")
        verify(!on.checked)
        verify(!findChild(win.contentItem, "prayerMethod").enabled)
        verify(!findChild(win.contentItem, "prayerAdzan").enabled)
        verify(!findChild(win.contentItem, "prayerAdjust-maghrib").enabled)
        mouseClick(on)
        verify(prefs.prayer.enabled)
        verify(findChild(win.contentItem, "prayerMethod").enabled)
        verify(findChild(win.contentItem, "prayerAdzan").enabled)
        compare(findChild(win.contentItem, "prayerMethod").currentText, "Automatic (Kemenag (Indonesia))")
        findChild(win.contentItem, "prayerAdjust-maghrib").value = 2
        compare(L.toList(prefs.prayer.adjust).map(Number), [0, 0, 0, 2, 0])
        prefs.prayer.enabled = false
        prefs.prayer.adjust = [0, 0, 0, 0, 0]
    }

    function test_own_adzan_recording() {
        const { prefs, win } = make()
        win.page = 7
        prefs.prayer.enabled = true
        prefs.prayer.adzan = true
        const builtIn = findChild(win.contentItem, "adzanBuiltIn")
        compare(findChild(win.contentItem, "adzanFileName").text, "Built-in recording")
        verify(!builtIn.visible)
        prefs.prayer.adzanFile = "file:///home/me/Music/Makkah%20adhan.mp3"
        compare(findChild(win.contentItem, "adzanFileName").text, "Makkah adhan.mp3")
        verify(builtIn.visible)
        mouseClick(builtIn)
        compare(prefs.prayer.adzanFile, "")
        compare(findChild(win.contentItem, "adzanSubuhFileName").text, "Same as the others")
        prefs.prayer.adzanSubuhFile = "file:///home/me/Music/subuh.opus"
        compare(findChild(win.contentItem, "adzanSubuhFileName").text, "subuh.opus")
        mouseClick(findChild(win.contentItem, "adzanSubuhBuiltIn"))
        compare(prefs.prayer.adzanSubuhFile, "")
        prefs.prayer.enabled = false
        prefs.prayer.adzan = false
    }

    function test_themes_have_their_own_page() {
        const { win, picker } = makeThemes()
        compare(win.pages[0].label, "Look")
        compare(win.pages[1].label, "Themes")
        verify(picker.visible)
        win.page = 0
        verify(!picker.visible)
        verify(!findChild(win.contentItem, "cardColor").visible)
        verify(findChild(win.contentItem, "glass").visible)
    }

    function test_click_applies_a_theme() {
        const { prefs, store, click, picker } = makeThemes()
        compare(picker.activeKey, "default")
        click("frosted-glass")
        compare(prefs.style.accent, "#64d2ff")
        compare(prefs.style.cardColor, "#4a505a")
        compare(prefs.style.opacity, 55)
        compare(prefs.style.translucent, true)
        compare(prefs.shape.radius, 16)
        compare(prefs.style.appliedTheme, "frosted-glass")
        compare(picker.activeKey, "frosted-glass")
        compare(store.saves.length, 0)
    }

    function test_changed_look_is_kept() {
        const { prefs, store, click, saved } = makeThemes()
        prefs.style.accent = "#ff375f"
        click("nord")
        click("frosted-glass")
        compare(store.saves.length, 1)
        compare(store.saves[0].name, "My look")
        compare(saved("my-look").style.accent, "#ff375f")
        // The next one gets its own name.
        prefs.style.accent = "#30d158"
        click("nord")
        compare(saved("my-look").style.accent, "#ff375f")
        compare(saved("my-look-2").style.accent, "#30d158")
        compare(prefs.style.accent, "#88c0d0")
    }

    function test_changing_my_look_updates_it() {
        const { prefs, store, click, saved, picker } = makeThemes()
        prefs.style.accent = "#ff375f"
        click("nord")
        picker.apply("own:my-look")
        compare(prefs.style.accent, "#ff375f")
        prefs.shape.radius = 3
        click("nord")
        compare(saved("my-look").shape.radius, 3)
        verify(!store.themes.some(s => s.key === "own:my-look-2"))
    }

    // A folder that can't be read isn't listed, but is still in the way.
    function test_my_look_skips_a_hidden_folder() {
        const { prefs, store, click, saved } = makeThemes()
        const broken = { key: "own:my-look", id: "my-look", own: true, text: "{", background: "" }
        store.themes = store.themes.concat([broken])
        prefs.style.accent = "#ff375f"
        click("nord")
        compare(saved("my-look-2").style.accent, "#ff375f")
        compare(prefs.style.accent, "#88c0d0")
    }

    // The same, when that folder is the theme in use: its theme.json was broken by hand.
    function test_broken_my_look_in_use() {
        const { prefs, store, click, saved } = makeThemes()
        store.themes = store.themes.concat([{ key: "own:my-look", id: "my-look", own: true, text: "{", background: "" }])
        prefs.style.appliedTheme = "own:my-look"
        prefs.style.accent = "#ff375f"
        click("nord")
        compare(prefs.style.appliedTheme, "nord")
        compare(saved("my-look-2").style.accent, "#ff375f")
    }

    function test_old_config_look_is_kept() {
        const { prefs, click, saved } = makeThemes()
        prefs.style.opacity = -1
        prefs.style.translucent = true
        click("nord")
        compare(saved("my-look").style.opacity, 78)
        compare(prefs.style.opacity, 100)
    }

    function test_failed_save_keeps_the_look() {
        const { prefs, win, store, click } = makeThemes()
        prefs.style.accent = "#ff375f"
        store.saveError = "The disk is full."
        click("nord")
        compare(prefs.style.accent, "#ff375f")
        compare(prefs.style.appliedTheme, "default")
        const label = findChild(win.contentItem, "themeError")
        verify(label.visible)
        compare(label.text, "The disk is full.")
        store.saveError = ""
        click("nord")
        verify(!label.visible)
        compare(prefs.style.appliedTheme, "nord")
    }

    function test_ring_goes_away_after_a_change() {
        const { prefs, click, picker } = makeThemes()
        click("nord")
        prefs.shape.radius = 5
        compare(picker.activeKey, "")
    }

    function test_theme_with_the_keyboard() {
        const { prefs, win } = makeThemes()
        // Saving "My look" rebuilds the row; the focus stays where it was.
        prefs.style.accent = "#ff375f"
        findChild(win.contentItem, "theme-nord").forceActiveFocus(Qt.TabFocusReason)
        keyClick(Qt.Key_Space)
        compare(prefs.style.appliedTheme, "nord")
        verify(win.activeFocusItem !== null)
        compare(win.activeFocusItem.objectName, "theme-nord")
    }

    function test_save_as_asks_before_replacing() {
        const { prefs, store, picker } = makeThemes()
        prefs.style.accent = "#ff375f"
        picker.saveAs("Sea", "Me", false)
        compare(prefs.style.appliedTheme, "own:sea")
        compare(picker.activeKey, "own:sea")
        prefs.style.accent = "#30d158"
        picker.saveAs("Sea", "Me", false)
        verify(picker.asking)
        // Another name can lead to the same folder; what counts is the theme that would go.
        verify(picker.questionText.includes("“Sea”"))
        picker.saveAs("sea", "Me", false)
        verify(picker.questionText.includes("“Sea”"), picker.questionText)
        compare(L.parseTheme(store.themes[3].text, prefs.defaults).look.style.accent, "#ff375f")
        picker.confirm()
        compare(store.saves[store.saves.length - 1].replace, true)
        compare(L.parseTheme(store.themes[3].text, prefs.defaults).look.style.accent, "#30d158")
    }

    function test_deleting_a_theme_drops_its_picture() {
        const { prefs, store, picker } = makeThemes()
        store.themes = store.themes.concat([store.entry("sea", true, { name: "Sea", style: { accent: "#ff375f", background: "file:///own/sea/background.png" } })])
        picker.apply("own:sea")
        compare(prefs.style.background, "file:///own/sea/background.png")
        // Its picture has been replaced since, which changes only the version in the address.
        prefs.style.background = "file:///own/sea/background.png?v=1"
        picker.askRemove("own:sea")
        compare(store.removed.length, 0)
        picker.confirm()
        compare(store.removed, ["sea"])
        compare(prefs.style.background, "")
        compare(prefs.style.accent, "#ff375f")
    }

    function test_colour_rows() {
        const { prefs, win } = makeThemes()
        const row = findChild(win.contentItem, "cardColor"), auto = findChild(row, "automatic")
        verify(!auto.visible)
        row.picked("#3b4252")
        compare(prefs.style.cardColor, "#3b4252")
        compare(row.value, "#3b4252")
        verify(auto.visible)
        mouseClick(auto)
        compare(prefs.style.cardColor, "")
    }

    function test_picture_row() {
        const { prefs, win, store } = makeThemes()
        const row = findChild(win.contentItem, "backgroundPicture"), error = findChild(win.contentItem, "pictureError")
        store.pictureError = "The picture is larger than 2 MB."
        row.choose("file:///big.png")
        compare(prefs.style.background, "")
        compare(error.text, "The picture is larger than 2 MB.")
        verify(error.visible)
        store.pictureError = ""
        row.choose("file:///ok.png")
        compare(prefs.style.background, "file:///ok.png")
        verify(!error.visible)
        mouseClick(findChild(row, "removePicture"))
        compare(prefs.style.background, "")
    }

    function test_themes_hidden_without_a_store() {
        const { win } = make()
        win.page = 1
        verify(!findChild(win.contentItem, "themePicker").visible)
    }
}
