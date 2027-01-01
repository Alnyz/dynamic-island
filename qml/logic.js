.pragma library

// Quick buttons catalog in display order.
// The panel holds at most QUICK_BUTTONS_MAX round action buttons; battery is a pill and doesn't count.
var QUICK_BUTTONS_MAX = 7
var QUICK_BUTTONS = [
    { key: "battery", label: "Battery", defaultOn: true, counts: false },
    { key: "volume", label: "Volume", defaultOn: true, counts: true },
    { key: "wifi", label: "Wi-Fi", defaultOn: true, counts: true },
    { key: "bluetooth", label: "Bluetooth", defaultOn: true, counts: true },
    { key: "dnd", label: "Do not disturb", defaultOn: true, counts: true },
    { key: "awake", label: "Keep screen awake", defaultOn: true, counts: true },
    { key: "screenshot", label: "Screenshot", defaultOn: true, counts: true },
    { key: "lock", label: "Lock screen", defaultOn: true, counts: true },
    { key: "reboot", label: "Restart", defaultOn: false, counts: true },
    { key: "shutdown", label: "Shut down", defaultOn: false, counts: true }
]

// Returns the round action button keys to show (capped at QUICK_BUTTONS_MAX).
function quickButtonsShown(enabled) {
    if (!enabled)
        return []
    return QUICK_BUTTONS
        .filter(b => b.counts && !!enabled[b.key])
        .map(b => b.key)
        .slice(0, QUICK_BUTTONS_MAX)
}

// Same values as PlaybackStatus.Status in org.kde.plasma.private.mpris.
var Status = { Unknown: 0, Stopped: 1, Playing: 2, Paused: 3 }

// Quick links are kept as JSON text in the config; a bad value means no links.
function parseLinks(json) {
    try {
        const list = JSON.parse(json || "[]")
        return Array.isArray(list) ? list.filter(l => l && l.url) : []
    } catch (e) {
        return []
    }
}

// What the user typed into an address: a folder path, ~/path, or a site with or without https://.
function linkUrl(input, homeUrl) {
    const s = String(input).trim()
    if (s.startsWith("~/"))
        return homeUrl.replace(/\/$/, "") + s.substring(1)
    if (s.startsWith("/"))
        return "file://" + s
    return /^[a-z][a-z0-9+.-]*:/i.test(s) ? s : "https://" + s
}

// A short name for a link nobody named: the folder's name or the site without www.
function linkName(url) {
    if (url.startsWith("file://"))
        return decodeURIComponent(url.replace(/\/$/, "").split("/").pop()) || "/"
    const host = url.replace(/^[a-z][a-z0-9+.-]*:\/\//i, "").split(/[/?#]/)[0]
    return host.replace(/^www\./, "")
}

// Newest first, no repeats.
function pushColor(list, hex, max) {
    return [hex].concat(list.filter(c => c !== hex)).slice(0, max || 12)
}

function colorFormats(hex) {
    const n = parseInt(hex.substring(1), 16)
    const r = (n >> 16) & 255, g = (n >> 8) & 255, b = n & 255
    const max = Math.max(r, g, b) / 255, min = Math.min(r, g, b) / 255
    const l = (max + min) / 2
    const d = max - min
    let h = 0
    if (d > 0) {
        const rr = r / 255, gg = g / 255, bb = b / 255
        h = max === rr ? ((gg - bb) / d) % 6 : max === gg ? (bb - rr) / d + 2 : (rr - gg) / d + 4
        h = Math.round(h * 60 + 360) % 360
    }
    const s = d === 0 ? 0 : d / (1 - Math.abs(2 * l - 1))
    return {
        hex: hex.toUpperCase(),
        rgb: "rgb(" + r + ", " + g + ", " + b + ")",
        hsl: "hsl(" + h + ", " + Math.round(s * 100) + "%, " + Math.round(l * 100) + "%)"
    }
}

// MPRIS LoopStatus / ShuffleStatus as Plasma's model numbers them.
var Loop = { Unknown: 0, None: 1, Playlist: 2, Track: 3 }
var Shuffle = { Unknown: 0, Off: 1, On: 2 }

// Repeat button cycles off → all → one, like most players.
function nextLoop(status) {
    return status === Loop.None ? Loop.Playlist : status === Loop.Playlist ? Loop.Track : Loop.None
}

var PAUSE_TIMEOUT_MS = 300000

// The players to choose between in the Music tab. Plasma's list repeats the active player (its
// "multiplexer" row comes first, with the same name) and may hold playerctld, which mirrors
// another player; each real player is kept once, as its own (last) row.
function distinctPlayers(players) {
    const byName = new Map()
    for (const p of players || []) {
        const name = p.objectName || p.identity || ""
        if (!name || name === "playerctld" || name.indexOf("playerctld.") === 0)
            continue
        byName.set(name, p)
    }
    return Array.from(byName.values())
}

// The cover to show for the current song. Browsers (Plasma's browser integration) often send a
// skipped-to song with no cover, and can take a cover away again moments after sending it, so a
// cover is kept until the song changes. A new song never inherits the previous song's cover.
// held: { key, url } from the last call; now: { key, url } as the player reports it.
function heldArt(held, now) {
    if (now.url)
        return { key: now.key, url: now.url }
    if (held && held.key === now.key)
        return held
    return { key: now.key, url: "" }
}

// Words without punctuation, so "Dancin’" and "Dancin'" compare equal. Letters of any script stay;
// QML's JavaScript has no \p{L}, so punctuation is named by range: ASCII, Latin-1, General and CJK punctuation.
function coverWords(s) {
    return String(s || "").toLowerCase()
        .replace(/['\u2018\u2019\u02bc]/g, "")
        .replace(/[\u0000-\u002f\u003a-\u0040\u005b-\u0060\u007b-\u00bf\u2000-\u206f\u3000-\u303f]+/g, " ")
        .replace(/\s+/g, " ").trim()
}

// A title without a browser tab's "| YouTube Music" suffix, as shown on screen.
function displayTitle(title) {
    return String(title || "").replace(/\s*[|-]\s*(YouTube Music|YouTube)\s*$/i, "")
}

// The title to search for: also without "(Official Video)", "[Radio Edit]" and the like.
function searchTitle(title) {
    return displayTitle(title).replace(/\s*[(\[][^)\]]*[)\]]/g, "").trim()
}

function coverBaseTitle(title) {
    return coverWords(searchTitle(title))
}

// iTunes search for a song that came without a cover. Only the artist and title are sent.
function coverSearchUrl(artist, title) {
    const term = (String(artist || "") + " " + searchTitle(title)).trim()
    return "https://itunes.apple.com/search?media=music&entity=song&limit=10&term=" + encodeURIComponent(term)
}

// The cover of the first result with the same artist and title, at 600 px; "" if none matches.
// A wrong cover is worse than none, so a result from the right artist but another song is skipped.
function pickCover(results, artist, title) {
    const a = coverWords(artist)
    const t = coverBaseTitle(title)
    if (!a || !t)
        return ""
    for (const r of results || []) {
        const ra = coverWords(r.artistName)
        if (!ra || !(ra.includes(a) || a.includes(ra)))
            continue
        if (coverBaseTitle(r.trackName) !== t || !r.artworkUrl100)
            continue
        return String(r.artworkUrl100).replace(/\/\d+x\d+bb\./, "/600x600bb.")
    }
    return ""
}

function pickPlayer(entries, nowMs, timeoutMs) {
    if (timeoutMs === undefined)
        timeoutMs = PAUSE_TIMEOUT_MS
    var best = -1
    var bestPaused = -1
    for (var i = 0; i < entries.length; ++i) {
        var e = entries[i]
        if (!e.title)
            continue
        if (e.status === Status.Playing) {
            if (best < 0 || e.playingSinceMs > entries[best].playingSinceMs)
                best = i
        } else if (e.status === Status.Paused && nowMs - e.pausedSinceMs < timeoutMs) {
            if (bestPaused < 0 || e.pausedSinceMs > entries[bestPaused].pausedSinceMs)
                bestPaused = i
        }
    }
    return best >= 0 ? best : bestPaused
}

function islandState(hasPlayer, hovered, open, hasAlert, menu, tour) {
    if (open)
        return "open"
    if (tour)
        return "tour"
    if (menu)
        return "menu"
    if (hasAlert)
        return "alert"
    if (!hasPlayer)
        return "idle"
    return hovered ? "peek" : "compact"
}

function formatTime(us) {
    var total = Math.floor(us / 1000000)
    if (!(total > 0))
        return "0:00"
    var h = Math.floor(total / 3600)
    var m = Math.floor(total / 60) % 60
    var s = String(total % 60).padStart(2, "0")
    return h > 0 ? h + ":" + String(m).padStart(2, "0") + ":" + s : m + ":" + s
}

// Whole weeks from the chosen start day (0 = Sunday .. 6 = Saturday) on or before the 1st,
// only as many as the month needs.
function monthGrid(year, month0, weekStart) {
    const startDay = normalizeWeekStart(weekStart)
    const first = new Date(year, month0, 1)
    const lead = (first.getDay() - startDay + 7) % 7
    const start = new Date(year, month0, 1 - lead)
    const cells = []
    const days = new Date(year, month0 + 1, 0).getDate()
    const count = Math.ceil((lead + days) / 7) * 7
    for (let i = 0; i < count; ++i) {
        const d = new Date(start.getFullYear(), start.getMonth(), start.getDate() + i)
        cells.push({ y: d.getFullYear(), m: d.getMonth(), d: d.getDate(), inMonth: d.getMonth() === month0 })
    }
    return cells
}

// A time of day: "15:45", or "3:45 PM" on the 12-hour clock.
function clockTime(date, hour12) {
    const h = date.getHours()
    const m = String(date.getMinutes()).padStart(2, "0")
    return hour12 ? (h % 12 || 12) + ":" + m + (h < 12 ? " AM" : " PM") : String(h).padStart(2, "0") + ":" + m
}

// The left column of Up next: start time, or "All day".
function eventWhen(ev, hour12) {
    if (ev.allDay)
        return "All day"
    const start = new Date(ev.start)
    return clockTime(start, hour12)
}

// The battery ring's tooltip: "82% · Charging · 1 h 20 min until full", "45% · 2 h 5 min left",
// "100% · Fully charged". state is the battery's sysfs status; minutes -1 when unknown.
function batteryTooltip(percent, state, minutes) {
    const time = minutes >= 0 ? (minutes >= 60 ? Math.floor(minutes / 60) + " h" + (minutes % 60 ? " " + (minutes % 60) + " min" : "") : minutes + " min") : ""
    const parts = [percent + "%"]
    if (state === "Full" || (state !== "Discharging" && percent >= 100))
        parts.push("Fully charged")
    else if (state === "Charging")
        parts.push(time ? "Charging · " + time + " until full" : "Charging")
    else if (state === "Not charging")
        parts.push("Plugged in, not charging")
    else if (state === "Discharging")
        parts.push(time ? time + " left" : "On battery")
    return parts.join(" · ")
}

// Countries with a public holiday calendar from Google, and the region code that picks each
// one automatically from the system's language setting (en_IN -> India).
var HOLIDAY_COUNTRIES = [
    { key: "indian", label: "India", region: "IN" }, { key: "usa", label: "United States", region: "US" },
    { key: "uk", label: "United Kingdom", region: "GB" }, { key: "canadian", label: "Canada", region: "CA" },
    { key: "australian", label: "Australia", region: "AU" }, { key: "new_zealand", label: "New Zealand", region: "NZ" },
    { key: "irish", label: "Ireland", region: "IE" }, { key: "german", label: "Germany", region: "DE" },
    { key: "french", label: "France", region: "FR" }, { key: "italian", label: "Italy", region: "IT" },
    { key: "japanese", label: "Japan", region: "JP" }, { key: "china", label: "China", region: "CN" },
    { key: "singapore", label: "Singapore", region: "SG" }, { key: "malaysia", label: "Malaysia", region: "MY" },
    { key: "indonesian", label: "Indonesia", region: "ID" }, { key: "philippines", label: "Philippines", region: "PH" },
    { key: "ae", label: "United Arab Emirates", region: "AE" }, { key: "pk", label: "Pakistan", region: "PK" },
    { key: "bd", label: "Bangladesh", region: "BD" }, { key: "lk", label: "Sri Lanka", region: "LK" },
    { key: "np", label: "Nepal", region: "NP" }, { key: "sa", label: "South Africa", region: "ZA" }
]

// The holiday calendar to show: pref is a country key, "" for none, or "auto" to go by the
// locale name (like "en_IN").
// "auto" goes by where you are (countryCode, from the weather's place), then by the system language's country.
function holidayCountry(pref, localeName, countryCode) {
    if (pref !== "auto")
        return pref || ""
    const byPlace = HOLIDAY_COUNTRIES.find(x => x.region === String(countryCode || "").toUpperCase())
    if (byPlace)
        return byPlace.key
    const region = String(localeName || "").split(/[_.@-]/)[1] || ""
    const c = HOLIDAY_COUNTRIES.find(x => x.region === region.toUpperCase())
    return c ? c.key : ""
}

function holidayLabel(key) {
    const c = HOLIDAY_COUNTRIES.find(x => x.key === key)
    return c ? c.label : ""
}

// Google's public iCal feed of a country's holidays and observances.
function holidayUrl(key) {
    return key ? "https://calendar.google.com/calendar/ical/en." + key + "%23holiday%40group.v.calendar.google.com/public/basic.ics" : ""
}

// Holiday-calendar events tagged as such; observances (festivals, religious days) only when wanted.
function holidayEvents(events, observances) {
    const out = []
    for (const e of events || []) {
        const isPublic = e.note === "Public holiday"
        if (!isPublic && !observances)
            continue
        out.push(Object.assign({}, e, { holiday: true, publicHoliday: isPublic, link: "" }))
    }
    return out
}

// Two event lists as one, in start order.
function mergeEvents(a, b) {
    return (a || []).concat(b || []).sort((x, y) => new Date(x.start) - new Date(y.start))
}

var WEEKDAYS = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]

