import QtQuick 2.15
import "key/"
import "js/utils.js" as Utils
import "js/keycode.js" as Keycode

Item {
    id: split
    property var globalLongPressTimer
    property var globalKeyRepeaterTimer
    height: virtualKeyboard.keyboardLayoutHeight
    readonly property int gap: virtualKeyboard.keySpacing
    readonly property int rowHeight: Math.floor((height - 4 * gap) / 4)
    // Size keys from the scaled content, but anchor both banks to the full Dock.
    readonly property real pitch: Math.min(view.contentWidth / 11.8,
                                           Math.max(view.contentWidth * 0.057, rowHeight * 1.25))
    readonly property real wide: 1.4 * pitch - gap

    // Both copies of G/V share the same swipe character.
    readonly property var symbols: ({
        q: "1", w: "2", e: "3", r: "4", t: "5", y: "6", u: "7", i: "8", o: "9", p: "0",
        a: "@", s: "#", d: "$", f: "_", g: "&", h: "-", j: "+", k: "(", l: ")",
        z: "`", x: '"', c: ".", v: ":", b: ";", n: "!", m: "?"
    })

    component SwipeLetter: LetterKey {
        id: letter
        fontSize: virtualKeyboard.fontSize * 1.35
        readonly property var symbol: split.symbols[label]
        swipe: QtObject {
            property point origin
            property bool selected: false
            function begin(point) {
                origin = Qt.point(point.x, point.y)
                selected = false
            }
            function update(point) {
                const dy = point.y - origin.y
                selected = dy >= letter.height * 0.32 && dy > Math.abs(point.x - origin.x)
            }
        }
        onSwipeFinished: {
            const key = Keycode.printable[letter.symbol]
            const modifiers = (Utils.getModifierKeyStates() & ~1) | key.shift
            const sym = letter.symbol.charCodeAt(0)
            virtualKeyboard.processKeyEvent(sym, key.code, modifiers, false, Date())
            virtualKeyboard.processKeyEvent(sym, key.code, modifiers, true, Date())
        }
        keyLabel.visible: !swipe.selected
        Text {
            anchors.centerIn: parent
            visible: letter.swipe.selected
            text: letter.symbol || ""
            font.pointSize: letter.fontSize
            color: virtualKeyboard.candidateHighlightColor
        }
        Text {
            visible: !letter.swipe.selected
            anchors.right: parent.right
            anchors.rightMargin: split.gap
            anchors.top: parent.top
            anchors.topMargin: split.gap * 0.35
            text: letter.symbol || ""
            font.pixelSize: Math.round(letter.height * 0.24)
            color: virtualKeyboard.symbolHintColor
        }
    }

    component Bank: Column {
        property bool leftBank
        width: 5.4 * split.pitch - split.gap
        spacing: split.gap

        Row {
            spacing: split.gap
            Repeater {
                model: 5
                SwipeLetter {
                    width: 1.08 * split.pitch - split.gap
                    height: split.rowHeight
                    label: (leftBank ? "qwert" : "yuiop")[index]
                    shiftedText: label.toUpperCase()
                    keycode: (leftBank ? Keycode.KEY_Q : Keycode.KEY_Y) + index
                }
            }
        }
        Row {
            readonly property real step: (leftBank ? 0.9 : 1.08) * split.pitch
            id: homeRow
            spacing: split.gap
            Punctuation {
                visible: leftBank
                width: homeRow.step - split.gap
                label: ";"
                shiftedText: ":"
                keycode: Keycode.KEY_SEMICOLON
            }
            Repeater {
                model: 5
                SwipeLetter {
                    width: homeRow.step - split.gap
                    height: split.rowHeight
                    label: (leftBank ? "asdfg" : "ghjkl")[index]
                    shiftedText: label.toUpperCase()
                    keycode: (leftBank ? Keycode.KEY_A : Keycode.KEY_G) + index
                }
            }
        }
        Row {
            spacing: split.gap
            ShiftKey {
                visible: leftBank
                width: split.wide
                height: split.rowHeight
                keycode: Keycode.KEY_LEFTSHIFT
            }
            Repeater {
                model: 4
                SwipeLetter {
                    width: split.pitch - split.gap
                    height: split.rowHeight
                    label: (leftBank ? "zxcv" : "vbnm")[index]
                    shiftedText: label.toUpperCase()
                    keycode: (leftBank ? Keycode.KEY_Z : Keycode.KEY_V) + index
                }
            }
            BackspaceKey {
                visible: !leftBank
                width: split.wide
                height: split.rowHeight
                alignment: Text.AlignHCenter
                keycode: Keycode.KEY_BACKSPACE
            }
        }
    }

    Bank { leftBank: true; anchors.left: parent.left }
    Bank { leftBank: false; anchors.right: parent.right }

    component Punctuation: SymbolKey {
        width: split.pitch - split.gap
        height: split.rowHeight
        shiftLabel.anchors.topMargin: virtualKeyboard.shiftTopMargin
    }

    Row {
        y: 3 * (split.rowHeight + split.gap)
        spacing: split.gap
        LayoutKey { label: "?123"; targetLayout: "symbols"; width: split.wide; height: split.rowHeight }
        Punctuation { label: "/"; shiftedText: "?"; keycode: Keycode.KEY_SLASH }
        ChangeImKey {
            width: split.pitch - split.gap
            height: split.rowHeight
            inputIconName: ""
        }
        CtrlKey {
            width: split.pitch - split.gap
            height: split.rowHeight
            keycode: Keycode.KEY_LEFTCTRL
        }
        SpaceKey {
            width: split.width - 7.8 * split.pitch
            height: split.rowHeight
            keycode: Keycode.KEY_SPACE
            normalColor: virtualKeyboard.charKeyNormalColor
        }
        Punctuation { label: ","; shiftedText: "<"; keycode: Keycode.KEY_COMMA }
        Punctuation { label: "."; shiftedText: ">"; keycode: Keycode.KEY_DOT }
        EnterKey {
            width: split.wide
            height: split.rowHeight
            alignment: Text.AlignHCenter
            keycode: Keycode.KEY_ENTER
        }
    }
}
