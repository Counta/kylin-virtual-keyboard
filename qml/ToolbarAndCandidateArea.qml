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

Item {
    id: strip
    property string composition
    property int caret
    readonly property real unit: virtualKeyboard.cardinalNumber
    width: parent.width
    height: virtualKeyboard.toolAndCandidateHeight

    Toolbar {}
    DragBar {
        id: handle
        x: 3.5 * strip.unit
    }

    // Use one fixed-height strip so composing never resizes the work area.
    TextInput {
        id: preedit
        visible: text.length > 0
        anchors.left: handle.right
        anchors.leftMargin: 2 * strip.unit
        anchors.right: parent.right
        anchors.rightMargin: strip.unit * (virtualKeyboard.isToolbarVisible ? 18 : 4)
        anchors.top: parent.top
        anchors.topMargin: strip.unit * 0.25
        height: virtualKeyboard.preeditHeight
        verticalAlignment: TextInput.AlignVCenter
        text: strip.composition
        cursorPosition: Math.max(0, Math.min(text.length, strip.caret))
        cursorVisible: visible
        readOnly: true
        activeFocusOnPress: false
        clip: true
        font.pixelSize: Math.max(1, Math.round(strip.unit * 2.65))
        color: virtualKeyboard.preeditTextColor
    }

    CandidateList {
        anchors.left: handle.right
        anchors.right: parent.right
        anchors.rightMargin: 3.5 * strip.unit
        anchors.top: preedit.visible ? preedit.bottom : parent.top
        anchors.bottom: parent.bottom
        anchors.bottomMargin: preedit.visible ? strip.unit * 0.45 : 0
    }
}