// "Today", "Tomorrow", "Yesterday", or "Thu 12 Nov" for any other day.
function dayName(date, now) {
    const d = new Date(date)
    const days = Math.round((new Date(d.getFullYear(), d.getMonth(), d.getDate()) - new Date(now.getFullYear(), now.getMonth(), now.getDate())) / 86400000)
    if (days === 0)
        return "Today"
    if (days === 1)
        return "Tomorrow"
    if (days === -1)
        return "Yesterday"
    return WEEKDAYS[d.getDay()].slice(0, 3) + " " + d.getDate() + " " + MONTHS[d.getMonth()]
}

// "Today · 45 min"; without the day (a picked day's list has it in its heading) just "45 min".
function eventDetail(ev, now, withoutDay) {
    const start = new Date(ev.start)
    const day = dayName(start, now)
    if (ev.allDay)
        return withoutDay ? "All day" : day
    const mins = Math.round((new Date(ev.end) - start) / 60000)
    const h = Math.floor(mins / 60)
    const m = mins % 60
    const length = h > 0 ? h + " h" + (m > 0 ? " " + m + " min" : "") : m + " min"
    return withoutDay ? length : day + " · " + length
}


// The screen to show the island on: the picked one, or the first while that is unplugged or none is picked.
function pickScreen(names, picked) {
    return names.includes(picked) ? picked : names[0] || ""
}

var WEEK_STARTS = [
    { key: "sunday", label: "Sunday", day: 0 },
    { key: "monday", label: "Monday", day: 1 },
    { key: "saturday", label: "Saturday", day: 6 },
]

function normalizeWeekStart(weekStart) {
    return Number.isInteger(weekStart) && weekStart >= 0 && weekStart <= 6 ? weekStart : 0
}

// Resolves a calendar.weekStart pref ("auto", "sunday", "monday", "saturday") and
// Qt.locale().firstDayOfWeek (1 = Monday .. 7 = Sunday) to a JS day index (0..6).
function weekStartDay(pref, localeFirstDay) {
    const match = WEEK_STARTS.find(w => w.key === pref)
    if (match)
        return match.day
    const n = Number(localeFirstDay)
    return Number.isInteger(n) && n >= 1 && n <= 7 ? n % 7 : 0
}

function weekStartLabel(day) {
    return WEEKDAYS[day] || WEEKDAYS[0]
}

function weekdayHeaders(weekStart) {
    const startDay = normalizeWeekStart(weekStart)
    const out = []
    for (let i = 0; i < 7; ++i)
        out.push(WEEKDAYS[(startDay + i) % 7][0])
    return out
}

// Countdowns round up, so 4:59.9 still reads 5:00 and 0:00 only shows at the end.
function countdownText(ms) {
    return formatTime(Math.ceil(ms / 1000) * 1000000)
}

// Touchpads send many small wheel deltas; step once per 120 units (one mouse notch).
// Speaker volume after scrolling over the pill: 5% per step, between silent and 100%
// (or the current volume, if Plasma's raised maximum already put it above 100%).
// normal is the device's 100% (PulseAudio's PA_VOLUME_NORM, 65536).
function volumeAfterSteps(volume, steps, normal) {
    return Math.round(Math.max(0, Math.min(Math.max(normal, volume), volume + steps * normal * 0.05)))
}

// Minutes to add when scrolling over the timer; taking time off never leaves less than a minute.
function timerStepMinutes(remainingMs, steps) {
    if (steps >= 0)
        return steps
    const most = Math.floor((remainingMs - 60000) / 60000)
    return -Math.min(-steps, Math.max(0, most))
}

