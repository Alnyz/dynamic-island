import QtQuick
import QtTest
import "../qml"
import "../qml/logic.js" as L

Rectangle {
    id: stage
    width: 860
    height: 330
    color: "#ff0000"

    Component {
        id: playerComp
        MusicPlayer {
            anchors.fill: parent
            clock: LivePosition {}
            palette.window: "#000000"
        }
    }

    TestCase {
        name: "MusicPlayer"
        when: windowShown

        // The island can be see-through, so the tab must not paint a background of its own.
        function test_backdrop_leaves_the_edges_see_through() {
            const player = { playbackStatus: L.Status.Playing, track: "Evaluasi", artist: "Hindia", album: "", identity: "Brave",
                canRaise: false, canSeek: true, canGoNext: true, canGoPrevious: true, volume: 0.5, position: 0, length: 241000000 }
            const cover = "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' width='8' height='8'><rect width='8' height='8' fill='blue'/></svg>"
            const music = createTemporaryObject(playerComp, stage, { player: player, artUrl: cover })
            tryVerify(() => findChild(music, "musicBackdrop").visible)
            waitForRendering(music)
            const shot = grabImage(stage)
            for (const [x, y] of [[1, 1], [858, 1], [1, 328], [858, 328], [430, 1], [1, 165]])
                compare(shot.pixel(x, y), Qt.color("#ff0000"), x + "," + y)
        }

        // It's loaded from its own file, so a mistake there would only make it disappear.
        function test_cover_has_its_shadow() {
            const shadow = findChild(createTemporaryObject(playerComp, stage), "coverShadow")
            compare(shadow.status, Loader.Ready)
            compare(shadow.item.width, 170)
        }
    }
}
