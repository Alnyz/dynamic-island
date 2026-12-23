import QtQuick
import QtTest
import Qt.labs.folderlistmodel
import "../qml/logic.js" as L

// Every skin in skins/ must be read exactly as it is written, so a typo in a contributed one shows up here.
TestCase {
    id: tc
    name: "Skins"

    FolderListModel {
        id: folders
        folder: Qt.resolvedUrl("../skins")
        showFiles: false
    }

    readonly property var defaults: ({
        style: { look: "notch", accent: "#0a84ff", coverTint: false, theme: "dark", translucent: false, color: "", opacity: -1,
                 systemIcons: false, glass: false, glassTint: 50, systemFont: false,
                 textColor: "", dimTextColor: "", cardColor: "", buttonColor: "", background: "" },
        shape: { height: 32, idleWidth: 180, compactWidth: 260, radius: 12, ears: 8 }
    })

    function read(id) {
        const x = new XMLHttpRequest()
        x.open("GET", Qt.resolvedUrl("../skins/" + id + "/skin.json"), false)
        x.send()
        return x.responseText
    }

    function test_shipped_skins_are_read_as_written() {
        tryVerify(() => folders.status === FolderListModel.Ready && folders.count >= 2)
        for (let i = 0; i < folders.count; ++i) {
            const id = folders.get(i, "fileName")
            verify(/^[a-z0-9-]+$/.test(id), id + ": use lowercase letters, digits and dashes")
            const text = read(id)
            verify(text.length > 0, id + ": skin.json can't be read (is QML_XHR_ALLOW_FILE_READ=1 set?)")
            const skin = L.parseSkin(text, defaults)
            verify(skin !== null, id + ": skin.json has no name or isn't valid JSON")
            const raw = JSON.parse(text)
            for (const [group, keys] of [["style", L.SKIN_STYLE], ["shape", L.SKIN_SHAPE]]) {
                for (const key in raw[group] || {}) {
                    verify(keys.includes(key), id + ": unknown setting " + key)
                    const v = raw[group][key]
                    compare(skin.look[group][key], typeof v === "string" && v.startsWith("#") ? v.toLowerCase() : v, id + ": " + key)
                }
            }
        }
    }
}