// A vertical scroll as "up is more", whatever the touchpad's setting: with natural scrolling
// (inverted) Qt reports the content's direction, so moving fingers down reads as up.
function scrollAmount(angleDeltaY, inverted) {
    return inverted ? -angleDeltaY : angleDeltaY
}

// Whether a device is muted after its volume is set: reaching 0 mutes (so the keyboard's mute
// light comes on, like Plasma's own volume control), turning it up from muted unmutes.
function mutedAfter(volume, wasMuted, raised) {
    if (volume <= 0)
        return true
    return raised ? false : wasMuted
}

function wheelSteps(accum, delta) {
    const total = accum + delta
    const steps = total > 0 ? Math.floor(total / 120) : Math.ceil(total / 120)
    return { steps: steps, accum: total - steps * 120 }
}

// Things currently going on, in the order the closed pill cycles through them.
function activities(hasPlayer, timerActive, hasJobs) {
    const list = []
    if (hasPlayer)
        list.push("music")
    if (timerActive)
        list.push("timer")
    if (hasJobs)
        list.push("jobs")
    return list
}

// A name for a calendar link that leaves out its secret part.
function calendarLabel(url) {
    const m = /^https?:\/\/([^/]+)(\/.*)?$/.exec(url)
    if (!m)
        return "Calendar"
    const google = /\/ical\/([^/]+)\//.exec(m[2] || "")
    return google ? decodeURIComponent(google[1]) : m[1]
}

// QSettings reads a one-item list back as a plain string, and a longer one as a QStringList.
function toList(value) {
    if (!value)
        return []
    return typeof value === "string" ? [value] : Array.from(value)
}

// What the idle pill shows, most urgent first: an event starting within 30 minutes,
// low battery, then the time and weather the user chose, plus the pending update count when there is one.
function idleGlance(o) {
    const ev = o.event
    if (o.show.events && ev && !ev.allDay) {
        const start = new Date(ev.start)
        const mins = Math.ceil((start - o.now) / 60000)
        if (new Date(ev.end) > o.now && mins <= 30)
            return { kind: "event", title: ev.title, detail: mins <= 0 ? "now" : "in " + mins + " min", link: ev.link || "" }
    }
    if (o.show.battery && o.battery >= 0 && o.battery <= 15 && !o.charging)
        return { kind: "batteryLow", title: o.battery + "%", detail: "plug in" }
    const low = lowDevice(o.devices)
    if (o.show.battery && low)
        return { kind: "deviceLow", title: low.name, detail: low.battery + "%", icon: low.icon || "bluetooth" }
    if (o.show.todo !== false && o.todo && o.todo.text)
        return { kind: "todo", id: o.todo.id, title: o.todo.text, detail: "" }
    const showTime = !!o.show.time
    const showDate = !!o.show.date
    const showWeather = !!o.show.weather && !isNaN(o.temperature)
    const showBattery = !!o.show.battery && o.battery >= 0
    if (!showTime && !showDate && !showWeather && !showBattery)
        return { kind: "none" }
    const time = clockTime(o.now, o.hour12)
    const updates = o.show.updates && o.updates > 0 ? o.updates : 0
    return { kind: "clock", time: time, date: showDate ? o.now : null, showTime: showTime, showDate: showDate, showWeather: showWeather, showBattery: showBattery, updates: updates }
}

// Prayer methods: the sun's angle below the horizon for Subuh and Isya, and the minutes each
// authority adds as a safety margin. Umm al-Qura puts Isya a fixed 90 minutes after Maghrib.
var PRAYER_METHODS = {
    kemenag: { name: "Kemenag (Indonesia)", fajr: 20, isha: 18, margins: [2, 3, 2, 3, 2], localNames: true },
    jakim: { name: "JAKIM (Malaysia)", fajr: 20, isha: 18, margins: [2, 2, 2, 2, 2], localNames: true },
    muis: { name: "MUIS (Singapore)", fajr: 20, isha: 18, margins: [2, 2, 2, 2, 2], localNames: true },
    mwl: { name: "Muslim World League", fajr: 18, isha: 17, margins: [0, 0, 0, 0, 0], localNames: false },
    umm: { name: "Umm al-Qura", fajr: 18.5, ishaMinutes: 90, margins: [0, 0, 0, 0, 0], localNames: false },
    egypt: { name: "Egyptian", fajr: 19.5, isha: 17.5, margins: [0, 0, 0, 0, 0], localNames: false },
    isna: { name: "ISNA", fajr: 15, isha: 15, margins: [0, 0, 0, 0, 0], localNames: false },
    karachi: { name: "Karachi", fajr: 18, isha: 18, margins: [0, 0, 0, 0, 0], localNames: false }
}
var PRAYER_KEYS = ["subuh", "dzuhur", "ashar", "maghrib", "isya"]
var PRAYER_LOCAL_NAMES = ["Subuh", "Dzuhur", "Ashar", "Maghrib", "Isya"]
var PRAYER_NAMES = ["Fajr", "Dhuhr", "Asr", "Maghrib", "Isha"]
var PRAYER_COUNTRIES = { ID: "kemenag", MY: "jakim", SG: "muis", SA: "umm", EG: "egypt", PK: "karachi", US: "isna", CA: "isna" }

function prayerMethodFor(countryCode) {
    return PRAYER_COUNTRIES[String(countryCode || "").toUpperCase()] || "mwl"
}

function rad(d) { return d * Math.PI / 180 }
function deg(r) { return r * 180 / Math.PI }

// The sun's declination and the equation of time at Julian day jd (PrayTimes.org's formulas).
function sunAt(jd) {
    const D = jd - 2451545
    const g = (357.529 + 0.98560028 * D) % 360
    const q = (280.459 + 0.98564736 * D) % 360
    const lng = (q + 1.915 * Math.sin(rad(g)) + 0.020 * Math.sin(rad(2 * g))) % 360
    const e = 23.439 - 0.00000036 * D
    let ra = deg(Math.atan2(Math.cos(rad(e)) * Math.sin(rad(lng)), Math.cos(rad(lng)))) / 15
    ra = ((ra % 24) + 24) % 24
    let eqt = q / 15 - ra
    eqt -= 24 * Math.round(eqt / 24)
    return { decl: deg(Math.asin(Math.sin(rad(e)) * Math.sin(rad(lng)))), eqt: eqt }
}

// The five prayers on the local day starting at dayMs (local midnight, epoch ms), at lat/lon,
// tzMinutes ahead of UTC. adjust: the user's minutes per prayer. Times round up to the minute.
function prayerTimes(dayMs, lat, lon, tzMinutes, methodKey, adjust) {
    if (isNaN(lat) || isNaN(lon) || (lat === 0 && lon === 0))
        return []
    const method = PRAYER_METHODS[methodKey] || PRAYER_METHODS.mwl
    const local = new Date(dayMs + tzMinutes * 60000)
    const y = local.getUTCFullYear(), m = local.getUTCMonth() + 1, d = local.getUTCDate()
    const jd = 367 * y - Math.floor(7 * (y + Math.floor((m + 9) / 12)) / 4) + Math.floor(275 * m / 9) + d + 1721013.5 - lon / 360
    function hourAngle(altitude, guess) {
        const s = sunAt(jd + guess / 24)
        return deg(Math.acos((-Math.sin(rad(altitude)) - Math.sin(rad(s.decl)) * Math.sin(rad(lat)))
                             / (Math.cos(rad(s.decl)) * Math.cos(rad(lat))))) / 15
    }
    function asrAngle(guess) {
        const s = sunAt(jd + guess / 24)
        return -deg(Math.atan(1 / (1 + Math.tan(rad(Math.abs(lat - s.decl))))))
    }
    const noon = 12 - sunAt(jd + 0.5).eqt
    const maghrib = noon + hourAngle(0.833, 18)
    const hours = [noon - hourAngle(method.fajr, 5), noon, noon + hourAngle(asrAngle(15), 15), maghrib,
                   method.ishaMinutes ? maghrib + method.ishaMinutes / 60 : noon + hourAngle(method.isha, 20)]
    const names = method.localNames ? PRAYER_LOCAL_NAMES : PRAYER_NAMES
    const shift = tzMinutes / 60 - lon / 15
    return hours.map((h, i) => {
        const mins = Math.ceil(Math.round((h + shift) * 60 * 1000) / 1000 + method.margins[i] + (Number(adjust && adjust[i]) || 0))
        return { key: PRAYER_KEYS[i], name: names[i], ms: dayMs + mins * 60000 }
    }).filter(p => !isNaN(p.ms)) // Far from the equator in summer the sun may never reach the Subuh or Isya angle.
}

function dayKeyOf(ms) {
    const d = new Date(ms)
    return d.getFullYear() + "-" + String(d.getMonth() + 1).padStart(2, "0") + "-" + String(d.getDate()).padStart(2, "0")
}

