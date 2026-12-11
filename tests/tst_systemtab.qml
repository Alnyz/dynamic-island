import QtQuick
import QtTest
import "../qml"

Item {
    id: stage
    width: 860
    height: 340

    Component {
        id: fakeComp
        QtObject {
            property int cpuPercent: 34
            property int cpuTemp: 78
            property var useHistory: [10, 30, 60, 34]
            property var tempHistory: [60, 70, -1, 78]
            property int threads: 16
            property real clockGHz: 3.8
            property real uptimeSeconds: 273600
            property real memUsed: 11.2e9
            property real memTotal: 15.6e9
            property int gpuPercent: 12
            property int gpuTemp: 61
            property real diskFree: 54e9
            property real diskTotal: 473e9
            property int batteryPercent: 82
            property bool charging: false
            property real batteryWatts: 9.4
            property int batteryMinutes: 250
            property real rxRate: 1.4e6
            property real txRate: 86e3
            property string networkName: "MyRepublic-5G"
            property bool hasMonitor: true
            property var topApps: [
                { key: "app:brave", name: "Brave", icon: "brave", cpu: 18, memory: 3.1e9, quittable: true },
                { key: "app:spotify", name: "Spotify", icon: "spotify", cpu: 4, memory: 5e8, quittable: true },
                { key: "desktop:plasmashell", name: "Desktop shell", icon: "plasma", cpu: -1, memory: 2e8, quittable: false }
            ]
            property int samples: 0
            property int resets: 0
            property var quit
            function sample() { samples++ }
            function quitApp(k) { quit = k; return true }
            function reset() { resets++ }
            function refreshNetworkName() {}
            function openMonitor() {}
        }
    }
    Component {
        id: tabComp
        SystemTab { width: 824; height: 306 }
    }

    TestCase {
        name: "SystemTab"
        when: windowShown

        function make(props) {
            const stats = createTemporaryObject(fakeComp, stage)
            for (const k in props)
                stats[k] = props[k]
            const t = tabComp.createObject(stage, { stats: stats })
            made.push(t)
            return { stats, t }
        }
        // The tab goes before its stats, as in the app, so reset() has something to call.
        property var made: []
        function cleanup() {
            for (const t of made)
                t.destroy()
            made = []
        }
        function find(t, name) { return findChild(t, name) }
        function texts(item, out) {
            if (item.visible && item.text !== undefined)
                out.push(item.text)
            for (const c of item.children)
                texts(c, out)
            return out
        }

        function test_samples_while_open() {
            const { stats, t } = make({})
            compare(stats.samples, 1)
            tryVerify(() => stats.samples >= 2, 3000)
            t.destroy()
            made = []
            tryCompare(stats, "resets", 1)
        }

        function test_first_sample_dashes() {
            const { t } = make({ cpuPercent: -1, rxRate: -1 })
            compare(find(t, "cpuLoad").text, "—")
            verify(find(t, "netRates").text.includes("—"))
        }

        function test_rows_hide() {
            const { t } = make({ gpuPercent: -1, batteryPercent: -1, cpuPercent: -1, cpuTemp: -1 })
            compare(find(t, "gpuRow").visible, false)
            compare(find(t, "batteryRow").visible, false)
            for (const s of texts(t, []))
                verify(!s.includes("-1") && !s.includes("NaN"), s)
        }

        function test_long_names_elide() {
            const long = "x".repeat(60)
            const { t } = make({ networkName: "sonar-dataOps_ali_sonar-data-Ops-very-long",
                topApps: [{ key: "app:l", name: long, icon: "a", cpu: 1, memory: 1e6, quittable: true }] })
            const net = find(t, "netName")
            const w = net.width
            verify(find(t, "netNameValue").width <= 176)
            const row = find(t, "appRow-0")
            compare(row.width, w)
            for (const c of row.children)
                if (c.text === long)
                    verify(c.width < 400 && c.truncated)
        }

        function test_quit_flow() {
            const { stats, t } = make({})
            mouseClick(find(t, "appQuit-0"))
            compare(t.confirming, "app:brave")
            mouseClick(find(t, "appQuit-1"))
            compare(t.confirming, "app:spotify")
            mouseClick(find(t, "confirmCancel"))
            compare(t.confirming, "")
            compare(stats.quit, undefined)
            mouseClick(find(t, "appQuit-0"))
            mouseClick(find(t, "confirmQuit"))
            compare(stats.quit, "app:brave")
            compare(t.confirming, "")
        }

        function test_desktop_row() {
            const { t } = make({ topApps: [{ key: "desktop:plasmashell", name: "Shell", icon: "a", cpu: 2, memory: 1e6, quittable: false }] })
            compare(find(t, "appQuit-0").visible, false)
            compare(find(t, "appDesktop-0").text, "Desktop")
        }

        function test_confirming_row_holds_still() {
            const { stats, t } = make({})
            mouseClick(find(t, "appQuit-0"))
            const row = find(t, "appRow-0")
            const quit = find(t, "confirmQuit")
            verify(quit)
            stats.topApps = [{ key: "app:other", name: "Other", icon: "a", cpu: 50, memory: 1e6, quittable: true }]
            wait(50)
            compare(find(t, "appRow-0"), row)
            compare(find(t, "confirmQuit"), quit)
            t.confirming = ""
            compare(find(t, "appRow-0").modelData.key, "app:other")
        }

        function test_confirm_times_out() {
            const { t } = make({})
            t.confirming = "app:brave"
            tryCompare(t, "confirming", "", 6000)
        }
    }
}
