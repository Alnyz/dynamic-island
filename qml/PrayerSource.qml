import QtQuick
import "logic.js" as L

// Today's and tomorrow's prayers for the place and method in Settings.
QtObject {
    id: source

    required property var prefs
    // A WeatherSource: its place is where the prayer times are for.
    required property var weather

    // A city picked in Settings, else the weather's place found by IP, else the last one known
    // (for a start without internet).
    readonly property var place: {
        if (prefs.weather.city !== "")
            return { lat: prefs.weather.latitude, lon: prefs.weather.longitude, country: prefs.weather.country || weather.country }
        if (!isNaN(weather.latitude))
            return { lat: weather.latitude, lon: weather.longitude, country: weather.country }
        try {
            const p = JSON.parse(prefs.prayer.lastPlace)
            return { lat: Number(p.lat), lon: Number(p.lon), country: p.country || "" }
        } catch (e) {
            return { lat: NaN, lon: NaN, country: "" }
        }
    }
    readonly property string method: prefs.prayer.method === "auto" ? L.prayerMethodFor(place.country) : prefs.prayer.method

    function day(offset) {
        const now = new Date()
        const ms = new Date(now.getFullYear(), now.getMonth(), now.getDate() + offset).getTime()
        return L.prayerTimes(ms, place.lat, place.lon, -new Date(ms).getTimezoneOffset(), method, L.toList(prefs.prayer.adjust).map(Number))
    }
    function next(nowMs) { return L.nextPrayer(day(0), day(1), nowMs) }
}