// The prayer whose minute is now, unless already alerted (fired holds dayKeyOf(ms) + key).
// Only within its first minute, so a laptop waking up later doesn't get a stale alert.
function prayerDue(times, nowMs, fired) {
    return times.find(p => p.ms <= nowMs && nowMs < p.ms + 60000 && !fired.includes(dayKeyOf(p.ms) + p.key)) || null
}

// A short reminder at 30, 25, ... 5 minutes before prayer p, each step once (fired holds the ids).
function prayerReminder(p, nowMs, fired) {
    if (!p)
        return null
    const mins = Math.ceil((p.ms - nowMs) / 60000)
    if (mins < 5 || mins > 30 || mins % 5 !== 0)
        return null
    const id = dayKeyOf(p.ms) + p.key + "-" + mins
    return fired.includes(id) ? null : { id: id, minutes: mins, name: p.name }
}

// The user's recording for this prayer: Subuh has its own when one is chosen, "" for the built-in one.
function adzanFor(key, file, subuhFile) {
    return key === "subuh" && subuhFile ? subuhFile : file
}

// The first prayer still ahead at nowMs, looking into tomorrow after the last one.
function nextPrayer(today, tomorrow, nowMs) {
    return today.concat(tomorrow).find(p => p.ms > nowMs) || null
}

// "Ryzen HD Audio Controller Speaker" → "Speaker": the port name when the device name ends with it.
function deviceLabel(description, portDescription) {
    return portDescription && description.endsWith(portDescription) ? portDescription : description
}

var MONTHS = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]

function dayStart(ms) {
    const d = new Date(ms)
    return new Date(d.getFullYear(), d.getMonth(), d.getDate()).getTime()
}

function shortDate(ms) {
    const d = new Date(ms)
    return d.getDate() + " " + MONTHS[d.getMonth()]
}

// Clipboard row times: "now", "9 min", "2 h", then "Yesterday" or "20 Oct".
function ago(ms, nowMs) {
    const mins = Math.floor((nowMs - ms) / 60000)
    if (mins < 1)
        return "now"
    if (mins < 60)
        return mins + " min"
    if (ms >= dayStart(nowMs))
        return Math.floor(mins / 60) + " h"
    if (ms >= dayStart(nowMs) - 86400000)
        return "Yesterday"
    return shortDate(ms)
}

function noteWhen(ms, nowMs, hour12) {
    if (ms >= dayStart(nowMs)) {
        const d = new Date(ms)
        return "Today " + clockTime(d, hour12)
    }
    return ms >= dayStart(nowMs) - 86400000 ? "Yesterday" : shortDate(ms)
}

function clipMeta(item, nowMs) {
    const a = ago(item.time, nowMs)
    const when = a === "now" ? "just now" : a.endsWith(" min") || a.endsWith(" h") ? a + " ago" : a
    if (item.kind === "image")
        return "Image · " + item.width + " × " + item.height + " · " + when
    if (item.kind === "link")
        return "Link · " + when
    return "Text · " + item.text.length + " characters · " + when
}

// The clipboard list: pinned first, then recent, each under a header; kind is "all", "text", "link" or "image".
function clipRows(items, query, kind) {
    const q = query.toLowerCase()
    const match = items.filter(it => (kind === "all" || it.kind === kind)
        && (q === "" || (it.text || "").toLowerCase().includes(q)))
    const rows = []
    const pinned = match.filter(it => it.pinned)
    const recent = match.filter(it => !it.pinned)
    if (pinned.length)
        rows.push({ header: "Pinned" }, ...pinned)
    if (recent.length)
        rows.push({ header: "Recent" }, ...recent)
    return rows
}

// The pill's size while it shows an alert.
// The first-run tour, one card per step.
var TOUR = [
    { icon: "input-keyboard", title: "Open the panel", body: "Click the island, or press Meta+N from anywhere. Esc or Meta+N closes it." },
    { icon: "input-touchpad", title: "Gestures on the pill", body: "Swipe sideways to switch turns; scroll for volume. Middle-click plays or pauses." },
    { icon: "configure", title: "Quick menu and settings", body: "Right-click for timers, do not disturb or hiding. The gear in the panel opens Settings." }
]

// What a Pomodoro phase change says: { title, body } for the notification.
function pomodoroMessage(ended, next, minutes) {
    if (next === "work")
        return { title: "Back to focus", body: minutes + " minutes of focus" }
    return { title: ended === "work" ? "Time for a break" : "Break", body: (next === "longBreak" ? "A long break: " : "") + minutes + " minutes" }
}

// A connected Bluetooth device at 15% or less (the emptiest), or null.
function lowDevice(devices) {
    let low = null
    for (const d of devices || [])
        if (d.battery >= 0 && d.battery <= 15 && (!low || d.battery < low.battery))
            low = d
    return low
}

// The Bluetooth quick button's badge and tooltip: { badge: "80" or "", label }.
function bluetoothSummary(devices) {
    const list = devices || []
    const withBattery = list.filter(d => d.battery >= 0)
    const shown = withBattery.length ? withBattery.reduce((a, b) => (b.battery < a.battery ? b : a)) : null
    const names = list.map(d => d.name + (d.battery >= 0 ? " " + d.battery + "%" : ""))
    return { badge: shown ? String(shown.battery) : "", label: names.length ? "Bluetooth · " + names.join(", ") : "Bluetooth" }
}

// The island's colours for dark and light, as Qt palette roles.
// The island's opacity in percent. opacity < 0 means never set: islands that had the old
// see-through switch on keep its 78%, others are solid.
function islandOpacity(opacity, translucent) {
    return opacity >= 0 ? Math.max(20, Math.min(100, opacity)) : translucent ? 78 : 100
}

// Relative luminance (WCAG) of a colour, 0 (black) to 1 (white).
function luminance(c) {
    const q = Qt.color(c)
    const ch = v => v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4)
    return 0.2126 * ch(q.r) + 0.7152 * ch(q.g) + 0.0722 * ch(q.b)
}

function contrastRatio(a, b) {
    const x = luminance(a), y = luminance(b)
    return (Math.max(x, y) + 0.05) / (Math.min(x, y) + 0.05)
}

// Whether text on this background reads better dark than light.
function wantsDarkText(background) {
    return contrastRatio(background, "#000000") > contrastRatio(background, "#ffffff")
}

// The island's colours for dark or light, or built around a custom background colour: its surfaces are
// shades of it, and its text is dark or light, whichever reads better on it.
function themeColors(light, custom) {
    if (custom) {
        const bg = Qt.color(custom)
        const dark = wantsDarkText(bg)
        // A softened black, unless the background is a mid-tone that needs the full contrast.
        const ink = !dark ? "#ffffff" : contrastRatio("#111113", bg) >= 4.5 ? "#111113" : "#000000"
        const toward = (c, a) => Qt.tint(bg, Qt.rgba(c, c, c, a))
        const mix = a => toward(dark ? 0 : 1, a)
        // Raised surfaces normally shade toward the text; on mid-tones, with little contrast to
        // spare, they shade away from it instead so the text on them stays readable.
        const roomy = contrastRatio(ink, bg) >= 7
        const surface = a => roomy ? mix(a) : toward(dark ? 1 : 0, a * 1.6)
        return {
            window: Qt.rgba(bg.r, bg.g, bg.b, 1), windowText: ink, text: mix(0.86), placeholderText: mix(0.68),
            mid: mix(0.55), base: surface(0.07), alternateBase: surface(0.11), button: surface(0.16), dark: surface(0.24),
            brightText: dark ? "#3d2c05" : "#f1ebd9", light: dark
        }
    }
    return light ? {
        window: "#f2f2f7", windowText: "#1c1c1e", text: "#2c2c2e", placeholderText: "#6e6e73", mid: "#8e8e93",
        base: "#ffffff", alternateBase: "#e9e9ee", button: "#dedee3", dark: "#c7c7cc", brightText: "#7a5c12"
    } : {
        window: "#000000", windowText: "#ffffff", text: "#e5e9f0", placeholderText: "#9aa3ad", mid: "#8a929c",
        base: "#141414", alternateBase: "#1c1c1c", button: "#262626", dark: "#333333", brightText: "#e8e2d0"
    }
}

// The island's colours on glass: its surfaces are thin layers of the text colour, so what is behind
// the island shows through them, and the greys move closer to the text to stay readable.
function glassColors(t) {
    const ink = Qt.color(t.windowText)
    const layer = a => Qt.rgba(ink.r, ink.g, ink.b, a)
    return Object.assign({}, t, {
        text: t.windowText, placeholderText: layer(0.74), mid: layer(0.62),
        base: layer(0.09), alternateBase: layer(0.14), button: layer(0.19), dark: layer(0.28)
    })
}

// What a theme can set. Blur strength is KWin's, shared by every window, so it isn't here.
const THEME_STYLE = ["look", "mode", "accent", "color", "textColor", "dimTextColor", "cardColor", "buttonColor",
                     "opacity", "translucent", "glass", "glassTint", "coverTint", "systemIcons", "systemFont", "background"]
