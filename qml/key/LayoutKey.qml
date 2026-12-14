import QtQuick 2.15

BaseKey {
    fontSize: virtualKeyboard.actionKeyFontSize
    keyBackground.color: down ? virtualKeyboard.actionKeyPressedColor
                              : virtualKeyboard.actionKeyNormalColor
    onClicked: {
        virtualKeyboard.charKeyClicked()
        virtualKeyboard.splitDock = !virtualKeyboard.splitDock
    }
}
