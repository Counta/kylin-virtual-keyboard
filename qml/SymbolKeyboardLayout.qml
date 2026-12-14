import QtQuick 2.15
import "key/"
import "js/keycode.js" as Keycode

Item {
    id: panel
    property var globalLongPressTimer
    property var globalKeyRepeaterTimer
    height: virtualKeyboard.keyboardLayoutHeight
    readonly property int gap: virtualKeyboard.keySpacing
    readonly property int rowHeight: Math.floor((height - 4 * gap) / 4)
    // Leave a narrow gutter and give each number a larger touch target.
    readonly property real gutter: width * 0.07
    readonly property real symbolPitch: ((width - gutter) * 0.58 + gap) / 8
    readonly property real numberPitch: ((width - gutter) * 0.42 + gap) / 4

    component PanelKey: CharKey {
        readonly property var mapping: Keycode.printable[label]
        keycode: mapping.code
        fixedModifiers: mapping.shift
        width: panel.symbolPitch - panel.gap
        height: panel.rowHeight
        fontSize: virtualKeyboard.fontSize * 1.25
    }

    Column {
        anchors.left: parent.left
        spacing: panel.gap
        Grid {
            columns: 8
            spacing: panel.gap
            Repeater {
                model: Array.from(".,?!:;'\"" + "@$%&=_/\\" + "()[]{}<>")
                PanelKey { label: modelData }
            }
        }
        Row {
            spacing: panel.gap
            LayoutKey {
                label: "ABC"
                width: panel.symbolPitch - panel.gap
                height: panel.rowHeight
            }
            LayoutKey {
                label: "全键盘"
                targetLayout: "classic"
                width: panel.symbolPitch - panel.gap
                keyLabel.fontSizeMode: Text.HorizontalFit
                height: panel.rowHeight
            }
            Repeater {
                model: ["`", "~", "^", "|"]
                PanelKey { label: modelData }
            }
            SpaceKey {
                width: 2 * panel.symbolPitch - panel.gap
                height: panel.rowHeight
                keycode: Keycode.KEY_SPACE
                normalColor: virtualKeyboard.charKeyNormalColor
            }
        }
    }

    Row {
        anchors.right: parent.right
        spacing: panel.gap
        Grid {
            columns: 3
            spacing: panel.gap
            Repeater {
                model: Array.from("123456789*0#")
                PanelKey {
                    id: digit
                    readonly property string hint: ["", "ABC", "DEF", "GHI", "JKL", "MNO",
                                                    "PQRS", "TUV", "WXYZ"][index] || ""
                    label: modelData
                    width: panel.numberPitch - panel.gap
                    keyLabel.bottomPadding: index < 9 ? height * 0.2 : 0
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: panel.rowHeight * 0.07
                        text: digit.hint
                        color: virtualKeyboard.symbolHintColor
                        font.pixelSize: Math.round(panel.rowHeight * 0.19)
                        font.letterSpacing: panel.gap * 0.15
                    }
                }
            }
        }
        Column {
            spacing: panel.gap
            width: panel.numberPitch - panel.gap
            BackspaceKey {
                width: parent.width
                height: panel.rowHeight
                keycode: Keycode.KEY_BACKSPACE
                alignment: Text.AlignHCenter
            }
            PanelKey { label: "+"; width: parent.width }
            PanelKey { label: "-"; width: parent.width }
            EnterKey {
                width: parent.width
                height: panel.rowHeight
                keycode: Keycode.KEY_ENTER
                alignment: Text.AlignHCenter
            }
        }
    }
}
