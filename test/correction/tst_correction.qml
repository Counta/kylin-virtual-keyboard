import QtQuick 2.15
import QtTest 1.2
import "../../qml"

Item {
    id: scene
    width: 1727
    height: 557
    property int dockReferenceHeight: 606
    QtObject {
        id: view
        property bool isFloatMode: false
        property int contentWidth: isFloatMode ? scene.width : Math.round(scene.width * 0.8)
        property int contentHeight: scene.height
    }
    QtObject {
        id: manager
        property var correction: engineUnderTest
        function hide() {}
    }
    QtObject {
        id: model
        property string uniqueName: "rime"
        property string preeditText: ""
        property int preeditCaret: preeditText.length
        property var currentIMList: []
        property ListModel words: ListModel {}
        property var events: []
        property int selected: -1
        function processKeyEvent(sym, code, state, release, time) {
            events.push([sym, code, state, release])
        }
        function selectCandidate(index) { selected = index }
    }
    VirtualKeyboard { id: keyboard }

    TestCase {
        name: "DoublePinyin"
        when: windowShown
        function initTestCase() {
            verify(manager.correction.available)
            verify(!manager.correction.enabled)
            manager.correction.enabled = true
            tryCompare(manager.correction, "ready", true)
        }
        function init() {
            model.events = []
            model.uniqueName = "rime"
            model.preeditText = ""
            manager.correction.enabled = true
            keyboard.clearLocalCode()
            keyboard.qmlUpdateCandidateList([], -1)
        }
        function compose(code) {
            for (let i = 0; i < code.length; ++i)
                keyboard.processKeyEvent(code.charCodeAt(i), 0, 0, false, 0)
            keyboard.qmlUpdateCandidateList(["你"], 0)
        }
        function test_dictionary() {
            for (const input of ["nihj", "nhik", "niihk", "nihkk"]) {
                compare(manager.correction.suggest(input).code, "nihk")
                compare(manager.correction.suggest(input).word, "你好")
            }
            compare(manager.correction.suggest("vsog").word, "中国")
            compare(manager.correction.suggest("m;tn").code, "m;tm")
            compare(manager.correction.suggest("matm", true).code, "m;tm")
            verify(!manager.correction.suggest("matm", false).code)
            compare(manager.correction.suggest("mltm", false).code, "m;tm")
            verify(!manager.correction.suggest("mltm", true).code)
            compare(manager.correction.suggest("uuruaf").word, "输入法")
            compare(manager.correction.suggest("xxxz").code, "xxxx")
            for (const input of ["nihk", "nih", "nih'", "nihK", "nixjk", "zzzz"])
                verify(!manager.correction.suggest(input).code)
        }
        function test_replay_data() {
            return [{tag:"Dock", floating:false, w:2400}, {tag:"Dock portrait", floating:false, w:1600},
                    {tag:"Float", floating:true, w:1727}, {tag:"Float portrait", floating:true, w:1152}]
        }
        function test_replay(data) {
            view.isFloatMode = data.floating
            scene.width = data.w
            const height = keyboard.keyboardLayoutHeight
            compose("nihj")
            compare(keyboard.localPreedit, "nihj")
            compare(keyboard.suggestion.code, "nihk")
            compare(keyboard.keyboardLayoutHeight, height)
            model.events = []
            const button = findChild(keyboard, "correctionButton")
            const list = findChild(keyboard, "candidateList")
            verify(button.visible)
            const edge = button.mapToItem(keyboard, button.width, 0).x
            verify(edge <= scene.width && edge >= scene.width - 2 * keyboard.cardinalNumber)
            verify(list.mapToItem(button, list.width, 0).x < 0)
            const listWidth = list.width
            manager.correction.enabled = false
            if (!data.floating) compare(list.width, listWidth)
            manager.correction.enabled = true
            mouseClick(button)
            compare(model.events.length, 10)
            const codes = [9, 57, 31, 43, 45]
            const syms = [0xff1b, 110, 105, 104, 107]
            for (let i = 0; i < 5; ++i) {
                compare(model.events[2*i], [syms[i], codes[i], 0, false])
                compare(model.events[2*i + 1], [syms[i], codes[i], 0, true])
            }
            keyboard.qmlUpdateCandidateList([], -1)
            keyboard.qmlUpdateCandidateList(["你好"], 0)
            compare(keyboard.localPreedit, "nihk")
            verify(!keyboard.suggestion)
            keyboard.processKeyEvent(0xff08, 22, 0, false, 0)
            keyboard.qmlUpdateCandidateList(["你"], 0)
            compare(keyboard.localPreedit, "nih")
            keyboard.processKeyEvent(0xff1b, 9, 0, false, 0)
            compare(keyboard.localPreedit, "")
        }
        function findKey(item, label) {
            if (item.label === label && item.visible) return item
            for (const child of item.children) {
                const key = findKey(child, label)
                if (key) return key
            }
            return null
        }
        function test_touchAndCandidates() {
            view.isFloatMode = false
            scene.width = 1600
            waitForRendering(keyboard)
            for (let i = 0; i < 500; ++i) model.words.append({display: "候选" + i})
            for (const label of ["n", "i", "h", "j"]) {
                const key = findKey(keyboard, label)
                verify(key !== null)
                const touch = touchEvent(key)
                touch.press(0, key).commit()
                touch.release(0, key).commit()
                keyboard.qmlUpdateCandidateList(["你"], 0)
            }
            compare(keyboard.suggestion.code, "nihk")
            compare(model.events.length, 8)
            // The original first candidate remains selectable with the chip shown.
            model.selected = -1
            waitForRendering(keyboard)
            mouseClick(keyboard, (scene.width - view.contentWidth) / 2 + 90, 65)
            compare(model.selected, 0)
            verify(!keyboard.suggestion)
            model.words.clear()
        }
        function test_deactivateDuringTap() {
            view.isFloatMode = false
            waitForRendering(keyboard)
            compose("nihj")
            const key = findKey(keyboard, "k")
            const touch = touchEvent(key)
            model.events = []
            touch.press(0, key).commit()
            keyboard.qmlImDeactivated()
            touch.release(0, key).commit()
            compare(model.events.length, 0)
            verify(!keyboard.rawCode)
            verify(!keyboard.suggestion)
        }
        function test_toggleAndFeedback() {
            const button = findChild(keyboard, "correctionButton")
            const icon = findChild(button, "correctionIcon")
            verify(icon.visible)
            tryCompare(icon, "status", Image.Ready)
            const activeColor = icon.color.toString()
            verify(button.color.a > 0)
            mouseClick(button)
            verify(!manager.correction.enabled)
            verify(icon.visible)
            verify(icon.color.toString() !== activeColor)
            compare(button.color.a, 0)
            mouseClick(button)
            verify(manager.correction.enabled)
            compare(icon.color.toString(), activeColor)
            compose("m;tn")
            verify(!icon.visible)
            compare(keyboard.suggestion.code, "m;tm")
            model.events = []
            mouseClick(button)
            compare(model.events[4], [59, 47, 0, false])
            keyboard.qmlUpdateCandidateList([], -1)
            verify(!keyboard.suggestion)
            keyboard.qmlUpdateCandidateList(["明天"], 0)
            compare(keyboard.localPreedit, "m;tm")
            keyboard.processKeyEvent(32, 65, 0, false, 0)
            verify(!keyboard.rawCode)
            keyboard.qmlUpdateCandidateList([], -1)
            verify(icon.visible)
            compare(icon.color.toString(), activeColor)
            compose("nihj")
            keyboard.processKeyEvent(107, 45, 0, false, 0)
            keyboard.qmlUpdateCandidateList([], -1)
            verify(!keyboard.suggestion)
            keyboard.processKeyEvent(0xff08, 22, 0, false, 0)
            keyboard.qmlUpdateCandidateList(["你"], 0)
            verify(keyboard.suggestion)
            keyboard.processKeyEvent(99, 54, 4, false, 0)
            verify(!keyboard.suggestion)
        }
        function test_guards() {
            compose("nihj")
            manager.correction.enabled = false
            verify(!keyboard.suggestion)
            manager.correction.enabled = true
            model.preeditText = "你 hj"
            verify(!keyboard.suggestion)
            model.preeditText = "ni hj"
            verify(keyboard.suggestion)
            model.events = []
            const button = findChild(keyboard, "correctionButton")
            mousePress(button)
            model.preeditText = "你 hj"
            model.preeditText = "ni hj"
            mouseRelease(button)
            compare(model.events.length, 0)
            keyboard.processKeyEvent(0xff51, 113, 0, false, 0)
            verify(!keyboard.suggestion)
            keyboard.qmlImDeactivated()
            verify(!keyboard.rawCode)
            model.preeditText = ""
            compose("nihj")
            keyboard.selectCandidate(10)
            compare(model.selected, 10)
            verify(!keyboard.suggestion)
            compose("nihj")
            keyboard.hideVirtualKeyboard()
            verify(!keyboard.suggestion)
            compose("nihj")
            model.uniqueName = "keyboard-us"
            verify(!keyboard.suggestion)
        }
    }
}