const THEME_SHAPE = ["height", "idleWidth", "compactWidth", "radius", "ears"]
const THEME_CHOICES = { look: ["notch", "pill"], mode: ["dark", "light", "system"] }
// The same ranges as the sliders in Settings.
const THEME_RANGES = { opacity: [20, 100], glassTint: [0, 100], height: [24, 48], idleWidth: [100, 320],
                       compactWidth: [160, 420], radius: [0, 20], ears: [0, 16] }

// The settings already call the mode "theme".
const themePref = key => key === "mode" ? "theme" : key

// One value of a theme, or the app's default when it isn't usable: themes come from strangers.
function themeValue(key, value, fallback) {
    if (typeof value !== typeof fallback)
        return fallback
    if (THEME_CHOICES[key])
        return THEME_CHOICES[key].includes(value) ? value : fallback
    if (THEME_RANGES[key])
        return isFinite(value) ? Math.max(THEME_RANGES[key][0], Math.min(THEME_RANGES[key][1], Math.round(value))) : fallback
    if (typeof value === "string" && key !== "background")
        return /^#[0-9a-f]{6}$/i.test(value) ? value.toLowerCase() : fallback
    return value
}

// theme.json as { name, author, look: { style, shape } }, or null when it can't be used. The
// background is still the picture's file name.
function parseTheme(text, defaults) {
    let raw
    try {
        raw = JSON.parse(text)
    } catch (e) {
        return null
    }
    // No "<": a label would read HTML in it, and could fetch a picture from the internet.
    const words = t => typeof t === "string" ? t.replace(/</g, "").trim().slice(0, 40) : ""
    const name = raw ? words(raw.name) : ""
    if (!name)
        return null
    const read = (group, keys) => {
        const from = raw[group] || {}, out = {}
        for (const k of keys)
            out[k] = themeValue(k, from[k], defaults[group][themePref(k)])
        return out
    }
    const look = { style: read("style", THEME_STYLE), shape: read("shape", THEME_SHAPE) }
    look.style.opacity = islandOpacity(look.style.opacity, look.style.translucent)
    return { name: name, author: words(raw.author), look: look }
}

function currentLook(prefs) {
    const look = { style: {}, shape: {} }
    for (const k of THEME_STYLE)
        look.style[k] = prefs.style[themePref(k)]
    for (const k of THEME_SHAPE)
        look.shape[k] = prefs.shape[k]
    look.style.opacity = islandOpacity(look.style.opacity, look.style.translucent)
    return look
}

// ThemeStore ends a picture's address with "?v=" and its time, so an updated picture is loaded again.
function samePicture(a, b) {
    return a.split("?")[0] === b.split("?")[0]
}

function sameLook(a, b) {
    const same = (x, y) => x === y || typeof x === "string" && x.startsWith("#") && x.toLowerCase() === String(y).toLowerCase()
    return THEME_STYLE.every(k => k === "background" ? samePicture(a.style[k], b.style[k]) : same(a.style[k], b.style[k])) && THEME_SHAPE.every(k => a.shape[k] === b.shape[k])
}

function applyLook(prefs, look) {
    for (const k of THEME_STYLE)
        prefs.style[themePref(k)] = look.style[k]
    for (const k of THEME_SHAPE)
        prefs.shape[k] = look.shape[k]
}

// Where a look of the user's own is kept before a theme replaces it: the "My look" in use, else a new one.
function myLookName(activeKey, themes) {
    const taken = key => themes.find(s => s.key === key)
    // Named by its folder: the name inside could have been edited, and would lead to another folder.
    const active = activeKey.match(/^own:my-look(?:-(\d+))?$/)
    if (active && taken(activeKey))
        return "My look" + (active[1] ? " " + active[1] : "")
    let n = 1
    while (taken("own:my-look" + (n > 1 ? "-" + n : "")))
        ++n
    return "My look" + (n > 1 ? " " + n : "")
}

// Puts a theme's own colours over the ones picked for the island; "" keeps those. On glass the surfaces stay as see-through as before.
function ownColors(t, over, glass) {
    if (!over.text && !over.dim && !over.card && !over.button)
        return t
    const faded = (c, a) => { const q = Qt.color(c); return Qt.rgba(q.r, q.g, q.b, a) }
    const on = (bg, c, a) => Qt.tint(bg, faded(c, a))
    const out = Object.assign({}, t)
    if (over.text) {
        out.windowText = out.text = out.brightText = over.text
        out.placeholderText = on(t.window, over.text, 0.68)
        out.mid = on(t.window, over.text, 0.55)
    }
    if (over.dim) {
        out.placeholderText = over.dim
        out.mid = on(t.window, over.dim, 0.8)
    }
    if (over.card) {
        out.base = glass ? faded(over.card, 0.09) : over.card
        out.alternateBase = glass ? faded(over.card, 0.14) : on(over.card, out.windowText, 0.05)
    }
    if (over.button) {
        out.button = glass ? faded(over.button, 0.19) : over.button
        out.dark = glass ? faded(over.button, 0.28) : on(over.button, out.windowText, 0.1)
    }
    return out
}

// How solid the glass is at the island's bottom edge. tint: 0 (clear) to 100 (dark).
// A low island is solid, like the notch; the glass appears as it grows.
function glassAlpha(tint, height) {
    const clear = Math.max(0, Math.min(1, (height - 60) / 120))
    // Squared, as the eye notices the first bit of tint on clear glass far more than the last.
    const bottom = 0.85 * Math.pow(Math.max(0, Math.min(100, tint)) / 100, 2)
    return 1 - (1 - bottom) * clear
}

// The island as a drop while it hides or shows. t runs from 0, gone into the top edge, to 1, its
// own shape (full: { w, h, r }): a drop stretches down out of the edge, then spreads with a small
// wobble. Played backwards it gathers into the drop and is drawn up again. The drop is sized by
// barHeight, so it stays small when full is the open panel.
function dropShape(t, full, barHeight) {
    // The share of t spent forming the drop, and its size next to the closed pill's height.
    const split = 0.45
    const bead = { w: barHeight * 0.7, h: barHeight * 1.35 }
    let w, h, k = 0
    if (t < split) {
        const out = 1 - Math.pow(1 - t / split, 3)
        w = bead.w * (0.4 + 0.6 * out)
        h = bead.h * out
    } else {
        k = (t - split) / (1 - split)
        // A spring that overshoots a little, eased in too, or the drop would jump wide at once.
        const u = Math.pow(k, 1.6)
        const spring = 1 + 2.2 * Math.pow(u - 1, 3) + 1.2 * Math.pow(u - 1, 2)
        w = bead.w + (full.w - bead.w) * spring
        h = bead.h + (full.h - bead.h) * spring
    }
    const round = Math.min(w, h) / 2
    return { w: w, h: h, r: round + (Math.min(full.r, round) - round) * k }
}

// Rows of the right-click menu on the pill. s: { dnd, hidden }.
function pillMenu(s) {
    return [
        s.dnd ? { key: "dnd-off", label: "Resume notifications", icon: "notifications" }
              : { key: "dnd-hour", label: "Pause notifications for 1 hour", icon: "notifications-disabled" },
        { key: "timers", label: "Timer", icon: "chronometer", minutes: [5, 10, 25] },
        s.hidden ? { key: "show", label: "Show the island", icon: "view-visible" }
                 : { key: "hide-hour", label: "Hide for 1 hour", icon: "view-hidden" },
        { key: "settings", label: "Settings", icon: "configure" }
    ]
}

// Height (3..14 px) of one of the pill's four level bars for a sound level of 0..1. Each bar has
// its own reach, swayed by phase so they don't move as one. Peaks are lifted (square root)
// since music rarely sits near full scale.
function barHeight(level, index, phase) {
    const reach = [0.85, 1.0, 0.92, 0.78][index % 4]
    const sway = 0.85 + 0.15 * Math.sin(phase + index * 1.7)
    const v = Math.sqrt(Math.max(0, Math.min(1, level))) * reach * sway
    return 3 + Math.round(v * 11 * 10) / 10
}

// --- Lyrics (LRCLIB, the last choice) ---

// The exact lookup: LRCLIB matches title, artist and length (within a couple of seconds).
function lyricsGetUrl(artist, title, album, lengthUs) {
    let url = "https://lrclib.net/api/get?artist_name=" + encodeURIComponent(artist || "") + "&track_name=" + encodeURIComponent(title || "")
    if (album)
        url += "&album_name=" + encodeURIComponent(album)
    if (lengthUs > 0)
        url += "&duration=" + Math.round(lengthUs / 1e6)
    return url
}

// The fallback when the exact lookup finds nothing: a looser search.
function lyricsSearchUrl(artist, title) {
    return "https://lrclib.net/api/search?artist_name=" + encodeURIComponent(artist || "") + "&track_name=" + encodeURIComponent(searchTitle(title))
}

