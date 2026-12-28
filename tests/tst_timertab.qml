import QtQuick
import QtTest
import "../qml"
import "../qml/logic.js" as L

Item {
    id: stage
    width: 860
    height: 360

    property real t: 0

    Component {
        id: comp
        Item {
            width: 860
            height: 360
            property alias tab: tab
            property alias model: model
            TimerModel { id: model; now: () => stage.t }
            TimerTab { id: tab; anchors.fill: parent; timer: model }
        }
    }

    Component {
        id: pillComp
        Pill { text: "Start"; primary: true; palette.accent: "#ff9e64"; palette.windowText: "#fff1e0" }
    }

    TestCase {
        name: "TimerTab"
        when: windowShown

        function make() {
            stage.t = 0
            return createTemporaryObject(comp, stage)
        }

        function test_pomodoro_button_and_skip() {
            const h = make()
            mouseClick(findChild(h.tab, "pomodoroStart"))
            compare(h.model.pomodoro, true)
            compare(h.model.phase, "work")
            const label = findChild(h.tab, "pomodoroPhase")
            verify(label.visible)
            compare(label.text, "Focus · round 1")
            // Clicks closer together than the double-click time merge into one in tests.
            wait(Qt.styleHints.mouseDoubleClickInterval + 50)
            mouseClick(findChild(h.tab, "pomodoroSkip"))
            compare(h.model.phase, "break")
            compare(label.text, "Break · round 1")
            wait(Qt.styleHints.mouseDoubleClickInterval + 50)
            mouseClick(findChild(h.tab, "timerReset"))
            compare(h.model.pomodoro, false)
            compare(label.visible, false)
        }

        // Times to pick sit above the buttons that start; Pause then takes Start's row, so nothing jumps.
        function test_actions_have_their_own_row() {
            const h = make()
            const at = name => { const i = findChild(h.tab, name); return i.mapToItem(h.tab, 0, 0).y }
            const start = findChild(h.tab, "timerStart")
            verify(at("timerStart") >= at("preset-5") + findChild(h.tab, "preset-5").height)
            compare(at("pomodoroStart"), at("timerStart"))
            compare(findChild(h.tab, "pomodoroStart").height, start.height)
            const y = at("timerStart")
            mouseClick(start)
            waitForItemPolished(findChild(h.tab, "timerToggle").parent)
            compare(at("timerToggle"), y)
        }

        function test_main_button_is_readable_on_a_pale_accent() {
            const pill = createTemporaryObject(pillComp, stage)
            verify(L.contrastRatio(pill.ink, pill.palette.accent) >= 4.5)
            pill.palette.accent = "#0a84ff"
            compare(pill.ink, pill.palette.windowText)
        }

        function test_preset_sets_without_starting() {
            const h = make()
            mouseClick(findChild(h.tab, "preset-10"))
            compare(h.tab.setMinutes, 10)
            compare(h.model.running, false)
        }

        // The marks fade themselves: anything painted over the ends shows on a picture or a see-through island.
        function test_tape_ends_fade_out() {
            const h = make()
            const tape = findChild(h.tab, "tape")
            compare(tape.fade(0), 0)
            compare(tape.fade(tape.width), 0)
            compare(tape.fade(tape.width / 2), 1)
            verify(tape.fade(20) > 0 && tape.fade(20) < tape.fade(60))
            for (const c of tape.children)
                verify(!c.gradient, "nothing is painted over the ends")
        }

        function test_scroll_on_tape_changes_minutes() {
            const h = make()
            const tape = findChild(h.tab, "tape")
            const before = h.tab.setMinutes
            mouseWheel(tape, tape.width / 2, 20, 0, 120)
            compare(h.tab.setMinutes, before + 1)
            mouseWheel(tape, tape.width / 2, 20, 0, -240)
            compare(h.tab.setMinutes, before - 1)
        }

        function test_drag_tape_changes_minutes() {
            const h = make()
            const tape = findChild(h.tab, "tape")
            const before = h.tab.setMinutes
            mouseDrag(tape, tape.width / 2, 20, -128, 0)
            compare(h.tab.setMinutes, before + 2)
        }

        function test_minutes_stay_in_range() {
            const h = make()
            h.tab.setMinutes = 1
            const tape = findChild(h.tab, "tape")
            mouseWheel(tape, tape.width / 2, 20, 0, -120)
            compare(h.tab.setMinutes, 1)
        }

        function test_start_and_controls() {
            const h = make()
            mouseClick(findChild(h.tab, "preset-5"))
            mouseClick(findChild(h.tab, "timerStart"))
            compare(h.model.running, true)
            compare(h.model.remainingMs, 300000)
            // The running controls replace the presets on the next layout pass.
            waitForItemPolished(findChild(h.tab, "timerAdd1").parent)
            mouseClick(findChild(h.tab, "timerAdd1"))
            compare(h.model.remainingMs, 360000)
            mouseClick(findChild(h.tab, "timerToggle"))
            compare(h.model.paused, true)
            mouseClick(findChild(h.tab, "timerReset"))
            compare(h.model.running || h.model.paused, false)
        }
    }
}
