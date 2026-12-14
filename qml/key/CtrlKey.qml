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

import QtQuick 2.0
import "../js/utils.js" as Utils

SwitchKey {
    label: "Ctrl"
    switchKeyState: virtualKeyboard.ctrlState

    // Both Ctrl keys share the latch. Only the one pressed sends the release.
    property bool ownsPress: false
    multiPointTouchArea.onPressed: {
        if (switchKeyState === "OPEN") {
            virtualKeyboard.ctrlState = "NORMAL"
            virtualKeyboard.ctrlClicked()
            return
        }
        virtualKeyboard.processKeyEvent(Utils.getKeysymByKeycode(keycode), keycode,
                                        Utils.getModifierKeyStates(), false, Date())
        ownsPress = true
        virtualKeyboard.ctrlState = "OPEN"
    }
    multiPointTouchArea.onCanceled: if (ownsPress) virtualKeyboard.ctrlState = "NORMAL"
    onVisibleChanged: if (!visible && ownsPress) virtualKeyboard.ctrlState = "NORMAL"
    onSwitchKeyStateChanged: {
        if (ownsPress && switchKeyState === "NORMAL") {
            ownsPress = false
            virtualKeyboard.processKeyEvent(Utils.getKeysymByKeycode(keycode), keycode,
                                            Utils.getModifierKeyStates() | Utils.getKeySym(label), true, Date())
        }
    }

    state: virtualKeyboard.ctrlState
    states: [
        State {
            name: "NORMAL"
            PropertyChanges {
                target: keyBackground
                state: "NORMAL"
            }
        },
        State {
            name: "OPEN"
            PropertyChanges {
                target: keyBackground
                state: "OPEN"
            }
        }
    ]

}