// The best search result: same artist and title, length within 10 s when known, timed lyrics first.
function pickLyrics(results, artist, title, lengthUs) {
    const a = coverWords(artist)
    const t = coverBaseTitle(title)
    const len = lengthUs > 0 ? lengthUs / 1e6 : 0
    let best = null
    let bestScore = -1
    for (const r of results || []) {
        const ra = coverWords(r.artistName)
        if (!a || !ra || !(ra.includes(a) || a.includes(ra)) || coverBaseTitle(r.trackName) !== t)
            continue
        if (!r.syncedLyrics && !r.plainLyrics && !r.instrumental)
            continue
        const off = len > 0 && r.duration > 0 ? Math.abs(r.duration - len) : 0
        if (off > 10)
            continue
        const score = (r.syncedLyrics ? 100 : 0) + (r.plainLyrics ? 10 : 0) - off
        if (score > bestScore) {
            best = r
            bestScore = score
        }
    }
    return best
}

// "[01:02.50]Words" lines -> [{ ms, text }] by time. A line may carry several time tags;
// tags like [ar:...] and lines without a time are skipped.
function parseLrc(text) {
    const out = []
    const tag = /\[(\d+):(\d{1,2})(?:[.:](\d{1,3}))?\]/g
    for (const raw of String(text || "").split(/\r?\n/)) {
        const times = []
        let m
        let last = 0
        tag.lastIndex = 0
        while ((m = tag.exec(raw)) !== null) {
            const frac = m[3] ? Number((m[3] + "00").slice(0, 3)) : 0
            times.push(Number(m[1]) * 60000 + Number(m[2]) * 1000 + frac)
            last = tag.lastIndex
        }
        if (!times.length)
            continue
        const words = raw.slice(last).trim()
        for (const ms of times)
            out.push({ ms: ms, text: words })
    }
    return out.sort((x, y) => x.ms - y.ms)
}

// --- Word-timed lyrics (BetterLyrics, lrc.red, QQ Music), the same sources Spotifry asks ---
// Their lines are { ms, text, words: [{ ms, end, text }] }; each word keeps the space after it.

// Every lyrics source, best first, as listed in Settings; the first three are asked together.
var lyricSources = [
    { key: "betterlyrics", label: "BetterLyrics", note: "word by word" },
    { key: "lrcred", label: "lrc.red", note: "word by word" },
    { key: "qq", label: "QQ Music", note: "word by word, a big catalogue" },
    { key: "lrclib", label: "LRCLIB", note: "line by line, the last choice" }
]

function wordLyricsQuery(artist, title, lengthUs) {
    return "?s=" + encodeURIComponent(searchTitle(title)) + "&a=" + encodeURIComponent(artist || "")
        + (lengthUs > 0 ? "&d=" + Math.round(lengthUs / 1e6) : "")
}
function betterLyricsUrl(artist, title, lengthUs) {
    return "https://lyrics-api.boidu.dev/getLyrics" + wordLyricsQuery(artist, title, lengthUs)
}
function qqLyricsUrl(artist, title, lengthUs) {
    return "https://lyrics-api.boidu.dev/qq/getLyrics" + wordLyricsQuery(artist, title, lengthUs)
}
function lrcRedSearchUrl(artist, title) {
    return "https://lrc.red/search.json?q=" + encodeURIComponent(searchTitle(title) + " " + (artist || ""))
}
function lrcRedTtmlUrl(isrc) {
    return "https://lrc.red/s/" + encodeURIComponent(isrc) + ".ttml"
}

// lrc.red's search is free text: a hit counts only with the same title and artist, a real
// recording code and a length within 3 s; the nearest in length wins.
// ponytail: no check for version words (live, remix) in the title; the length check covers most.
function pickLrcRed(hits, artist, title, lengthUs) {
    const a = coverWords(artist)
    const t = coverBaseTitle(title)
    const len = lengthUs > 0 ? lengthUs / 1e6 : 0
    let best = ""
    let bestOff = Infinity
    for (const h of hits || []) {
        const ha = coverWords(h.artist)
        if (!/^[A-Z]{2}[A-Z0-9]{3}\d{7}$/.test(h.isrc || "") || coverBaseTitle(h.title) !== t)
            continue
        if (!a || !ha || !(ha.includes(a) || a.includes(ha)))
            continue
        const off = len > 0 && h.duration > 0 ? Math.abs(h.duration - len) : 0
        if (off <= 3 && off < bestOff) {
            best = h.isrc
            bestOff = off
        }
    }
    return best
}

function unescapeXml(s) {
    return String(s).replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&quot;/g, "\"")
        .replace(/&apos;/g, "'").replace(/&#39;/g, "'").replace(/&amp;/g, "&")
}

// "1:02.345", "62.345" or "1:01:02.3" to ms; null when it isn't a time.
function ttmlTime(attrs, name) {
    const m = new RegExp("\\b" + name + "=\"([^\"]*)\"").exec(attrs)
    if (!m)
        return null
    let s = 0
    for (const part of m[1].split(":")) {
        const n = Number(part)
        if (isNaN(n))
            return null
        s = s * 60 + n
    }
    return Math.round(s * 1000)
}

// Apple Music's TTML (BetterLyrics, lrc.red): a <p> per line, a <span> per word or syllable
// (spans with no space between are one word). Background singing and translations are left out.
function parseTtml(ttml) {
    let body = String(ttml || "").split("<body")[1]
    if (!body)
        return []
    body = body.replace(/<span[^>]*ttm:role="x-(bg|translation|roman)[^"]*"[^>]*>(?:\s*<span[^>]*>[^<]*<\/span>)*[^<]*<\/span>/g, "")
    const out = []
    const pRe = /<p\b([^>]*)>([\s\S]*?)<\/p>/g
    let p
    while ((p = pRe.exec(body)) !== null) {
        const at = ttmlTime(p[1], "begin")
        if (at === null)
            continue
        const words = []
        const sRe = /<span\b([^>]*)>([^<]*)<\/span>(\s*)/g
        let s
        while ((s = sRe.exec(p[2])) !== null) {
            const start = ttmlTime(s[1], "begin")
            if (start === null)
                continue
            const end = ttmlTime(s[1], "end")
            words.push({ ms: start, end: end === null ? start : end, text: unescapeXml(s[2]) + (s[3] ? " " : "") })
        }
        const text = (words.length ? words.map(w => w.text).join("") : unescapeXml(p[2].replace(/<[^>]+>/g, ""))).trim()
        if (text)
            out.push(words.length ? { ms: at, text: text, words: words } : { ms: at, text: text })
    }
    return out.sort((x, y) => x.ms - y.ms)
}

// QQ Music's karaoke format inside an XML wrapper: "[lineMs,lengthMs]word(ms,length) word(...)".
// Credit lines ("Lyrics by：…") and the title line are dropped. Plain "[mm:ss.xx]" lines are
// used as they are, timed by line.
function parseQrc(raw) {
    const m = /LyricContent="([^"]*)"/.exec(String(raw || ""))
    const body = m ? unescapeXml(m[1]) : String(raw || "")
    const out = []
    for (const src of body.split(/\r?\n/)) {
        const lm = /^\[(\d+),(\d+)\](.*)$/.exec(src.trim())
        if (!lm)
            continue
        const words = []
        const re = /([\s\S]*?)\((\d+),(\d+)\)/g
        let w
        while ((w = re.exec(lm[3])) !== null)
            if (w[1])
                words.push({ ms: Number(w[2]), end: Number(w[2]) + Number(w[3]), text: w[1] })
        const text = words.map(x => x.text).join("").trim()
        // Credits ("Lyrics by：…") come before the first sung line.
        if (!text || (!out.length && text.indexOf("：") >= 0) || (lm[1] === "0" && text.indexOf(" - ") >= 0))
            continue
        out.push({ ms: Math.min(Number(lm[1]), words[0].ms), text: text, words: words })
    }
    return out.length ? out.sort((x, y) => x.ms - y.ms) : parseLrc(body)
}

// --- Lyrics motion, the numbers from Spotifry's lyrics page (LyricsMotion.kt) ---

// A line starts growing FOCUS_LEAD_MS before it's sung and takes FOCUS_MS to get there.
var LYRIC_FOCUS_LEAD_MS = 240
var LYRIC_FOCUS_MS = 500
// The page waits this long after a line starts, then moves in a chain: each lower line
// LYRIC_STAGGER_MS after the one above, at most LYRIC_CHAIN_LINES deep, over LYRIC_TRAVEL_MS.
var LYRIC_SCROLL_DELAY_MS = 100
var LYRIC_TRAVEL_MS = 860
var LYRIC_STAGGER_MS = 95
var LYRIC_CHAIN_LINES = 6

function smooth01(x) {
    const t = Math.max(0, Math.min(1, x))
    return t * t * (3 - 2 * t)
}

