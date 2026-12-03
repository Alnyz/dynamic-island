import QtQuick
import QtCore
import QtTest
import "../qml"

TestCase {
    id: tc
    name: "PrayerSource"

    property string file: StandardPaths.writableLocation(StandardPaths.TempLocation) + "/island-prayer-test-" + Date.now() + ".conf"
    property bool failing: false
    readonly property var forecast: ({
        current: { temperature_2m: 30, weather_code: 1 },
        daily: { temperature_2m_max: [32], temperature_2m_min: [24] },
        hourly: { time: [], temperature_2m: [] }
    })
    function fakeFetch(url, done) {
        if (failing)
            done("network down", null)
        else
            done(null, url.indexOf("geojs") >= 0 ? { city: "Jakarta", country_code: "ID", latitude: "-6.21", longitude: "106.84" } : forecast)
    }

    Component { id: prefsComp; Prefs {} }
    Component { id: weatherComp; WeatherSource { fetch: tc.fakeFetch; autoRefresh: false } }
    Component { id: sourceComp; PrayerSource {} }

    function make(city) {
        const prefs = createTemporaryObject(prefsComp, tc, { location: tc.file + "-" + Math.random() })
        prefs.prayer.lastPlace = ""
        if (city) {
            prefs.weather.latitude = -6.17806
            prefs.weather.longitude = 106.63
            prefs.weather.country = "ID"
            prefs.weather.city = "Tangerang"
        }
        const weather = createTemporaryObject(weatherComp, tc, {
            override: city ? { latitude: prefs.weather.latitude, longitude: prefs.weather.longitude, city: prefs.weather.city, country: prefs.weather.country } : null
        })
        weather.refresh()
        return createTemporaryObject(sourceComp, tc, { prefs: prefs, weather: weather })
    }

    function init() { failing = false }

    function test_picked_city() {
        const s = make(true)
        compare(s.day(0).length, 5)
        compare(s.place.lon, 106.63)
        compare(s.method, "kemenag")
    }

    function test_picked_city_without_internet() {
        failing = true
        const s = make(true)
        compare(s.day(0).length, 5)
        compare(s.place.lon, 106.63)
        compare(s.method, "kemenag")
    }

    function test_found_automatically() {
        const s = make(false)
        compare(s.day(0).length, 5)
        compare(s.place.lon, 106.84)
    }

    function test_nothing_known_yet() {
        failing = true
        const s = make(false)
        compare(s.day(0), [])
    }
}
