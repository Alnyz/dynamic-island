import QtQuick
import "weather.js" as W

QtObject {
    id: source

    // {latitude, longitude, city, country} from the config file, or null to locate by IP.
    property var override: null
    property bool fahrenheit: false
    property bool autoRefresh: true
    property var fetch: function(url, done) {
        const xhr = new XMLHttpRequest()
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE)
                return
            if (xhr.status !== 200) {
                done("HTTP " + xhr.status, null)
                return
            }
            try {
                done(null, JSON.parse(xhr.responseText))
            } catch (e) {
                done(String(e), null)
            }
        }
        xhr.open("GET", url)
        xhr.send()
    }

    property bool ok: false
    property real temperature: NaN
    property real high: NaN
    property real low: NaN
    property int code: -1
    property string city: ""
    // Where the forecast is for, for the link to a full forecast; NaN until known.
    property real latitude: NaN
    property real longitude: NaN
    // ISO country code of the place, "" until known.
    property string country: ""
    // Sent once a forecast loads, with the whole place set (the properties change one by one).
    signal located(real lat, real lon, string countryCode)
    readonly property string forecastUrl: isNaN(latitude) ? "" : W.forecastUrl(latitude, longitude)
    // [{hour: "17", temperature: 31}, ...] for the next 5 hours.
    property var hours: []
    readonly property bool retryScheduled: retry.running

    onOverrideChanged: refresh()
    onFahrenheitChanged: refresh()

    // Bumped on each refresh; an answer for an older one is dropped. At startup the settings load one
    // by one, so a request for the city at 0, 0 can still be on its way when the real one is sent.
    property int request: 0

    function refresh() {
        const id = ++request
        if (override) {
            loadForecast(override.latitude, override.longitude, override.city, override.country || "", id)
            return
        }
        fetch("https://get.geojs.io/v1/ip/geo.json", function(err, geo) {
            if (id !== request)
                return
            if (err || !geo) {
                failed()
                return
            }
            const lat = Number(geo.latitude), lon = Number(geo.longitude), cc = geo.country_code || ""
            if (geo.city) {
                loadForecast(lat, lon, geo.city, cc, id)
                return
            }
            // Some IP ranges come without a city; name the place from its coordinates instead.
            fetch(W.placeUrl(lat, lon), function(err2, place) {
                if (id === request)
                    loadForecast(lat, lon, W.placeName(err2 ? null : place, geo), cc, id)
            })
        })
    }

    function loadForecast(lat, lon, place, countryCode, id) {
        const url = "https://api.open-meteo.com/v1/forecast?latitude=" + lat + "&longitude=" + lon
                  + "&current=temperature_2m,weather_code&daily=temperature_2m_max,temperature_2m_min&timezone=auto&forecast_days=1&hourly=temperature_2m&forecast_hours=6"
                  + (fahrenheit ? "&temperature_unit=fahrenheit" : "")
        fetch(url, function(err, data) {
            if (id !== request)
                return
            if (err || !data || !data.current || !data.daily) {
                failed()
                return
            }
            temperature = Math.round(data.current.temperature_2m)
            code = data.current.weather_code
            high = Math.round(data.daily.temperature_2m_max[0])
            low = Math.round(data.daily.temperature_2m_min[0])
            hours = W.nextHours(data.hourly, 5)
            city = place
            country = countryCode || ""
            latitude = lat
            longitude = lon
            ok = true
            retry.stop()
            if (country || !override || !override.city) {
                located(lat, lon, country)
                return
            }
            // A city picked before countries were kept: look its country up once.
            fetch("https://geocoding-api.open-meteo.com/v1/search?count=1&name=" + encodeURIComponent(override.city), function(err2, found) {
                if (id !== request)
                    return
                const hit = !err2 && found && found.results && found.results.length ? found.results[0] : null
                country = hit && hit.country_code ? hit.country_code : ""
                located(lat, lon, country)
            })
        })
    }

    function failed() {
        ok = false
        if (!retry.running)
            retry.start()
    }

    // One quick retry after a failure (e.g. Wi-Fi still connecting after login).
    property Timer retry: Timer {
        interval: 60000
        onTriggered: source.refresh()
    }

    property Timer refresher: Timer {
        interval: 30 * 60 * 1000
        repeat: true
        triggeredOnStart: true
        running: source.autoRefresh
        onTriggered: source.refresh()
    }
}
