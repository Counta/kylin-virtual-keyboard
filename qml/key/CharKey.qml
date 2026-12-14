/*
* Copyright 2022 KylinSoft Co., Ltd.
*
* This program is free software: you can redistribute it and/or modify it under
* the terms of the GNU General Public License as published by the Free Software
* Foundation, either version 3 of the License, or (at your option) any later
* version.
*
* This program is distributed in the hope that it will be useful, but WITHOUT
* ANY WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS
* FOR A PARTICULAR PURPOSE. See the GNU General Public License for more
* details.
*
* You should have received a copy of the GNU General Public License along with
* this program. If not, see <https://www.gnu.org/licenses/>.
*/

import QtQuick 2.15
import QtQuick.Controls 2.0
import QtQuick.Window 2.15
import "../js/utils.js" as Utils

BaseKey {
    property string shiftedText
    property int fixedModifiers: -1
    property var swipe: null
    signal swipeFinished()
    property color normalColor: virtualKeyboard.charKeyNormalColor
        property color pressedColor: virtualKeyboard.charKeyPressedColor
            property color hoverColor: virtualKeyboard.charKeyHoverColor

    function sendKeyEvent(isRelease) {
        var keysym = Utils.getKeysymByKeyLabel(keyLabel.text)
        var modifierKeyState = fixedModifiers < 0 ? Utils.getModifierKeyStates() : fixedModifiers
        virtualKeyboard.processKeyEvent(keysym, keycode, modifierKeyState, isRelease, Date())
    }

    function sendKeyPressEvent() {
        sendKeyEvent(false)
    }

    function sendKeyReleaseEvent() {
        sendKeyEvent(true);
    }

    // A preloaded keyboard survives hide. A lost touch release must not
    // leave a repeating key running when the next input context opens.
    Connections {
        target: touch.Window.window
        enabled: touch.pending || touch.sent
        function onVisibleChanged() {
            if (!target.visible) touch.cancelPress()
        }
    }

    Connections {
        target: virtualKeyboard
        enabled: touch.pending || touch.sent
        function onQmlImDeactivated() { touch.cancelPress() }
    }

    MouseArea {
        id: keyMouseArea
        anchors.fill: parent
        hoverEnabled: !virtualKeyboard.isShiftKeyLongPressed

        onEntered: {
            keyBackground.state = "HOVER"
        }

        onExited: {
            keyBackground.state = "NORMAL"
        }
    }

    MultiPointTouchArea {
        anchors.fill: parent
        maximumTouchPoints: 1
        id: touch
        property bool pending: false
        property bool sent: false

        // Finish an undecided tap before a second thumb types the next key.
        function finishTap() {
            if (!pending) return
            pending = false
            if (swipe.selected) {
                swipeFinished()
                swipe.selected = false
            } else {
                sendKeyPressEvent()
                sendKeyReleaseEvent()
            }
            charKeyClicked()
        }

        onPressed: function(touchPoints) {
            keyBackground.state = "PRESSED"
            startGlobalLongPressTimer()
            pending = !!swipe
            sent = !pending
            if (pending) swipe.begin(touchPoints[0])
            else sendKeyPressEvent()
        }
        onUpdated: function(touchPoints) {
            if (pending) swipe.update(touchPoints[0])
        }
        onReleased: function(touchPoints) {
            keyBackground.state = "NORMAL"
            resetGlobalTimersIfNecessary()
            if (pending) {
                swipe.update(touchPoints[0])
                finishTap()
            } else if (sent) {
                sendKeyReleaseEvent()
                charKeyClicked()
            }
            sent = false
        }
        onCanceled: cancelPress()
        function cancelPress() {
            keyBackground.state = "NORMAL"
            resetGlobalTimersIfNecessary()
            if (sent) sendKeyReleaseEvent()
            if (swipe) swipe.selected = false
            pending = sent = false
        }
    }

    keyBackground.state: "NORMAL"
    keyBackground.states: [
        State {
            name: "NORMAL"
            PropertyChanges {
                target: keyBackground
                color: normalColor
            }
            PropertyChanges {
                target: dropShadow
                verticalOffset: virtualKeyboard.dropShadowVerticalOffset
            }
        },
        State {
            name: "PRESSED"
            PropertyChanges {
                target: keyBackground
                color: pressedColor
            }
            PropertyChanges {
                target: dropShadow
                verticalOffset: -virtualKeyboard.dropShadowVerticalOffset
            }
        },
        State {
            name: "HOVER"
            PropertyChanges {
                target: keyBackground
                color: hoverColor
            }
        }
    ]

    function resetGlobalLongPressTimer() {
        if (globalLongPressTimer) {
            globalLongPressTimer.stop()
            globalLongPressTimer = null
        }
    }

    function resetGlobalKeyRepeaterTimer() {
        if (globalKeyRepeaterTimer) {
            globalKeyRepeaterTimer.stop()
            globalKeyRepeaterTimer = null
        }
    }

    function resetGlobalTimersIfNecessary() {
        if (globalLongPressTimer === longPressTimer) {
            resetGlobalLongPressTimer()
        }

        if (globalKeyRepeaterTimer === keyRepeaterTimer) {
            resetGlobalKeyRepeaterTimer()
        }
    }

    function startGlobalLongPressTimer() {
        if (globalLongPressTimer) globalLongPressTimer.finishTap()
        resetGlobalLongPressTimer()
        resetGlobalKeyRepeaterTimer()

        globalLongPressTimer = longPressTimer
        globalLongPressTimer.start()
    }

    function startGlobalKeyRepeaterTimer() {
        resetGlobalLongPressTimer()

        globalKeyRepeaterTimer = keyRepeaterTimer
        globalKeyRepeaterTimer.start()
    }

    Timer {
        id: longPressTimer
        interval: virtualKeyboard.longPressInterval
        repeat: false
        function finishTap() { touch.finishTap() }
        onTriggered: {
            if (touch.pending) {
                if (swipe.selected) return
                touch.pending = false
                touch.sent = true
                sendKeyPressEvent()
            }
            startGlobalKeyRepeaterTimer()
        }
    }

    Timer {
        id: keyRepeaterTimer
        interval: 50
        repeat: true
        onTriggered: {
            sendKeyPressEvent()
        }
    }
}