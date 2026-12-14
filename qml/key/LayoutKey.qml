import QtQuick 2.15

BaseKey {
    property string targetLayout: "letters"
    fontSize: virtualKeyboard.actionKeyFontSize
    keyBackground.color: down ? virtualKeyboard.actionKeyPressedColor
                              : virtualKeyboard.actionKeyNormalColor
    onClicked: {
        virtualKeyboard.charKeyClicked()
        virtualKeyboard.dockLayout = targetLayout
    }
}
