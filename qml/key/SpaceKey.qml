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
import "../js/keycode.js" as Keycode
import "../js/utils.js" as Utils

ActionKey {
    width: virtualKeyboard.spaceKeyWidth
    label: "space"
    actionKeyImgPath: "qrc:/img/space.svg"

    swipe: QtObject {
        property bool selected: false
        property real anchorX
        property real startY
        readonly property int step: Math.max(1, Math.round(virtualKeyboard.keyHeight * 0.38))

        function begin(point) {
            anchorX = point.x
            startY = point.y
            selected = false
        }

        function update(point) {
            const dx = point.x - anchorX
            if (!selected && Math.abs(dx) <= Math.abs(point.y - startY)) return
            const steps = Math.trunc(dx / step)
            if (!steps) return

            // Keep the fractional distance and consume the tap even after reversing.
            selected = true
            anchorX += steps * step
            const sym = Utils.getKeysymByKeyLabel(steps < 0 ? "left" : "right")
            const code = steps < 0 ? Keycode.KEY_LEFT : Keycode.KEY_RIGHT
            for (let i = 0; i < Math.abs(steps); ++i) {
                virtualKeyboard.processKeyEvent(sym, code, 0, false, Date())
                virtualKeyboard.processKeyEvent(sym, code, 0, true, Date())
            }
        }
    }
}