// Where the focus is, in lines: -1 before the first, then easing to 0, 1, 2… as each line's turn
// comes, so it never jumps and the next line has grown a little by the time it's sung.
function lyricFocus(lines, ms) {
    let c = -1
    for (const l of lines || []) {
        if (l.ms - LYRIC_FOCUS_LEAD_MS >= ms)
            break
        c += smooth01((ms - (l.ms - LYRIC_FOCUS_LEAD_MS)) / LYRIC_FOCUS_MS)
    }
    return c
}

// How far through a word the song is: 0 before it, 1 at its end.
function wordSweep(ms, w) {
    if (ms < w.ms)
        return 0
    return w.end <= w.ms ? 1 : Math.min(1, (ms - w.ms) / (w.end - w.ms))
}

// 0..1: a word lifts as it's sung, stays up and settles 500 ms after it ends.
function wordRise(ms, w) {
    if (ms < w.ms)
        return 0
    return smooth01((ms - w.ms) / 250) * (1 - smooth01((ms - Math.max(w.end, w.ms)) / 500))
}

// A line without word times lights as a whole over 300 ms.
function lineLight(ms, line) {
    return smooth01((ms - line.ms) / 300)
}

function lyricTable(d, xs, ys) {
    if (d <= xs[0])
        return ys[0]
    for (let k = 1; k < xs.length; ++k)
        if (d <= xs[k])
            return ys[k - 1] + (ys[k] - ys[k - 1]) * (d - xs[k - 1]) / (xs[k] - xs[k - 1])
    return ys[ys.length - 1]
}

// Opacity of words not yet sung, d lines from the focus (negative: behind it). Lower than
// Spotifry's, which sits on a coloured page: on the island's dark panel its values hid the sweep.
function unlitAlpha(d) {
    return d >= 0 ? lyricTable(d, [0, 1, 2, 3, 4], [0.45, 0.40, 0.34, 0.28, 0.24])
                  : lyricTable(d, [-3, -2, -1, 0], [0.24, 0.28, 0.34, 0.45])
}
// Opacity of sung words: full on the focus line, dimming as it falls behind.
function litAlpha(d) {
    return d >= 0 ? 1 : lyricTable(d, [-3, -2, -1, 0], [0.24, 0.28, 0.40, 1])
}
// The focus line is 10% bigger, easing back as the focus moves on.
function focusScale(d) {
    return 1 + 0.1 * (1 - Math.min(1, Math.abs(d)))
}

// How long line i waits before moving when the page goes from line prev to now.
function chainDelayMs(i, prev, now) {
    const behind = now >= prev ? i - prev : prev - i
    return Math.max(0, Math.min(LYRIC_CHAIN_LINES, behind)) * LYRIC_STAGGER_MS
}
// A move of one to three lines chains; the first one, a seek or a skip just jumps.
function lyricChains(prev, now) {
    const n = Math.abs(now - prev)
    return prev >= 0 && n >= 1 && n <= 3
}

// Index of the line being sung at ms: the last one that has started, or -1 before the first.
function lyricLine(lines, ms) {
    let lo = 0, hi = lines.length - 1, found = -1
    while (lo <= hi) {
        const mid = (lo + hi) >> 1
        if (lines[mid].ms <= ms) {
            found = mid
            lo = mid + 1
        } else {
            hi = mid - 1
        }
    }
    return found
}

// The words to show on the pill at ms: the line being sung, or the last one that had words
// (an instrumental gap keeps the line before it), or "" before the first words.
function lyricTextAt(lines, ms) {
    if (!lines || !lines.length)
        return ""
    for (let i = lyricLine(lines, ms); i >= 0; --i) {
        const words = String(lines[i].text || "").trim()
        if (words)
            return words
    }
    return ""
}

// a: the alert itself, for kinds whose size depends on it (a notification with buttons is taller).
function alertSize(kind, barHeight, radius, a) {
    if (kind === "notification" && a && a.buttons && a.buttons.length > 0)
        return { w: 400, h: 100, r: 24 }
    if (kind === "notification" || kind === "job")
        return { w: 400, h: 64, r: 22 }
    if (kind === "device")
        return { w: 330, h: 72, r: 24 }
    if (["privacy", "internet", "disk", "event", "quake", "vpn", "memory", "heat"].includes(kind))
        return { w: 330, h: barHeight, r: radius }
    return { w: 300, h: barHeight, r: radius }
}

// Whether an alert may come in front of a full-screen app.
// f: { levels, jobs, privacy, devices, power, prayer, allNotifications, urgent: [keys] }
function fullScreenAllowed(a, f) {
    switch (a.kind) {
    case "volume":
    case "brightness":
    case "capslock":
    case "numlock": return !!f.levels
    case "job": return !!f.jobs
    case "privacy": return !!f.privacy
    case "device": return !!f.devices
    case "power": return !!f.power
    case "prayer":
    case "prayerSoon": return !!f.prayer
    case "notification": return !!f.allNotifications || a.urgency === 2 || toList(f.urgent).includes(notifKey(a))
    default: return true
    }
}

// One internet check came back: ok when the test page loaded. fails counts misses in a row; two
// before "down", so one lost request right after waking from sleep stays quiet. alert: "down", "up" or "".
function netCheck(fails, ok) {
    if (ok)
        return { fails: 0, alert: fails >= 2 ? "up" : "" }
    return { fails: fails + 1, alert: fails + 1 === 2 ? "down" : "" }
}

// Warns once when value reaches high, and again only after it went back under low.
function levelCheck(value, warned, high, low) {
    if (value >= high)
        return { warned: true, alert: !warned }
    return { warned: warned && value >= low, alert: false }
}

// Drive: at 90% used, again after it went under 85%.
function diskCheck(used, warned) {
    return levelCheck(used, warned, 90, 85)
}

// Sound that only you hear: Bluetooth audio, or headphones and headsets by sink, port or form factor.
function privateOutput(name, port, formFactor) {
    return /^bluez_output/.test(name || "") || /headphone|headset/i.test((name || "") + " " + (port || ""))
        || formFactor === "headphone" || formFactor === "headset"
}

// The first timed event starting within 5 minutes that hasn't had its reminder yet.
// events: CalendarSource.upNext() maps; fired: ids already shown. Returns { id, title, link, minutes } or null.
function eventReminder(events, now, fired) {
    for (const e of events || []) {
        if (e.allDay)
            continue
        const start = new Date(e.start).getTime()
        const id = (e.title || "") + "@" + start
        const left = start - now
        if (left > 0 && left <= 5 * 60000 && !fired.includes(id))
            return { id: id, title: e.title || "Event", link: e.link || "", minutes: Math.max(1, Math.round(left / 60000)) }
    }
    return null
}

function distanceKm(lat1, lon1, lat2, lon2) {
    const rad = Math.PI / 180
    const a = Math.pow(Math.sin((lat2 - lat1) * rad / 2), 2)
        + Math.cos(lat1 * rad) * Math.cos(lat2 * rad) * Math.pow(Math.sin((lon2 - lon1) * rad / 2), 2)
    return 6371 * 2 * Math.asin(Math.sqrt(a))
}

// shortcut: how far people feel a quake, by magnitude only (depth ignored); tune if alerts come too often or too rarely.
function quakeRadiusKm(magnitude) {
    return magnitude >= 6 ? 500 : magnitude >= 5 ? 300 : 100
}

// "Pusat gempa berada di darat 15 km Utara Tanggamus" -> "Tanggamus"; BMKG's text as is otherwise.
function quakePlace(wilayah) {
    const m = /\d+\s*km\s+(?:(?:barat|timur)\s+(?:laut|daya)|utara|selatan|barat|timur|tenggara)\s+(.+)$/i.exec(wilayah || "")
    return m ? m[1].trim() : (wilayah || "")
}

// New earthquakes near you from BMKG's felt list: from the last 30 minutes,
// not shown yet, and close enough to feel. Returns [{ id, magnitude, km, place }].
function nearbyQuakes(list, lat, lon, now, fired) {
    const out = []
    for (const q of list || []) {
        const t = Date.parse(q.DateTime)
        if (!t || now - t > 30 * 60000 || fired.includes(q.DateTime))
            continue
        const c = String(q.Coordinates || "").split(",").map(Number)
        const magnitude = parseFloat(q.Magnitude)
        if (c.length !== 2 || isNaN(c[0]) || isNaN(c[1]) || isNaN(magnitude))
            continue
        const km = distanceKm(lat, lon, c[0], c[1])
        if (km <= quakeRadiusKm(magnitude))
            out.push({ id: q.DateTime, magnitude: magnitude, km: Math.round(km), place: quakePlace(q.Wilayah) })
    }
    return out
}

// Apps in after that weren't in before, e.g. ones that just started recording.
function newApps(before, after) {
    return after.filter(name => !before.includes(name))
}

// Discord and other WebRTC apps name their audio "WEBRTC VoiceEngine", so those fall back to the program's own name.
function streamAppName(s) {
    const props = (s && s.properties) || {}
    const clientProps = (s && s.client && s.client.properties) || {}
    const name = (s && s.client && s.client.name) || props["application.name"] || ""
    if (/webrtc/i.test(name))
        return props["application.process.binary"] || clientProps["application.process.binary"] || name
    return name
}

