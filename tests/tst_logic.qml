import QtQuick
import QtTest
import "../qml/logic.js" as L

TestCase {
    name: "logic"

    function test_netCheck() {
        compare(L.netCheck(0, false), { fails: 1, alert: "" })
        compare(L.netCheck(1, false), { fails: 2, alert: "down" })
        compare(L.netCheck(2, false), { fails: 3, alert: "" })
        compare(L.netCheck(3, true), { fails: 0, alert: "up" })
        compare(L.netCheck(1, true), { fails: 0, alert: "" })
    }

    function test_privateOutput() {
        verify(L.privateOutput("bluez_output.AA_BB.1", "headset-output", ""))
        verify(L.privateOutput("alsa_output.pci-0000_03_00.6.HiFi__Headphones__sink", "[Out] Headphones", ""))
        verify(L.privateOutput("alsa_output.pci.analog-stereo", "analog-output-headphones", ""))
        verify(L.privateOutput("alsa_output.usb-Logitech", "analog-output", "headset"))
        verify(!L.privateOutput("alsa_output.pci-0000_03_00.6.HiFi__Speaker__sink", "[Out] Speaker", ""))
        verify(!L.privateOutput("alsa_output.pci.hdmi-stereo", "hdmi-output-0", ""))
    }

    function test_eventReminder() {
        const now = Date.parse("2026-12-11T09:00:00")
        const ev = (title, at, extra) => Object.assign({ title: title, start: new Date(Date.parse(at)), allDay: false, link: "" }, extra || {})
        const list = [ev("Holiday", "2026-12-11T09:02:00", { allDay: true }), ev("Standup", "2026-12-11T09:04:30", { link: "https://meet.google.com/x" }), ev("Lunch", "2026-12-11T12:00:00")]
        const r = L.eventReminder(list, now, [])
        compare(r.title, "Standup")
        compare(r.minutes, 5)
        compare(r.link, "https://meet.google.com/x")
        compare(L.eventReminder(list, now, [r.id]), null)
        compare(L.eventReminder([ev("Started", "2026-12-11T08:59:00")], now, []), null)
    }

    function test_quakes() {
        compare(L.quakePlace("Pusat gempa berada di darat 15 km Utara Tanggamus"), "Tanggamus")
        compare(L.quakePlace("Pusat gempa berada di laut 19 km barat laut Lombok Barat"), "Lombok Barat")
        compare(L.quakePlace("Somewhere"), "Somewhere")
        verify(Math.abs(L.distanceKm(-6.2, 106.8, -6.2, 107.8) - 110) < 2)
        const now = Date.parse("2026-12-10T12:00:00Z")
        const q = (at, coords, m) => ({ DateTime: at, Coordinates: coords, Magnitude: m, Wilayah: "Pusat gempa berada di laut 40 km BaratDaya Lebak" })
        const list = [q("2026-12-10T11:50:00+00:00", "-6.6,106.2", "4.1"),   // ~80 km from Tangerang
                      q("2026-12-10T11:55:00+00:00", "-8.5,116.0", "3.6"),   // Lombok, too far for M3.6
                      q("2026-12-10T10:00:00+00:00", "-6.3,106.6", "5.0")]   // too old
        const near = L.nearbyQuakes(list, -6.18, 106.63, now, [])
        compare(near.length, 1)
        compare(near[0].magnitude, 4.1)
        compare(L.nearbyQuakes(list, -6.18, 106.63, now, [near[0].id]).length, 0)
    }

    function test_levelCheck() {
        compare(L.levelCheck(95, false, 95, 85), { warned: true, alert: true })
        compare(L.levelCheck(90, true, 95, 85), { warned: true, alert: false })
        compare(L.levelCheck(80, true, 95, 85), { warned: false, alert: false })
    }

    function test_diskCheck() {
        compare(L.diskCheck(89, false), { warned: false, alert: false })
        compare(L.diskCheck(90, false), { warned: true, alert: true })
        compare(L.diskCheck(92, true), { warned: true, alert: false })
        compare(L.diskCheck(87, true), { warned: true, alert: false })
        compare(L.diskCheck(84, true), { warned: false, alert: false })
    }

    function test_links() {
        compare(L.parseLinks("not json"), [])
        compare(L.parseLinks('[{"name":"A","url":"https://a.com"},{"name":"no url"}]').length, 1)
        compare(L.linkUrl("example.com", "file:///home/a"), "https://example.com")
        compare(L.linkUrl("http://x.com/p", "file:///home/a"), "http://x.com/p")
        compare(L.linkUrl("~/Documents", "file:///home/a"), "file:///home/a/Documents")
        compare(L.linkUrl("/srv/data", "file:///home/a"), "file:///srv/data")
        compare(L.linkName("https://www.youtube.com/watch?v=1"), "youtube.com")
        compare(L.linkName("file:///home/a/My%20Reports/"), "My Reports")
    }

    function test_colors() {
        compare(L.pushColor(["#111111", "#222222"], "#222222"), ["#222222", "#111111"])
        compare(L.pushColor(["#1", "#2", "#3"], "#4", 3), ["#4", "#1", "#2"])
        const f = L.colorFormats("#ff375f")
        compare(f.hex, "#FF375F")
        compare(f.rgb, "rgb(255, 55, 95)")
        compare(f.hsl, "hsl(348, 100%, 61%)")
        compare(L.colorFormats("#808080").hsl, "hsl(0, 0%, 50%)")
    }

    function test_next_loop() {
        compare(L.nextLoop(L.Loop.None), L.Loop.Playlist)
        compare(L.nextLoop(L.Loop.Playlist), L.Loop.Track)
        compare(L.nextLoop(L.Loop.Track), L.Loop.None)
    }

    function test_pick_empty() { compare(L.pickPlayer([], 0), -1) }

    function test_pick_ignores_stopped_and_untitled() {
        compare(L.pickPlayer([
            { status: L.Status.Stopped, title: "dead", playingSinceMs: 9, pausedSinceMs: 0 },
            { status: L.Status.Playing, title: "", playingSinceMs: 8, pausedSinceMs: 0 },
            { status: L.Status.Playing, title: "Evaluasi", playingSinceMs: 1, pausedSinceMs: 0 }], 10), 2)
    }

    function test_pick_most_recent_playing() {
        compare(L.pickPlayer([
            { status: L.Status.Playing, title: "a", playingSinceMs: 100, pausedSinceMs: 0 },
            { status: L.Status.Playing, title: "b", playingSinceMs: 200, pausedSinceMs: 0 }], 300), 1)
    }

    function test_pick_playing_beats_paused() {
        compare(L.pickPlayer([
            { status: L.Status.Paused, title: "a", playingSinceMs: 0, pausedSinceMs: 500 },
            { status: L.Status.Playing, title: "b", playingSinceMs: 100, pausedSinceMs: 0 }], 600), 1)
    }

    function test_pick_paused_within_timeout() {
        compare(L.pickPlayer([{ status: L.Status.Paused, title: "a", playingSinceMs: 0, pausedSinceMs: 1000 }], 1000 + 299999), 0)
    }

    function test_pick_paused_past_timeout() {
        compare(L.pickPlayer([{ status: L.Status.Paused, title: "a", playingSinceMs: 0, pausedSinceMs: 1000 }], 1000 + 300000), -1)
    }

    function test_island_state() {
        compare(L.islandState(false, true, true), "open")
        compare(L.islandState(false, true, false), "idle")
        compare(L.islandState(true, false, false), "compact")
        compare(L.islandState(true, true, false), "peek")
        compare(L.islandState(true, true, true), "open")
        compare(L.islandState(true, true, false, true), "alert")
        compare(L.islandState(false, false, true, true), "open")
        compare(L.islandState(true, true, false, true, true), "menu")
        compare(L.islandState(true, true, true, false, true), "open")
        compare(L.islandState(true, true, false, true, true, true), "tour")
    }

    function test_alert_size() {
        compare(L.alertSize("volume", 32, 12), { w: 300, h: 32, r: 12 })
        compare(L.alertSize("notification", 32, 12), { w: 400, h: 64, r: 22 })
        compare(L.alertSize("notification", 32, 12, { buttons: [{ key: "a", label: "A" }] }), { w: 400, h: 100, r: 24 })
        compare(L.alertSize("notification", 32, 12, { buttons: [] }), { w: 400, h: 64, r: 22 })
        compare(L.alertSize("job", 32, 12), { w: 400, h: 64, r: 22 })
        compare(L.alertSize("device", 32, 12), { w: 330, h: 72, r: 24 })
    }

    function test_glance_event_carries_link() {
        const now = new Date(2026, 9, 23, 16, 30)
        const g = L.idleGlance({ now: now, show: { events: true }, battery: -1,
            event: { title: "Sync", start: new Date(2026, 9, 23, 16, 33), end: new Date(2026, 9, 23, 17, 0), allDay: false, link: "https://meet.google.com/x" } })
        compare(g.link, "https://meet.google.com/x")
    }

    function test_recording_apps() {
        const streams = [
            { client: { name: "Discord" }, properties: {}, virtualStream: false },
            { client: { name: "dynamic-island" }, properties: {}, virtualStream: false },
            { client: null, properties: { "application.name": "OBS" }, virtualStream: false },
            { client: { name: "plasmashell" }, properties: {}, virtualStream: false },
            { client: { name: "Discord" }, properties: {}, virtualStream: false },
            { client: { name: "Peak" }, properties: {}, virtualStream: true },
            { client: { name: "WEBRTC VoiceEngine" }, properties: { "application.process.binary": "Vesktop" }, virtualStream: false },
            { client: { name: "WEBRTC VoiceEngine", properties: { "application.process.binary": "Signal" } }, properties: {}, virtualStream: false }
        ]
        compare(L.recordingApps(streams), ["Discord", "OBS", "Vesktop", "Signal"])
    }

    function test_privacy_text() {
        compare(L.privacyText(["Discord"], []), "Microphone: Discord")
        compare(L.privacyText(["Discord", "OBS"], ["brave"]), "Microphone: Discord, OBS · Camera: brave")
        compare(L.privacyText([], []), "")
    }

    function test_format_time() {
        compare(L.formatTime(92000000), "1:32")
        compare(L.formatTime(241000000), "4:01")
        compare(L.formatTime(3725000000), "1:02:05")
        compare(L.formatTime(-5), "0:00")
        compare(L.formatTime(NaN), "0:00")
    }

    function test_month_grid_oct_2026() {
        const g = L.monthGrid(2026, 9)
        compare(g.length, 35)
        compare([g[0].y, g[0].m, g[0].d, g[0].inMonth], [2026, 8, 27, false])
        compare([g[4].m, g[4].d, g[4].inMonth], [9, 1, true])
    }

    function test_month_grid_feb_2026() {
        const g = L.monthGrid(2026, 1)
        compare([g[0].m, g[0].d, g[0].inMonth], [1, 1, true])
        compare(g.length, 28)
        compare([g[27].m, g[27].d], [1, 28])
    }

    function test_month_grid_6_rows() {
        const g = L.monthGrid(2026, 7)
        compare([g[0].m, g[0].d], [6, 26])
        compare([g[41].m, g[41].d, g[41].inMonth], [8, 5, false])
    }

    function test_pick_screen() {
      compare(L.pickScreen(["eDP-1", "DP-1"], ""), "eDP-1")
      compare(L.pickScreen(["eDP-1", "DP-1"], "DP-1"), "DP-1")
      compare(L.pickScreen(["eDP-1"], "DP-1"), "eDP-1")
      compare(L.pickScreen([], "DP-1"), "")
    }

    function test_week_start() {
      compare(L.weekStartDay("auto", 1), 1)
      compare(L.weekStartDay("auto", 7), 0)
      compare(L.weekStartDay("auto", 6), 6)
      compare(L.weekStartDay("auto", 5), 5)
      compare(L.weekStartDay("auto", undefined), 0)
      compare(L.weekStartDay("monday", 7), 1)
      compare(L.weekStartDay("sunday", 1), 0)
      compare(L.weekStartDay("saturday", 1), 6)
      compare(L.weekStartDay("invalid", 1), 1)

      compare(L.weekStartLabel(0), "Sunday")
      compare(L.weekStartLabel(1), "Monday")
      compare(L.weekStartLabel(5), "Friday")
      compare(L.weekStartLabel(6), "Saturday")

      compare(L.weekdayHeaders(0), ["S", "M", "T", "W", "T", "F", "S"])
      compare(L.weekdayHeaders(1), ["M", "T", "W", "T", "F", "S", "S"])
      compare(L.weekdayHeaders(6), ["S", "S", "M", "T", "W", "T", "F"])

      // Oct 2026 (Oct 1 is Thursday) starting Monday.
      const oct = L.monthGrid(2026, 9, 1)
      compare(oct.length, 35)
      compare([oct[0].y, oct[0].m, oct[0].d, oct[0].inMonth], [2026, 8, 28, false])
      compare([oct[3].m, oct[3].d, oct[3].inMonth], [9, 1, true])
      compare([oct[34].m, oct[34].d, oct[34].inMonth], [10, 1, false])

      // Feb 2026 (Feb 1 is Sunday) starting Monday needs 5 rows.
      const feb = L.monthGrid(2026, 1, 1)
      compare(feb.length, 35)
      compare([feb[0].m, feb[0].d, feb[0].inMonth], [0, 26, false])
      compare([feb[6].m, feb[6].d, feb[6].inMonth], [1, 1, true])
      compare([feb[34].m, feb[34].d, feb[34].inMonth], [2, 1, false])

      // Aug 2026 (Aug 1 is Saturday) starting Saturday shrinks from 6 rows to 5.
      const aug = L.monthGrid(2026, 7, 6)
      compare(aug.length, 35)
      compare([aug[0].m, aug[0].d, aug[0].inMonth], [7, 1, true])
      compare([aug[30].m, aug[30].d, aug[30].inMonth], [7, 31, true])
      compare([aug[34].m, aug[34].d, aug[34].inMonth], [8, 4, false])
    }

    function test_event_label() {
        const now = new Date(2026, 9, 23, 14, 0)
        const ev = (a, b, allDay) => ({ start: a, end: b, allDay: allDay })
        const d = (day, h, m) => new Date(2026, 9, day, h || 0, m || 0)
        compare(L.eventWhen(ev(d(23, 15), d(23, 15, 45), false)), "15:00")
        compare(L.eventDetail(ev(d(23, 15), d(23, 15, 45), false), now), "Today · 45 min")
        compare(L.eventDetail(ev(d(23, 17, 30), d(23, 19), false), now), "Today · 1 h 30 min")
        compare(L.eventDetail(ev(d(24, 9), d(24, 10), false), now), "Tomorrow · 1 h")
        compare(L.eventWhen(ev(d(23), d(24), true)), "All day")
        compare(L.eventDetail(ev(d(23), d(24), true), now), "Today")
        compare(L.eventDetail(ev(d(24), d(25), true), now), "Tomorrow")
        // Days further off are named, not called tomorrow.
        compare(L.eventDetail(ev(d(27, 9), d(27, 10), false), now), L.dayName(d(27), now) + " · 1 h")
        compare(L.dayName(d(22), now), "Yesterday")
        compare(L.eventDetail(ev(d(27, 9), d(27, 10, 30), false), now, true), "1 h 30 min")
        compare(L.eventDetail(ev(d(27), d(28), true), now, true), "All day")
        compare(L.dayName(new Date(2026, 9, 30), now), "Fri 30 Oct")
    }

    function test_countdown_text_rounds_up() {
        compare(L.countdownText(300000), "5:00")
        compare(L.countdownText(298990), "4:59")
        compare(L.countdownText(500), "0:01")
        compare(L.countdownText(0), "0:00")
    }

    function test_wheel_steps() {
        let r = L.wheelSteps(0, 30)
        compare(r.steps, 0)
        r = L.wheelSteps(r.accum, 100)
        compare(r.steps, 1)
        compare(r.accum, 10)
        r = L.wheelSteps(0, -240)
        compare(r.steps, -2)
        r = L.wheelSteps(0, 0)
        compare(r.steps, 0)
    }

    function test_activities() {
        compare(L.activities(false, false), [])
        compare(L.activities(true, false), ["music"])
        compare(L.activities(false, true), ["timer"])
        compare(L.activities(true, true), ["music", "timer"])
        compare(L.activities(true, true, true), ["music", "timer", "jobs"])
        compare(L.activities(false, false, true), ["jobs"])
    }

    function test_pick_paused_custom_timeout() {
        const e = [{ status: L.Status.Paused, title: "a", playingSinceMs: 0, pausedSinceMs: 1000 }]
        compare(L.pickPlayer(e, 1000 + 59999, 60000), 0)
        compare(L.pickPlayer(e, 1000 + 60000, 60000), -1)
    }

    function test_calendar_label_hides_secret() {
        compare(L.calendarLabel("https://calendar.google.com/calendar/ical/someone%40gmail.com/private-abc123/basic.ics"), "someone@gmail.com")
        compare(L.calendarLabel("https://example.com/cal.ics"), "example.com")
        compare(L.calendarLabel("not a link"), "Calendar")
    }

    function test_to_list() {
        compare(L.toList(undefined), [])
        compare(L.toList(""), [])
        compare(L.toList("a"), ["a"])
        compare(L.toList(["a", "b"]), ["a", "b"])
    }

    function test_idle_glance_order() {
        const now = new Date(2026, 9, 23, 16, 35)
        const all = { events: true, battery: true, time: true, weather: true }
        const soon = { title: "Gym", start: new Date(2026, 9, 23, 17, 0), end: new Date(2026, 9, 23, 18, 0), allDay: false }
        const base = { now: now, show: all, event: null, battery: 80, charging: false, temperature: 32 }
        const g = (over) => L.idleGlance(Object.assign({}, base, over))

        compare(g({ event: soon }).kind, "event")
        compare(g({ event: soon }).detail, "in 25 min")
        compare(g({ event: Object.assign({}, soon, { start: new Date(2026, 9, 23, 16, 30) }) }).detail, "now")
        // Too far away, all-day, or switched off: fall through.
        compare(g({ event: Object.assign({}, soon, { start: new Date(2026, 9, 23, 17, 6) }) }).kind, "clock")
        compare(g({ event: Object.assign({}, soon, { allDay: true }) }).kind, "clock")
        compare(g({ event: soon, show: Object.assign({}, all, { events: false }) }).kind, "clock")

        compare(g({ battery: 12 }).kind, "batteryLow")
        compare(g({ battery: 12, charging: true }).kind, "clock")
        compare(g({ event: soon, battery: 12 }).kind, "event")

        // A Bluetooth device running low comes after the laptop's battery, before tasks.
        const buds = [{ name: "Noise Earbuds", battery: 12, icon: "audio-headset" }]
        compare(g({ devices: buds }).kind, "deviceLow")
        compare(g({ devices: buds }).title, "Noise Earbuds")
        compare(g({ devices: buds }).detail, "12%")
        compare(g({ devices: buds, battery: 12 }).kind, "batteryLow")
        compare(g({ devices: buds, todo: { id: "t", text: "x" } }).kind, "deviceLow")
        compare(g({ devices: [{ name: "Mouse", battery: 40 }] }).kind, "clock")

        // The next task comes after events and low battery, before the clock.
        const task = { id: "t1", text: "Send invoice", done: false }
        compare(g({ todo: task }).kind, "todo")
        compare(g({ todo: task }).title, "Send invoice")
        compare(g({ todo: task }).id, "t1")
        compare(g({ todo: task, event: soon }).kind, "event")
        compare(g({ todo: task, battery: 12 }).kind, "batteryLow")
        compare(g({ todo: task, show: Object.assign({}, all, { todo: false }) }).kind, "clock")
        compare(g({ todo: null }).kind, "clock")

        const clock = g({})
        compare(clock.time, "16:35")
        compare(clock.showTime, true)
        compare(clock.showWeather, true)
        compare(clock.showBattery, true)
        compare(g({ temperature: NaN }).showWeather, false)
        compare(g({ battery: -1 }).showBattery, false)
        compare(clock.updates, 0)
        compare(g({ updates: 7 }).updates, 0)
        compare(g({ updates: 7, show: Object.assign({}, all, { updates: true }) }).updates, 7)
        compare(g({ updates: -1, show: Object.assign({}, all, { updates: true }) }).updates, 0)
        compare(g({ show: { events: true, battery: true, time: false, weather: false } }).kind, "clock")
        compare(g({ show: { events: true, battery: false, time: false, weather: false } }).kind, "none")

        // Date is off by default; when enabled it passes the Date through and keeps the clock glance active on its own.
        compare(clock.showDate, false)
        compare(clock.date, null)
        const withDate = g({ show: Object.assign({}, all, { date: true }) })
        compare(withDate.showDate, true)
        compare(withDate.date.getTime(), now.getTime())
        compare(g({ show: { events: true, battery: false, time: false, date: true, weather: false } }).kind, "clock")
    }   

    function test_device_label() {
        compare(L.deviceLabel("Ryzen HD Audio Controller Speaker", "Speaker"), "Speaker")
        compare(L.deviceLabel("Galaxy Buds2", "Headset"), "Galaxy Buds2")
        compare(L.deviceLabel("USB Mic", ""), "USB Mic")
    }

    function test_ago() {
        const now = new Date(2026, 9, 23, 16, 52).getTime()
        compare(L.ago(now - 20000, now), "now")
        compare(L.ago(now - 9 * 60000, now), "9 min")
        compare(L.ago(now - 2 * 3600000, now), "2 h")
        compare(L.ago(new Date(2026, 9, 22, 23, 0).getTime(), now), "Yesterday")
        compare(L.ago(new Date(2026, 9, 20, 9, 0).getTime(), now), "20 Oct")
    }

    function test_note_when() {
        const now = new Date(2026, 9, 23, 16, 52).getTime()
        compare(L.noteWhen(new Date(2026, 9, 23, 9, 5).getTime(), now), "Today 09:05")
        compare(L.noteWhen(new Date(2026, 9, 22, 9, 5).getTime(), now), "Yesterday")
        compare(L.noteWhen(new Date(2026, 9, 20, 9, 5).getTime(), now), "20 Oct")
    }

    function test_clip_meta() {
        const now = 10000000
        compare(L.clipMeta({ kind: "text", text: "hello", time: now }, now), "Text · 5 characters · just now")
        compare(L.clipMeta({ kind: "link", text: "https://x.y", time: now - 9 * 60000 }, now), "Link · 9 min ago")
        compare(L.clipMeta({ kind: "image", width: 1920, height: 1080, time: now - 3600000 }, now), "Image · 1920 × 1080 · 1 h ago")
    }

    function test_clip_rows() {
        const items = [
            { id: "1", kind: "text", text: "Hello there", pinned: false },
            { id: "2", kind: "link", text: "https://a.b", pinned: true },
            { id: "3", kind: "image", pinned: false }
        ]
        compare(L.clipRows(items, "", "all").map(r => r.header || r.id), ["Pinned", "2", "Recent", "1", "3"])
        compare(L.clipRows(items, "", "image").map(r => r.header || r.id), ["Recent", "3"])
        compare(L.clipRows(items, "HELLO", "all").map(r => r.header || r.id), ["Recent", "1"])
        compare(L.clipRows([], "", "all").length, 0)
    }

    function test_job_merge() {
        const a = L.jobMerge({}, { title: "Downloading", percent: 140 }, 1000)
        compare(a.startMs, 1000)
        compare(a.percent, 100)
        const b = L.jobMerge(a, { speed: 5 }, 3000)
        compare(b.title, "Downloading")
        compare(b.startMs, 1000)
        compare(b.speed, 5)
        compare(a.speed, undefined)
    }

    function test_job_name() {
        compare(L.jobName({ descriptionValue2: "/home/alnyz/Downloads/ubuntu-26.04.1-desktop-amd64.iso" }), "ubuntu-26.04.1-desktop-amd64.iso")
        compare(L.jobName({ descriptionValue1: "https://x.org/a/b.zip?t=1" }), "b.zip")
        compare(L.jobName({ title: "Copying" }), "Copying")
        compare(L.jobName({}), "File")
        compare(L.jobName({ title: "Extracting Files", descriptionValue1: "/home/alnyz/test-extract-3gb.zip", descriptionValue2: "/home/alnyz" }), "test-extract-3gb.zip")
        compare(L.jobName({ descriptionValue2: "/home/alnyz/Downloads/50% off.pdf" }), "50% off.pdf")
        compare(L.jobName({ descriptionValue2: "/home/alnyz/Music/Track #1.flac" }), "Track #1.flac")
        compare(L.jobName({ descriptionValue1: "https://x.org/a%20b.zip#top" }), "a b.zip")
        compare(L.jobName({ descriptionValue1: "https://x.org/100%.zip" }), "100%.zip")
    }

    function test_job_verb() {
        compare(L.jobVerb({ title: "Copying", destUrl: "file:///run/media/alnyz/Backup" }), "Copying to Backup")
        compare(L.jobVerb({ title: "Extracting Files" }), "Extracting Files")
    }

    function test_job_time_left() {
        compare(L.jobTimeLeft({ totalBytes: 100e6, processedBytes: 64e6, speed: 1e6 }), "36 s")
        compare(L.jobTimeLeft({ totalBytes: 100e6, processedBytes: 64e6, speed: 0 }), "")
        compare(L.jobTimeLeft({ processedBytes: 64e6, speed: 1e6 }), "")
        compare(L.jobTimeLeft({ totalBytes: 6.5e9, processedBytes: 0, speed: 11e6 }), "10 min")
        compare(L.jobTimeLeft({ totalBytes: 4e9, processedBytes: 0, speed: 1e6 }), "1 h 7 min")
    }

    function test_jobs_summary() {
        const a = { startMs: 0, totalBytes: 6.5e9, processedBytes: 2.7e9, percent: 42 }
        const b = { startMs: 0, totalBytes: 14.2e9, processedBytes: 9.1e9, percent: 64 }
        const young = { startMs: 9000, percent: 10 }
        const one = L.jobsSummary({ x: a, y: young }, 10000)
        compare(one.count, 1)
        compare(one.shown[0], a)
        compare(L.jobsSummary({ x: a, y: b }, 10000).percent, 57)
        compare(L.jobsSummary({ x: a, y: { startMs: 0, percent: 50 } }, 10000).percent, 46)
        const none = L.jobsSummary({}, 10000)
        compare(none.count, 0)
        compare(none.percent, 0)
        compare(none.shown, [])
    }

    function test_job_titles() {
        compare(L.jobDoneTitle({ title: "Downloading" }), "Downloaded")
        compare(L.jobDoneTitle({ title: "Copying" }), "Copied")
        compare(L.jobDoneTitle({ title: "Moving" }), "Moved")
        compare(L.jobDoneTitle({ title: "Extracting Files" }), "Extracted")
        compare(L.jobDoneTitle({ title: "Deleting" }), "Deleting")
        compare(L.jobFailTitle({ title: "Downloading" }), "Download failed")
        compare(L.jobFailTitle({ title: "Copying" }), "Copy failed")
        compare(L.jobFailTitle({ title: "Moving" }), "Move failed")
        compare(L.jobFailTitle({ title: "Extracting Files" }), "Extraction failed")
        compare(L.jobFailTitle({ title: "Deleting" }), "Deleting failed")
    }

    function test_format_size() {
        compare(L.formatSize(2.7e9), "2.7 GB")
        compare(L.formatSize(14.2e9), "14.2 GB")
        compare(L.formatSize(40.4e6), "40 MB")
        compare(L.formatSize(300e3), "300 KB")
        compare(L.formatSize(0), "0 KB")
    }

    readonly property var notif: o => Object.assign({ app: "Telegram", desktopEntry: "org.telegram.desktop", icon: "telegram", title: "Rina", body: "hi", replaces: 0 }, o)
    readonly property var allOn: ({ save: true, system: true, apps: true, others: true, off: [] })

    function test_notif_kind() {
        compare(L.notifKind(notif()), "apps")
        compare(L.notifKind(notif({ desktopEntry: "org.kde.kdeconnect.daemon" })), "system")
        compare(L.notifKind(notif({ desktopEntry: "" })), "others")
    }

    function test_notif_key() {
        compare(L.notifKey(notif()), "org.telegram.desktop")
        compare(L.notifKey(notif({ desktopEntry: "", app: "foo" })), "app:foo")
        verify(L.notifKey(notif({ desktopEntry: "", app: "foo" })) !== L.notifKey(notif({ desktopEntry: "", app: "bar" })))
    }

    function test_history_allowed() {
        verify(L.historyAllowed(notif(), allOn))
        verify(!L.historyAllowed(notif(), Object.assign({}, allOn, { save: false })))
        verify(!L.historyAllowed(notif(), Object.assign({}, allOn, { apps: false })))
        verify(!L.historyAllowed(notif(), Object.assign({}, allOn, { off: ["org.telegram.desktop"] })))
        verify(!L.historyAllowed(notif({ desktopEntry: "" }), Object.assign({}, allOn, { others: false })))
    }

    function test_history_add() {
        const one = L.historyAdd([], notif(), 1000, 7)
        compare(one.length, 1)
        compare(one[0].origin, "")
        compare(L.historyAdd([], notif({ origin: "web.whatsapp.com" }), 1000, 7)[0].origin, "web.whatsapp.com")
        compare(one[0].key, "org.telegram.desktop")
        compare(one[0].time, 1000)
        compare(one[0].seen, false)
        const two = L.historyAdd(one, notif({ title: "Budi" }), 2000, 7)
        compare(two.length, 2)
        compare(two[0].title, "Budi")
    }

    function test_history_ids_unique_at_cap() {
        let items = []
        for (let i = 0; i < L.HISTORY_MAX; i++)
            items.push({ id: "old-" + i, key: "k", time: 1000, seen: false })
        items = L.historyAdd(items, notif({ title: "a" }), 2000, 7)
        items = L.historyAdd(items, notif({ title: "b" }), 2000, 7)
        verify(items[0].id !== items[1].id)
    }

    function test_history_add_replace() {
        let items = L.historyAdd([], notif({ body: "a" }), 1000, 7)
        items = L.historyAdd(items, notif({ body: "b" }), 2000, 7)
        items = L.historyAdd(items, notif({ replaces: 5, body: "edited" }), 3000, 7)
        compare(items.length, 2)
        compare(items[0].body, "edited")
        compare(items[0].time, 3000)
        compare(items[1].body, "a")
        const fresh = L.historyAdd([], notif({ replaces: 5 }), 1000, 7)
        compare(fresh.length, 1)
    }

    function test_history_prune() {
        const day = 86400000
        const now = 100 * day
        const rows = [{ id: "a", time: now - 6 * day }, { id: "b", time: now - 8 * day }]
        compare(L.historyPrune(rows, now, 7).map(r => r.id), ["a"])
        const many = []
        for (let i = 0; i < 205; i++)
            many.push({ id: "r" + i, time: now - i })
        const kept = L.historyPrune(many, now, 7)
        compare(kept.length, 200)
        compare(kept[0].id, "r0")
    }

    function test_new_count() {
        const rows = [{ time: 4000, seen: false }, { time: 3000, seen: true }, { time: 1000, seen: false }]
        compare(L.newCount(rows, 2000), 1)
        verify(L.isNewItem(rows[0], 2000))
        verify(!L.isNewItem(rows[1], 2000))
    }

    function test_history_groups() {
        let items = L.historyAdd([], notif(), 1000, 7)
        items = L.historyAdd(items, notif({ app: "Discord", desktopEntry: "discord" }), 2000, 7)
        items = L.historyAdd(items, notif(), 3000, 7)
        const groups = L.historyGroups(items)
        compare(groups.map(g => g.app), ["Telegram", "Discord"])
        compare(groups[0].rows.map(r => r.time), [3000, 1000])
        compare(groups[0].icon, "telegram")
    }

    function test_time_ago() {
        const now = new Date(2026, 9, 25, 15, 42).getTime()
        compare(L.ago(now - 30000, now), "now")
        compare(L.ago(now - 3 * 60000, now), "3 min")
        compare(L.ago(now - 2 * 3600000, now), "2 h")
        compare(L.ago(new Date(2026, 9, 24, 23, 0).getTime(), now), "Yesterday")
        compare(L.ago(new Date(2026, 9, 23, 9, 0).getTime(), now), "23 Oct")
    }

    function test_parse_known_apps() {
        compare(L.parseKnownApps("not json"), [])
        compare(L.parseKnownApps('[{"key":"discord","name":"Discord"},{"name":"no key"}]').length, 1)
    }

    function test_remember_app() {
        const apps = L.rememberApp([], notif())
        compare(apps, [{ key: "org.telegram.desktop", name: "Telegram", icon: "telegram", kind: "apps" }])
        compare(L.rememberApp(apps, notif()).length, 1)
        verify(L.rememberApp(apps, notif({ desktopEntry: "" })) === apps)
    }

    function test_full_screen_allowed() {
        const f = { levels: true, jobs: true, privacy: false, devices: true, power: false, allNotifications: false, urgent: ["org.telegram.desktop", "app:Steam"] }
        verify(L.fullScreenAllowed({ kind: "volume" }, f))
        verify(L.fullScreenAllowed({ kind: "brightness" }, f))
        verify(L.fullScreenAllowed({ kind: "capslock" }, f))
        verify(L.fullScreenAllowed({ kind: "numlock" }, f))
        verify(!L.fullScreenAllowed({ kind: "privacy" }, f))
        verify(!L.fullScreenAllowed({ kind: "power" }, f))
        verify(L.fullScreenAllowed({ kind: "color" }, f))
        verify(L.fullScreenAllowed({ kind: "notification", desktopEntry: "org.telegram.desktop", app: "Telegram", urgency: 1 }, f))
        verify(L.fullScreenAllowed({ kind: "notification", desktopEntry: "", app: "Steam", urgency: 1 }, f))
        verify(!L.fullScreenAllowed({ kind: "notification", desktopEntry: "discord", app: "Discord", urgency: 1 }, f))
        verify(L.fullScreenAllowed({ kind: "notification", desktopEntry: "discord", app: "Discord", urgency: 2 }, f))
        verify(L.fullScreenAllowed({ kind: "notification", desktopEntry: "discord", app: "Discord" }, Object.assign({}, f, { allNotifications: true })))
    }

    function test_new_apps() {
        compare(L.newApps([], ["Zoom"]), ["Zoom"])
        compare(L.newApps(["Zoom"], ["Zoom", "OBS"]), ["OBS"])
        compare(L.newApps(["Zoom", "OBS"], ["Zoom"]), [])
        compare(L.newApps(["Zoom"], ["Zoom"]), [])
    }

    function test_privacy_alert_size() {
        compare(L.alertSize("privacy", 32, 12), { w: 330, h: 32, r: 12 })
    }

    // WCAG contrast ratio, for checking the theme stays readable.
    function contrast(a, b) {
        const lum = c => {
            const ch = v => v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4)
            const q = Qt.color(c)
            return 0.2126 * ch(q.r) + 0.7152 * ch(q.g) + 0.0722 * ch(q.b)
        }
        const x = lum(a), y = lum(b)
        return (Math.max(x, y) + 0.05) / (Math.min(x, y) + 0.05)
    }

    function test_theme_colors() {
        const roles = ["window", "windowText", "text", "placeholderText", "mid", "base", "alternateBase", "button", "dark", "brightText"]
        for (const light of [false, true]) {
            const t = L.themeColors(light)
            for (const r of roles)
                verify(t[r] !== undefined, r)
            // Body text and secondary text stay readable on the background and on panels.
            for (const bg of [t.window, t.base, t.alternateBase]) {
                verify(contrast(t.windowText, bg) >= 7, "windowText on " + bg)
                verify(contrast(t.text, bg) >= 7, "text on " + bg)
                verify(contrast(t.placeholderText, bg) >= 3.5, "placeholderText on " + bg + " (light " + light + ")")
                verify(contrast(t.brightText, bg) >= 4.5, "brightText on " + bg)
            }
        }
        // The dark theme keeps the island's original look.
        compare(L.themeColors(false).window, "#000000")
        compare(L.themeColors(false).brightText, "#e8e2d0")
    }

    function test_glass() {
        // Low, the island is solid; open, the tint decides, from clear to dark but never fully solid.
        compare(L.glassAlpha(0, 32), 1)
        compare(L.glassAlpha(0, 400), 0)
        compare(L.glassAlpha(100, 400), 0.85)
        compare(L.glassAlpha(500, 400), 0.85)
        verify(L.glassAlpha(50, 120) > L.glassAlpha(50, 400))
        const solid = L.themeColors(false), g = L.glassColors(solid)
        compare(g.window, solid.window)
        for (const k of ["base", "alternateBase", "button", "dark"])
            verify(g[k].a > 0 && g[k].a < 0.5, k)
    }

    readonly property var themeDefaults: ({
        style: { look: "notch", accent: "#0a84ff", coverTint: false, theme: "dark", translucent: false, color: "", opacity: -1,
                 systemIcons: false, glass: false, glassTint: 50, systemFont: false, appliedTheme: "default",
                 textColor: "", dimTextColor: "", cardColor: "", buttonColor: "", background: "" },
        shape: { height: 32, idleWidth: 180, compactWidth: 260, radius: 12, ears: 8 }
    })

    function test_theme_missing_values_take_defaults() {
        const s = L.parseTheme('{"name":"Plain"}', themeDefaults)
        compare(s.name, "Plain")
        compare(s.author, "")
        compare(s.look.style.accent, "#0a84ff")
        compare(s.look.style.opacity, 100)
        compare(s.look.shape.height, 32)
        compare(Object.keys(s.look.style).sort(), L.THEME_STYLE.slice().sort())
    }

    function test_theme_bad_values() {
        const s = L.parseTheme(JSON.stringify({
            name: "Odd", evil: 1,
            style: { look: "square", mode: 3, accent: "", color: "red", cardColor: "#12345", textColor: "#ABCDEF", opacity: 5,
                     glass: "yes", glassTint: 400, liveBars: false, appliedTheme: "x" },
            shape: { height: 9999, radius: -3, ears: "8", idleWidth: 180.6 }
        }), themeDefaults)
        compare(s.look.style.look, "notch")
        compare(s.look.style.mode, "dark")
        compare(s.look.style.accent, "#0a84ff")
        compare(s.look.style.color, "")
        compare(s.look.style.cardColor, "")
        compare(s.look.style.textColor, "#abcdef")
        compare(s.look.style.opacity, 20)
        compare(s.look.style.glass, false)
        compare(s.look.style.glassTint, 100)
        compare(s.look.style.liveBars, undefined)
        compare(s.look.style.appliedTheme, undefined)
        compare(s.look.shape.height, 48)
        compare(s.look.shape.radius, 0)
        compare(s.look.shape.ears, 8)
        compare(s.look.shape.idleWidth, 181)
    }

    // A theme file says "mode"; in the settings it is style.theme.
    function test_theme_mode() {
        const prefs = JSON.parse(JSON.stringify(themeDefaults))
        L.applyLook(prefs, L.parseTheme('{"name":"L","style":{"mode":"light"}}', themeDefaults).look)
        compare(prefs.style.theme, "light")
        compare(prefs.style.mode, undefined)
        compare(L.currentLook(prefs).style.mode, "light")
        compare(L.currentLook(prefs).style.theme, undefined)
    }

    function test_theme_unreadable_data() {
        return [{ tag: "broken", text: "{" }, { tag: "list", text: "[]" }, { tag: "null", text: "null" },
                { tag: "no name", text: "{}" }, { tag: "blank name", text: '{"name":"  "}' }, { tag: "number name", text: '{"name":5}' }]
    }
    function test_theme_unreadable(d) { compare(L.parseTheme(d.text, themeDefaults), null) }

    function test_look_round_trip() {
        const prefs = JSON.parse(JSON.stringify(themeDefaults))
        const theme = L.parseTheme('{"name":"N","style":{"accent":"#88c0d0","opacity":70},"shape":{"radius":4}}', themeDefaults)
        verify(!L.sameLook(L.currentLook(prefs), theme.look))
        L.applyLook(prefs, theme.look)
        compare(prefs.style.accent, "#88c0d0")
        compare(prefs.shape.radius, 4)
        verify(L.sameLook(L.currentLook(prefs), theme.look))
        prefs.style.accent = "#88C0D0"
        verify(L.sameLook(L.currentLook(prefs), theme.look))
        prefs.style.liveBars = false
        verify(L.sameLook(L.currentLook(prefs), theme.look))
    }

    // A picture's address carries a version, so an updated one is loaded again; it's still the same look.
    function test_same_look_with_an_updated_picture() {
        const a = L.parseTheme('{"name":"A"}', themeDefaults).look, b = JSON.parse(JSON.stringify(a))
        a.style.background = "file:///s/background.png?v=1"
        b.style.background = "file:///s/background.png?v=2"
        verify(L.sameLook(a, b))
        b.style.background = "file:///t/background.png?v=1"
        verify(!L.sameLook(a, b))
    }

    // Labels turn HTML in a text into pictures from the internet, so none may get there.
    function test_theme_names_hold_no_html() {
        const s = L.parseTheme(JSON.stringify({ name: 'Hi<img src="http://a.b/c">', author: "<b>me</b>" }), themeDefaults)
        verify(!s.name.includes("<") && !s.author.includes("<"))
        verify(s.name.startsWith("Hi"))
        compare(L.parseTheme('{"name":"<"}', themeDefaults), null)
    }

    // Old settings files have no opacity yet; the look keeps what is on screen.
    function test_look_of_old_config() {
        const prefs = JSON.parse(JSON.stringify(themeDefaults))
        const plain = L.parseTheme('{"name":"Default"}', themeDefaults)
        verify(L.sameLook(L.currentLook(prefs), plain.look))
        prefs.style.translucent = true
        compare(L.currentLook(prefs).style.opacity, 78)
        verify(!L.sameLook(L.currentLook(prefs), plain.look))
    }

    function test_my_look_name() {
        const mine = { key: "own:my-look", name: "My look" }, two = { key: "own:my-look-2", name: "My look 2" }
        compare(L.myLookName("nord", []), "My look")
        compare(L.myLookName("nord", [mine]), "My look 2")
        compare(L.myLookName("own:my-look-2", [mine, two]), "My look 2")
        compare(L.myLookName("own:my-look", [{ key: "own:my-look", name: "Renamed" }]), "My look")
        // Its folder was deleted meanwhile.
        compare(L.myLookName("own:my-look", [two]), "My look")
    }

    function test_own_colours() {
        const t = L.themeColors(false, "#2e3440")
        compare(L.ownColors(t, { text: "", dim: "", card: "", button: "" }, false), t)
        const c = L.ownColors(t, { text: "#eceff4", dim: "#d8dee9", card: "#3b4252", button: "#434c5e" }, false)
        for (const k of ["windowText", "text", "brightText"]) compare(Qt.color(c[k]), Qt.color("#eceff4"))
        compare(Qt.color(c.placeholderText), Qt.color("#d8dee9"))
        compare(Qt.color(c.base), Qt.color("#3b4252"))
        compare(Qt.color(c.button), Qt.color("#434c5e"))
        compare(c.window, t.window)
        const g = L.ownColors(L.glassColors(t), { text: "", dim: "", card: "#ff0000", button: "#00ff00" }, true)
        fuzzyCompare(g.base.a, 0.09, 0.01); compare(g.base.r, 1)
        fuzzyCompare(g.alternateBase.a, 0.14, 0.01)
        fuzzyCompare(g.button.a, 0.19, 0.01); compare(g.button.g, 1)
        fuzzyCompare(g.dark.a, 0.28, 0.01)
    }

    function test_island_opacity() {
        compare(L.islandOpacity(-1, false), 100)
        compare(L.islandOpacity(-1, true), 78)
        compare(L.islandOpacity(55, true), 55)
        compare(L.islandOpacity(55, false), 55)
        compare(L.islandOpacity(5, false), 20)
        compare(L.islandOpacity(300, false), 100)
    }

    function test_custom_colours_stay_readable() {
        // A spread of hues and lightnesses, including awkward mid-tones.
        const samples = ["#000000", "#ffffff", "#808080", "#767676", "#ff0000", "#00ff00", "#0000ff", "#ffff00", "#ff375f",
                         "#0b1f33", "#1e1033", "#fff4dc", "#30d158", "#5e5ce6", "#ff9f0a", "#3a3a3c", "#c7c7cc", "#008080"]
        for (const c of samples) {
            const t = L.themeColors(false, c)
            verify(L.contrastRatio(t.windowText, t.window) >= 4.5, "windowText on " + c)
            verify(L.contrastRatio(t.windowText, t.base) >= 4.5, "windowText on base of " + c)
            verify(L.contrastRatio(t.text, t.window) >= 3.5, "text on " + c)
            verify(L.contrastRatio(t.placeholderText, t.window) >= 2.5, "placeholderText on " + c)
            compare(Qt.color(t.window), Qt.color(c))
        }
        compare(L.wantsDarkText("#fff4dc"), true)
        compare(L.wantsDarkText("#0b1f33"), false)
    }

    function test_bar_height() {
        for (let i = 0; i < 4; ++i) {
            compare(L.barHeight(0, i, 0), 3)
            verify(L.barHeight(1, i, 0) <= 14)
            verify(L.barHeight(1, i, 0) > 8)
            // Out-of-range levels are clamped.
            compare(L.barHeight(-1, i, 0), 3)
            compare(L.barHeight(5, i, 1), L.barHeight(1, i, 1))
        }
        // Louder is taller; bars differ from each other.
        verify(L.barHeight(0.8, 1, 0) > L.barHeight(0.2, 1, 0))
        verify(L.barHeight(0.8, 0, 0) !== L.barHeight(0.8, 3, 0))
        // The sway moves a bar over time.
        verify(L.barHeight(0.8, 2, 0) !== L.barHeight(0.8, 2, 1.5))
    }

    function test_parse_lrc() {
        const lines = L.parseLrc("[ar:CG5]\n[00:12.50]Second\n[00:03.2]First\n\n[01:00.00][02:00.00]Chorus\nno time here\n[00:20.123]")
        compare(lines.length, 5)
        compare(lines[0], { ms: 3200, text: "First" })
        compare(lines[1], { ms: 12500, text: "Second" })
        compare(lines[2], { ms: 20123, text: "" })
        compare(lines[3], { ms: 60000, text: "Chorus" })
        compare(lines[4], { ms: 120000, text: "Chorus" })
        compare(L.parseLrc("").length, 0)
        compare(L.parseLrc(null).length, 0)
    }

    function test_lyric_line() {
        const lines = [{ ms: 1000 }, { ms: 5000 }, { ms: 9000 }]
        compare(L.lyricLine(lines, 0), -1)
        compare(L.lyricLine(lines, 1000), 0)
        compare(L.lyricLine(lines, 4999), 0)
        compare(L.lyricLine(lines, 5000), 1)
        compare(L.lyricLine(lines, 99999), 2)
        compare(L.lyricLine([], 5000), -1)
    }

    function test_lyric_text_at() {
        const lines = [{ ms: 1000, text: "One" }, { ms: 5000, text: "" }, { ms: 9000, text: "Three" }]
        // Nothing sung yet.
        compare(L.lyricTextAt(lines, 0), "")
        compare(L.lyricTextAt(lines, 1000), "One")
        // A line without words keeps the one before it.
        compare(L.lyricTextAt(lines, 6000), "One")
        compare(L.lyricTextAt(lines, 9000), "Three")
        compare(L.lyricTextAt([], 5000), "")
        compare(L.lyricTextAt(null, 5000), "")
    }

    function test_parse_ttml() {
        const ttml = '<tt><head/><body><div>'
            + '<p begin="1:02.500"><span begin="1:02.500" end="1:03.000">Good</span><span begin="1:03.000" end="1:03.400">bye</span> <span begin="1:03.400" end="1:04">you &amp; me</span>'
            + '<span ttm:role="x-bg"><span begin="1:04" end="1:05">(ooh)</span></span></p>'
            + '<p begin="70.0">Just a line</p></div></body></tt>'
        const lines = L.parseTtml(ttml)
        compare(lines.length, 2)
        compare(lines[0].ms, 62500)
        compare(lines[0].text, "Goodbye you & me")
        compare(lines[0].words.length, 3)
        compare(lines[0].words[1].end, 63400)
        compare(lines[1].text, "Just a line")
        verify(!lines[1].words)
        compare(L.parseTtml(""), [])
    }

    function test_parse_qrc() {
        const raw = '<Lyric_1 LyricContent="[ti:X]\n[0,2740]Song(0,100) (100,100)-(200,100) (300,100)Artist(400,100)\n'
            + '[2740,500]Lyrics(2740,66) (2806,66)by(2872,66)：(2938,66)Someone(3004,66)\n'
            + '[5000,2000]Hello (5000,500)there(5600,700)"/>'
        const lines = L.parseQrc(raw)
        compare(lines.length, 1)
        compare(lines[0].ms, 5000)
        compare(lines[0].text, "Hello there")
        compare(lines[0].words[1].ms, 5600)
        // Lines timed only by line still come through.
        compare(L.parseQrc("[00:01.00]Plain")[0].text, "Plain")
    }

    function test_parse_qrc_keeps_brackets_and_later_colons() {
        const lines = L.parseQrc("[5000,2000]Hello (5000,500)(yeah)(5600,700)\n[8000,500]she said：(8000,200)go(8200,300)")
        compare(lines.length, 2)
        compare(lines[0].text, "Hello (yeah)")
        compare(lines[1].text, "she said：go")
    }

    function test_pick_lrc_red() {
        const hits = [
            { isrc: "USAT21705440", title: "Finesse (Remix) [feat. Cardi B]", artist: "Bruno Mars", duration: 217.3 },
            { isrc: "USAT21602960", title: "Finesse", artist: "Bruno Mars", duration: 191.0 },
            { isrc: "bad", title: "Finesse", artist: "Bruno Mars", duration: 191.0 }
        ]
        compare(L.pickLrcRed(hits, "Bruno Mars", "Finesse", 191000000), "USAT21602960")
        compare(L.pickLrcRed(hits, "Someone Else", "Finesse", 191000000), "")
        compare(L.pickLrcRed([], "Bruno Mars", "Finesse", 191000000), "")
    }

    function test_lyric_motion() {
        const lines = [{ ms: 1000, text: "a" }, { ms: 5000, text: "b" }]
        compare(L.lyricFocus(lines, 0), -1)
        // Half-way through its step, 10 ms after the line starts.
        compare(L.lyricFocus(lines, 1010), -0.5)
        compare(L.lyricFocus(lines, 3000), 0)
        compare(L.lyricFocus(lines, 9000), 1)
        const w = { ms: 1000, end: 2000 }
        compare(L.wordSweep(500, w), 0)
        compare(L.wordSweep(1500, w), 0.5)
        compare(L.wordRise(500, w), 0)
        compare(L.wordRise(1600, w), 1)
        compare(L.wordRise(2600, w), 0)
        compare(L.focusScale(0), 1.1)
        compare(L.focusScale(-2), 1)
        compare(L.litAlpha(0), 1)
        verify(L.unlitAlpha(3) < L.unlitAlpha(1))
        compare(L.chainDelayMs(5, 2, 3), 285)
        compare(L.chainDelayMs(20, 2, 3), 570)
        verify(L.lyricChains(2, 3))
        verify(!L.lyricChains(-1, 0))
        verify(!L.lyricChains(2, 10))
    }

    function test_lyrics_urls() {
        compare(L.lyricsGetUrl("Maroon 5", "Girls Like You", "Red Pill Blues", 235400000),
                "https://lrclib.net/api/get?artist_name=Maroon%205&track_name=Girls%20Like%20You&album_name=Red%20Pill%20Blues&duration=235")
        compare(L.lyricsGetUrl("CG5", "Dancin'", "", 0), "https://lrclib.net/api/get?artist_name=CG5&track_name=Dancin'")
        compare(L.lyricsSearchUrl("CG5", "Dancin (Official Video)"), "https://lrclib.net/api/search?artist_name=CG5&track_name=Dancin")
    }

    function test_pick_lyrics() {
        const synced = { artistName: "CG5", trackName: "Dancin’", duration: 198, syncedLyrics: "[00:01.00]x", plainLyrics: "x" }
        const plain = { artistName: "CG5", trackName: "Dancin'", duration: 196, syncedLyrics: null, plainLyrics: "x" }
        const far = { artistName: "CG5", trackName: "Dancin", duration: 260, syncedLyrics: "[00:01.00]x" }
        const other = { artistName: "Somebody", trackName: "Dancin", duration: 198, syncedLyrics: "[00:01.00]x" }
        const empty = { artistName: "CG5", trackName: "Dancin", duration: 198 }
        compare(L.pickLyrics([plain, synced], "CG5", "Dancin'", 197000000), synced)
        compare(L.pickLyrics([plain, far], "CG5", "Dancin'", 197000000), plain)
        compare(L.pickLyrics([far, other, empty], "CG5", "Dancin'", 197000000), null)
        // Unknown length: duration isn't checked.
        compare(L.pickLyrics([far], "CG5", "Dancin'", 0), far)
        compare(L.pickLyrics(undefined, "CG5", "Dancin'", 0), null)
    }

    function test_distinct_players() {
        const multiplexer = { objectName: "brave.instance1", identity: "Brave", tag: "mux" }
        const brave = { objectName: "brave.instance1", identity: "Brave", tag: "real" }
        const ctld = { objectName: "playerctld", identity: "Brave" }
        const spotify = { objectName: "spotify", identity: "Spotify" }
        const list = L.distinctPlayers([multiplexer, brave, ctld, spotify])
        compare(list.length, 2)
        compare(list[0].tag, "real")
        compare(list[1].identity, "Spotify")
        compare(L.distinctPlayers([]).length, 0)
        compare(L.distinctPlayers(undefined).length, 0)
    }

    function test_pomodoro_message() {
        compare(L.pomodoroMessage("work", "break", 5), { title: "Time for a break", body: "5 minutes" })
        compare(L.pomodoroMessage("work", "longBreak", 15), { title: "Time for a break", body: "A long break: 15 minutes" })
        compare(L.pomodoroMessage("break", "work", 25), { title: "Back to focus", body: "25 minutes of focus" })
    }

    function test_bluetooth_summary() {
        compare(L.bluetoothSummary([]), { badge: "", label: "Bluetooth" })
        compare(L.bluetoothSummary(undefined), { badge: "", label: "Bluetooth" })
        compare(L.bluetoothSummary([{ name: "Mouse", battery: -1 }]), { badge: "", label: "Bluetooth · Mouse" })
        compare(L.bluetoothSummary([{ name: "Earbuds", battery: 80 }, { name: "Mouse", battery: 35 }]),
                { badge: "35", label: "Bluetooth · Earbuds 80%, Mouse 35%" })
        compare(L.lowDevice([{ name: "A", battery: 14 }, { name: "B", battery: 9 }, { name: "C", battery: -1 }]).name, "B")
        compare(L.lowDevice([{ name: "A", battery: 50 }]), null)
    }

    function test_holidays() {
        compare(L.holidayCountry("auto", "en_IN"), "indian")
        compare(L.holidayCountry("auto", "en_GB.UTF-8"), "uk")
        compare(L.holidayCountry("auto", "C"), "")
        compare(L.holidayCountry("", "en_IN"), "")
        compare(L.holidayCountry("usa", "en_IN"), "usa")
        // Where you are beats the language's country: English (US) in Indonesia gets Indonesia's.
        compare(L.holidayCountry("auto", "en_US.UTF-8", "ID"), "indonesian")
        compare(L.holidayCountry("auto", "en_US.UTF-8", "id"), "indonesian")
        compare(L.holidayCountry("auto", "en_US.UTF-8", ""), "usa")
        compare(L.holidayCountry("auto", "en_US.UTF-8", "ZZ"), "usa")
        compare(L.holidayCountry("usa", "en_US", "ID"), "usa")
        compare(L.holidayLabel("indian"), "India")
        compare(L.holidayUrl("indian"), "https://calendar.google.com/calendar/ical/en.indian%23holiday%40group.v.calendar.google.com/public/basic.ics")
        compare(L.holidayCountry("auto", "it_IT.UTF-8"), "italian")
        compare(L.holidayCountry("auto", "en_US.UTF-8", "IT"), "italian")
        compare(L.holidayLabel("italian"), "Italy")
        compare(L.holidayUrl("italian"), "https://calendar.google.com/calendar/ical/en.italian%23holiday%40group.v.calendar.google.com/public/basic.ics")
        compare(L.holidayUrl(""), "")
        const evs = [{ title: "Diwali", note: "Public holiday", start: new Date(2026, 10, 8) }, { title: "Karva Chauth", note: "Observance", start: new Date(2026, 9, 29) }]
        const all = L.holidayEvents(evs, true)
        compare(all.length, 2)
        compare(all[0].publicHoliday, true)
        compare(all[1].publicHoliday, false)
        verify(all.every(e => e.holiday))
        compare(L.holidayEvents(evs, false).map(e => e.title), ["Diwali"])
        const merged = L.mergeEvents(all, [{ title: "Standup", start: new Date(2026, 9, 30, 9) }])
        compare(merged.map(e => e.title), ["Karva Chauth", "Standup", "Diwali"])
    }

    function test_battery_tooltip() {
        compare(L.batteryTooltip(82, "Charging", 80), "82% · Charging · 1 h 20 min until full")
        compare(L.batteryTooltip(82, "Charging", -1), "82% · Charging")
        compare(L.batteryTooltip(45, "Discharging", 125), "45% · 2 h 5 min left")
        compare(L.batteryTooltip(45, "Discharging", 40), "45% · 40 min left")
        compare(L.batteryTooltip(45, "Discharging", 120), "45% · 2 h left")
        compare(L.batteryTooltip(45, "Discharging", -1), "45% · On battery")
        compare(L.batteryTooltip(100, "Full", -1), "100% · Fully charged")
        compare(L.batteryTooltip(100, "Not charging", -1), "100% · Fully charged")
        compare(L.batteryTooltip(80, "Not charging", -1), "80% · Plugged in, not charging")
    }

    function test_drop_shape() {
        const full = { w: 200, h: 32, r: 12 }
        compare(L.dropShape(0, full, 32).h, 0)
        const end = L.dropShape(1, full, 32)
        compare([end.w, end.h, end.r], [200, 32, 12])
        // Before it spreads it is a drop: narrow and stretched taller than the island.
        const bead = L.dropShape(0.45, full, 32)
        verify(bead.w < 32)
        verify(bead.h > 32)
        // Leaving from the open panel, the drop is as small as ever.
        verify(L.dropShape(0.45, { w: 860, h: 420, r: 30 }, 32).h < 50)
        // The corners never outgrow the shape, or the outline would fold over itself.
        for (let t = 0; t <= 1; t += 0.05) {
            const s = L.dropShape(t, full, 32)
            verify(s.r <= Math.min(s.w, s.h) / 2 + 0.001, "t " + t)
        }
    }

    function test_pill_menu() {
        const plain = L.pillMenu({ dnd: false, hidden: false }).map(r => r.key)
        compare(plain, ["dnd-hour", "timers", "hide-hour", "settings"])
        const flipped = L.pillMenu({ dnd: true, hidden: true }).map(r => r.key)
        compare(flipped, ["dnd-off", "timers", "show", "settings"])
        compare(L.pillMenu({}).find(r => r.key === "timers").minutes, [5, 10, 25])
    }

    function test_scroll_amount() {
        // A mouse wheel or classic scrolling: up is more.
        compare(L.scrollAmount(120, false), 120)
        // Natural scrolling: Qt reports the content's direction, so fingers down arrive as +120.
        compare(L.scrollAmount(120, true), -120)
        compare(L.scrollAmount(-120, true), 120)
    }

    function test_muted_after() {
        compare(L.mutedAfter(0, false, false), true)
        compare(L.mutedAfter(0, true, true), true)
        compare(L.mutedAfter(3276, true, true), false)
        compare(L.mutedAfter(3276, true, false), true)
        compare(L.mutedAfter(3276, false, false), false)
    }

    function test_volume_after_steps() {
        compare(L.volumeAfterSteps(32768, 1, 65536), 36045)
        compare(L.volumeAfterSteps(32768, -2, 65536), 26214)
        compare(L.volumeAfterSteps(64000, 3, 65536), 65536)
        compare(L.volumeAfterSteps(1000, -1, 65536), 0)
        // Above 100% (Plasma's raised maximum): scrolling up never pulls it down to 100%.
        compare(L.volumeAfterSteps(85196, 1, 65536), 85196)
        compare(L.volumeAfterSteps(85196, -1, 65536), 81919)
    }

    function test_timer_step_minutes() {
        compare(L.timerStepMinutes(300000, 2), 2)
        compare(L.timerStepMinutes(300000, -1), -1)
        // 5 min left: at most 4 can come off, leaving 1.
        compare(L.timerStepMinutes(300000, -9), -4)
        compare(L.timerStepMinutes(90000, -1), 0)
        compare(L.timerStepMinutes(30000, -1), 0)
    }

    function test_held_art() {
        // A cover is taken as soon as it comes.
        let h = L.heldArt(null, { key: "a", url: "file:///a.jpg" })
        compare(h.url, "file:///a.jpg")
        // The browser takes it away mid-song: keep it.
        h = L.heldArt(h, { key: "a", url: "" })
        compare(h.url, "file:///a.jpg")
        // Skipped to a song with no cover yet: don't show the old one.
        h = L.heldArt(h, { key: "b", url: "" })
        compare(h.url, "")
        // Its cover arrives later.
        h = L.heldArt(h, { key: "b", url: "file:///b.jpg" })
        compare(h.url, "file:///b.jpg")
    }

    function test_cover_search_url() {
        compare(L.coverSearchUrl("CG5", "Dancin’ (Official Video)"),
                "https://itunes.apple.com/search?media=music&entity=song&limit=10&term=CG5%20Dancin%E2%80%99")
    }

    function test_pick_cover() {
        const art = "https://x/Cover.jpg/100x100bb.jpg"
        const big = "https://x/Cover.jpg/600x600bb.jpg"
        // Curly and straight apostrophes match; the 600 px version is used.
        compare(L.pickCover([{ artistName: "CG5", trackName: "Dancin'", artworkUrl100: art }], "CG5", "Dancin’"), big)
        // Remix and edit tags are ignored on both sides.
        compare(L.pickCover([{ artistName: "OMI", trackName: "Cheerleader (Felix Jaehn Remix) [Radio Edit]", artworkUrl100: art }],
                            "OMI", "Cheerleader (Felix Jaehn Remix) (Radio Edit)"), big)
        // A featured artist on iTunes still matches.
        compare(L.pickCover([{ artistName: "Maroon 5 & Cardi B", trackName: "Girls Like You", artworkUrl100: art }], "Maroon 5", "Girls Like You"), big)
        // The first result that matches wins over earlier ones that don't.
        compare(L.pickCover([{ artistName: "CG5", trackName: "Other Song", artworkUrl100: "https://x/o/100x100bb.jpg" },
                             { artistName: "CG5", trackName: "Dancin'", artworkUrl100: art }], "CG5", "Dancin'"), big)
        // Same artist, different song, or different artist: no cover rather than a wrong one.
        compare(L.pickCover([{ artistName: "CG5", trackName: "Other Song", artworkUrl100: art }], "CG5", "Dancin'"), "")
        compare(L.pickCover([{ artistName: "Somebody", trackName: "Dancin'", artworkUrl100: art }], "CG5", "Dancin'"), "")
        compare(L.pickCover([], "CG5", "Dancin'"), "")
        compare(L.pickCover(undefined, "CG5", "Dancin'"), "")
        compare(L.pickCover([{ artistName: "CG5", trackName: "Dancin'", artworkUrl100: art }], "", "Dancin'"), "")
    }

    // Kota Tangerang, Kemenag schedule (bimasislam via api.myquran.com, city 1107), fetched 2026-12-03.
    function test_prayer_times_kemenag_tangerang_data() {
        return [
            { tag: "jan", day: [2026, 0, 15], want: ["04:28", "12:06", "15:30", "18:19", "19:33"] },
            { tag: "apr", day: [2026, 3, 15], want: ["04:39", "11:57", "15:15", "17:56", "19:05"] },
            { tag: "jul", day: [2026, 6, 15], want: ["04:45", "12:03", "15:24", "17:57", "19:10"] },
            { tag: "oct", day: [2026, 9, 15], want: ["04:17", "11:43", "14:48", "17:50", "18:59"] }
        ]
    }
    function test_prayer_times_kemenag_tangerang(data) {
        const day = Date.UTC(data.day[0], data.day[1], data.day[2]) - 7 * 3600000
        const t = L.prayerTimes(day, -6.17806, 106.63, 420, "kemenag", [0, 0, 0, 0, 0])
        compare(t.map(p => p.key), ["subuh", "dzuhur", "ashar", "maghrib", "isya"])
        for (let i = 0; i < 5; ++i) {
            const got = new Date(t[i].ms + 7 * 3600000)
            const mins = got.getUTCHours() * 60 + got.getUTCMinutes()
            const hm = data.want[i].split(":").map(Number)
            verify(Math.abs(mins - (hm[0] * 60 + hm[1])) <= 2, t[i].key + " " + mins + " vs " + data.want[i])
        }
    }

    function test_prayer_names_follow_method() {
        const day = Date.UTC(2026, 0, 15) - 7 * 3600000
        compare(L.prayerTimes(day, -6.18, 106.63, 420, "kemenag", [0, 0, 0, 0, 0]).map(p => p.name), ["Subuh", "Dzuhur", "Ashar", "Maghrib", "Isya"])
        compare(L.prayerTimes(day, 21.42, 39.83, 180, "mwl", [0, 0, 0, 0, 0]).map(p => p.name), ["Fajr", "Dhuhr", "Asr", "Maghrib", "Isha"])
    }

    function test_prayer_adjust_moves_one_time() {
        const day = Date.UTC(2026, 0, 15) - 7 * 3600000
        const a = L.prayerTimes(day, -6.18, 106.63, 420, "kemenag", [0, 0, 0, 0, 0])
        const b = L.prayerTimes(day, -6.18, 106.63, 420, "kemenag", [0, 0, 0, 2, 0])
        compare(b[3].ms - a[3].ms, 120000)
        compare(b[0].ms, a[0].ms)
    }

    function test_umm_alqura_isha_is_90_minutes_after_maghrib() {
        const day = Date.UTC(2026, 0, 15) - 3 * 3600000
        const t = L.prayerTimes(day, 21.42, 39.83, 180, "umm", [0, 0, 0, 0, 0])
        compare(t[4].ms - t[3].ms, 90 * 60000)
    }

    function test_prayer_times_without_location() {
        compare(L.prayerTimes(Date.UTC(2026, 0, 15), NaN, NaN, 420, "kemenag", [0, 0, 0, 0, 0]), [])
        compare(L.prayerTimes(Date.UTC(2026, 0, 15), 0, 0, 420, "kemenag", [0, 0, 0, 0, 0]), [])
    }

    function test_prayer_reminder_every_5_minutes_from_30() {
        const ms = new Date(2026, 0, 15, 12, 6).getTime()
        const p = { key: "dzuhur", name: "Dzuhur", ms: ms }
        const min = 60000
        compare(L.prayerReminder(p, ms - 30 * min, []).minutes, 30)
        compare(L.prayerReminder(p, ms - 25 * min + 20000, []).minutes, 25)
        compare(L.prayerReminder(p, ms - 5 * min, []).minutes, 5)
        // Between the steps, too early, or at the time itself: nothing.
        compare(L.prayerReminder(p, ms - 27 * min, []), null)
        compare(L.prayerReminder(p, ms - 25 * min - 20000, []), null)
        compare(L.prayerReminder(p, ms - 35 * min, []), null)
        compare(L.prayerReminder(p, ms, []), null)
        compare(L.prayerReminder(null, ms, []), null)
        // Each step once.
        const r = L.prayerReminder(p, ms - 10 * min, [])
        compare(L.prayerReminder(p, ms - 10 * min + 15000, [r.id]), null)
    }

    function test_prayer_due_only_within_the_minute_and_once() {
        const ms = new Date(2026, 0, 15, 17, 58).getTime()
        const t = [{ key: "maghrib", name: "Maghrib", ms: ms }]
        compare(L.prayerDue(t, ms - 1, []), null)
        compare(L.prayerDue(t, ms, []).key, "maghrib")
        compare(L.prayerDue(t, ms + 59999, []).key, "maghrib")
        // Woke up later: no stale alert.
        compare(L.prayerDue(t, ms + 60000, []), null)
        compare(L.dayKeyOf(ms), "2026-01-15")
        compare(L.prayerDue(t, ms + 20000, ["2026-01-15maghrib"]), null)
    }

    function test_prayer_alert_full_screen() {
        verify(L.fullScreenAllowed({ kind: "prayer" }, { prayer: true }))
        verify(!L.fullScreenAllowed({ kind: "prayer" }, { prayer: false }))
    }

    function test_prayer_times_skip_what_the_sun_never_reaches() {
        // London, midsummer: the sun never gets 18° below the horizon, so MWL has no Fajr or Isha.
        const day = Date.UTC(2026, 5, 21) - 60 * 60000
        const t = L.prayerTimes(day, 51.5, -0.12, 60, "mwl", [0, 0, 0, 0, 0])
        verify(t.every(p => !isNaN(p.ms)))
        compare(t.map(p => p.key), ["dzuhur", "ashar", "maghrib"])
    }

    function test_adzan_for_subuh() {
        compare(L.adzanFor("subuh", "file:///a.opus", "file:///s.opus"), "file:///s.opus")
        compare(L.adzanFor("subuh", "file:///a.opus", ""), "file:///a.opus")
        compare(L.adzanFor("maghrib", "file:///a.opus", "file:///s.opus"), "file:///a.opus")
        compare(L.adzanFor("subuh", "", "file:///s.opus"), "file:///s.opus")
        compare(L.adzanFor("dzuhur", "", "file:///s.opus"), "")
    }

    function test_prayer_method_for_country() {
        compare(L.prayerMethodFor("ID"), "kemenag")
        compare(L.prayerMethodFor("my"), "jakim")
        compare(L.prayerMethodFor("SA"), "umm")
        compare(L.prayerMethodFor("CA"), "isna")
        compare(L.prayerMethodFor("FR"), "mwl")
        compare(L.prayerMethodFor(""), "mwl")
    }

    function test_next_prayer_rolls_to_tomorrow() {
        const today = [{ key: "isya", name: "Isya", ms: 1000 }]
        const tomorrow = [{ key: "subuh", name: "Subuh", ms: 5000 }]
        compare(L.nextPrayer(today, tomorrow, 500).key, "isya")
        compare(L.nextPrayer(today, tomorrow, 1000).key, "subuh")
        compare(L.nextPrayer([], [], 0), null)
    }

    function test_clock_time() {
        const at = (h, m) => new Date(2026, 9, 23, h, m)
        compare(L.clockTime(at(0, 5), false), "00:05")
        compare(L.clockTime(at(16, 35), false), "16:35")
        compare(L.clockTime(at(0, 5), true), "12:05 AM")
        compare(L.clockTime(at(9, 5), true), "9:05 AM")
        compare(L.clockTime(at(12, 0), true), "12:00 PM")
        compare(L.clockTime(at(23, 59), true), "11:59 PM")
    }

    function test_twelve_hour_labels() {
        const at = new Date(2026, 9, 23, 15, 0).getTime()
        compare(L.eventWhen({ allDay: false, start: at }, true), "3:00 PM")
        compare(L.noteWhen(at, at, true), "Today 3:00 PM")
        const glance = L.idleGlance({ now: new Date(at), show: { time: true }, event: null, battery: -1,
                                      temperature: NaN, devices: [], todo: null, hour12: true })
        compare(glance.time, "3:00 PM")
    }

    function test_systemText() {
        compare(L.uptimeText(25 * 60), "On for 25 min")
        compare(L.uptimeText(5 * 3600 + 100), "On for 5 h")
        compare(L.uptimeText(3 * 86400 + 10), "On for 3 days")
        compare(L.uptimeText(86400 + 10), "On for 1 day")
        compare(L.rateText(-1), "—")
        compare(L.rateText(1400000), "1.4 MB/s")
        compare(L.rateText(86000), "86 KB/s")
        compare(L.rateText(300), "0 KB/s")
        compare(L.batteryLine(82, false, 9.4, 250), "82% · 9.4 W · 4 h 10 left")
        compare(L.batteryLine(82, true, 9.4, 40), "82% · 9.4 W · full in 40 min")
        compare(L.batteryLine(100, true, 0, -1), "100% · plugged in")
        compare(L.batteryLine(60, false, -1, -1), "60%")
        compare(L.gb(11.2e9), "11.2"); compare(L.gb(473e9), "473"); compare(L.gb(54.0e9), "54"); compare(L.gb(15.62e9), "15.6")
    }

    function test_quick_buttons() {
        const defaults = {}
        for (const b of L.QUICK_BUTTONS)
            defaults[b.key] = b.defaultOn

        compare(L.quickButtonsShown(defaults),
                ["volume", "wifi", "bluetooth", "dnd", "awake", "screenshot", "lock"])
        compare(L.quickButtonsShown(Object.assign({}, defaults, { lock: false, awake: false, shutdown: true, reboot: true })),
                ["volume", "wifi", "bluetooth", "dnd", "screenshot", "reboot", "shutdown"])
        // Battery doesn't count toward the 7-button cap.
        compare(L.quickButtonsShown(Object.assign({}, defaults, { battery: false })).length, 7)
        // Manual config overflow stays capped at 7.
        const allOn = Object.assign({}, defaults, { shutdown: true, reboot: true })
        compare(L.quickButtonsShown(allOn).length, 7)
        verify(!L.quickButtonsShown(allOn).includes("shutdown"))
    }
}