// Apps recording from a microphone, leaving out the island's own level meter and Plasma's.
function recordingApps(streams) {
    const names = []
    for (const s of streams) {
        if (s.virtualStream)
            continue
        const name = streamAppName(s)
        if (name && name !== "dynamic-island" && name !== "plasmashell" && !names.includes(name))
            names.push(name)
    }
    return names
}

function privacyText(mic, camera) {
    const parts = []
    if (mic.length)
        parts.push("Microphone: " + mic.join(", "))
    if (camera.length)
        parts.push("Camera: " + camera.join(", "))
    return parts.join(" · ")
}

// Jobs are the progress reports apps send to Plasma's job tracker; each update carries only what changed.
function jobMerge(job, props, nowMs) {
    const next = Object.assign({ startMs: nowMs }, job, props)
    if (next.percent !== undefined)
        next.percent = Math.max(0, Math.min(100, Number(next.percent) || 0))
    return next
}

// Local paths come in raw, so only URLs drop their query and get decoded.
function lastSegment(s) {
    let path = String(s || "")
    const url = /^[a-z]+:\/\//i.test(path)
    if (url)
        path = path.split(/[?#]/)[0]
    const last = path.replace(/\/+$/, "").split("/").pop() || ""
    try {
        return url ? decodeURIComponent(last) : last
    } catch (e) {
        return last
    }
}

// An extraction's destination is a folder, so it is named after its archive instead.
function jobName(job) {
    const first = job.title === "Extracting Files" ? [job.descriptionValue1, job.descriptionValue2] : [job.descriptionValue2, job.descriptionValue1]
    return lastSegment(first[0]) || lastSegment(first[1]) || job.title || "File"
}

function jobVerb(job) {
    const folder = lastSegment(job.destUrl)
    return job.title === "Copying" && folder ? "Copying to " + folder : job.title || ""
}

function jobTimeLeft(job) {
    if (!(job.speed > 0) || !(job.totalBytes > 0) || job.processedBytes === undefined)
        return ""
    const secs = Math.ceil((job.totalBytes - job.processedBytes) / job.speed)
    if (secs < 60)
        return Math.max(1, secs) + " s"
    const mins = Math.ceil(secs / 60)
    return mins < 60 ? mins + " min" : Math.floor(mins / 60) + " h " + (mins % 60) + " min"
}

// Jobs younger than 2 s are left out: a rename or a small copy would only flicker.
function jobsSummary(jobs, nowMs) {
    const shown = Object.values(jobs).filter(j => nowMs - j.startMs >= 2000).sort((a, b) => a.startMs - b.startMs)
    if (!shown.length)
        return { shown: [], count: 0, percent: 0 }
    const bytes = shown.every(j => j.totalBytes > 0)
    const percent = bytes ? shown.reduce((a, j) => a + (j.processedBytes || 0), 0) / shown.reduce((a, j) => a + j.totalBytes, 0) * 100
                          : shown.reduce((a, j) => a + (j.percent || 0), 0) / shown.length
    return { shown: shown, count: shown.length, percent: Math.round(percent) }
}

var JOB_DONE = { "Downloading": "Downloaded", "Copying": "Copied", "Moving": "Moved", "Extracting Files": "Extracted" }
var JOB_FAIL = { "Downloading": "Download failed", "Copying": "Copy failed", "Moving": "Move failed", "Extracting Files": "Extraction failed" }

function jobDoneTitle(job) {
    return JOB_DONE[job.title] || job.title || ""
}

function jobFailTitle(job) {
    return JOB_FAIL[job.title] || (job.title || "Job") + " failed"
}

function formatSize(bytes) {
    if (bytes >= 1e9)
        return (bytes / 1e9).toFixed(1) + " GB"
    return bytes >= 1e6 ? Math.round(bytes / 1e6) + " MB" : Math.round(bytes / 1e3) + " KB"
}

// "On for 25 min", "On for 5 h", "On for 1 day"
function uptimeText(seconds) {
    const days = Math.floor(seconds / 86400)
    if (days >= 1)
        return "On for " + days + (days === 1 ? " day" : " days")
    const hours = Math.floor(seconds / 3600)
    return hours >= 1 ? "On for " + hours + " h" : "On for " + Math.floor(seconds / 60) + " min"
}

// Transfer speed, "—" when unknown (negative).
function rateText(bytesPerSecond) {
    if (bytesPerSecond < 0)
        return "—"
    return bytesPerSecond >= 1e6 ? (bytesPerSecond / 1e6).toFixed(1) + " MB/s"
        : Math.round(bytesPerSecond / 1e3) + " KB/s"
}

// "4 h 10" or "40 min": a minute count as a short duration, without the word after it.
function durationText(minutes) {
    if (minutes < 60)
        return minutes + " min"
    const rest = minutes % 60
    return Math.floor(minutes / 60) + " h" + (rest ? " " + rest : "")
}

// Battery summary joined with " · ": percent, watts (hidden when 0 or less), time left or to full.
function batteryLine(percent, charging, watts, minutes) {
    const parts = [percent + "%"]
    if (watts > 0)
        parts.push(watts.toFixed(1) + " W")
    if (minutes >= 0)
        parts.push(charging ? "full in " + durationText(minutes) : durationText(minutes) + " left")
    else if (charging)
        parts.push("plugged in")
    return parts.join(" · ")
}

// Gigabytes as a number: whole when within 0.05 of a whole number or from 100, else one decimal.
function gb(bytes) {
    const g = bytes / 1e9
    return g < 99.95 && Math.abs(g - Math.round(g)) >= 0.05 ? g.toFixed(1) : String(Math.round(g))
}

// Notification history. Plasma's own parts count as System; anything without a desktop entry
// (notify-send, scripts) is Others and is told apart by its app name.
var SYSTEM_ENTRIES = ["org.kde.plasmashell", "org.kde.kdeconnect.daemon", "org.kde.kdeconnect.app", "org.kde.discover",
    "org.kde.discover.notifier", "org.kde.powerdevil", "org.kde.kded6", "org.kde.kwin", "org.kde.kscreen",
    "org.kde.bluedevil", "org.kde.plasma.networkmanagement", "org.freedesktop.network-manager-applet"]
var HISTORY_MAX = 200

function notifKind(n) {
    if (!n.desktopEntry)
        return "others"
    return SYSTEM_ENTRIES.includes(n.desktopEntry) ? "system" : "apps"
}

function notifKey(n) {
    return n.desktopEntry || "app:" + n.app
}

// h: { save, system, apps, others, off: [keys] }
function historyAllowed(n, h) {
    return !!h.save && !!h[notifKind(n)] && !toList(h.off).includes(notifKey(n))
}

// Plasma's ids aren't tracked, so an update replaces the newest row from the same app.
function historyAdd(items, n, nowMs, days) {
    const key = notifKey(n)
    const at = n.replaces > 0 ? items.findIndex(r => r.key === key) : -1
    const row = at >= 0
        ? Object.assign({}, items[at], { title: n.title, body: n.body, icon: n.icon, time: nowMs, seen: false })
        : { id: nowMs + "-" + Math.random().toString(36).slice(2, 8), key: key, app: n.app, desktopEntry: n.desktopEntry, icon: n.icon,
            origin: n.origin || "", title: n.title, body: n.body, time: nowMs, seen: false }
    return historyPrune([row].concat(items.filter((r, i) => i !== at)), nowMs, days)
}

function historyPrune(items, nowMs, days) {
    return items.filter(r => nowMs - r.time <= days * 86400000).slice(0, HISTORY_MAX)
}

function isNewItem(item, lastSeen) {
    return !item.seen && item.time > lastSeen
}

function newCount(items, lastSeen) {
    return items.filter(r => isNewItem(r, lastSeen)).length
}

// Items are newest first, so groups come out ordered by their newest row.
function historyGroups(items) {
    const groups = []
    const byKey = {}
    for (const r of items) {
        if (!byKey[r.key]) {
            byKey[r.key] = { key: r.key, app: r.app, icon: r.icon, rows: [] }
            groups.push(byKey[r.key])
        }
        byKey[r.key].rows.push(r)
    }
    return groups
}

// The apps seen so far are kept as JSON text in the config, like quick links.
function parseKnownApps(json) {
    try {
        const list = JSON.parse(json || "[]")
        return Array.isArray(list) ? list.filter(a => a && a.key) : []
    } catch (e) {
        return []
    }
}

// The apps listed in Settings; Others have no desktop entry, so they get only the kind switch.
function rememberApp(apps, n) {
    const kind = notifKind(n)
    const key = notifKey(n)
    if (kind === "others" || apps.some(a => a.key === key))
        return apps
    return apps.concat([{ key: key, name: n.app, icon: n.icon, kind: kind }])
}
