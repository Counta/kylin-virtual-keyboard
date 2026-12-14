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
import QtQuick.Controls.impl 2.15

Item {
    id: strip
    property string composition
    property int caret
    readonly property real unit: virtualKeyboard.cardinalNumber
    // Dock spans the screen while the candidate strip is scaled and centered.
    // Use the outer gutter first. Only reserve space that actually overlaps.
    readonly property real gutter: Math.max(0, (virtualKeyboard.width - width) / 2)
    readonly property real rightInset: Math.max((virtualKeyboard.isToolbarVisible ? 18 : 3.5) * unit,
        correction.visible ? correction.anchors.rightMargin + correction.width + unit : 0)
    width: parent.width
    height: virtualKeyboard.toolAndCandidateHeight

    Toolbar {}
    DragBar {
        id: handle
        x: 3.5 * strip.unit
    }

    Rectangle {
        id: correction
        objectName: "correctionButton"
        readonly property var match: virtualKeyboard.suggestion
        onMatchChanged: correctionTap.unchanged = false
        visible: !!match || (virtualKeyboard.isToolbarVisible && !strip.composition && !virtualKeyboard.rawCode &&
                             virtualKeyboard.uniqueName === "rime" && manager.correction.available)
        anchors.right: parent.right
        anchors.rightMargin: !match && strip.gutter + 1.5 * strip.unit < width ? 14.5 * strip.unit
                             : strip.unit - strip.gutter
        anchors.verticalCenter: parent.verticalCenter
        width: match ? 18 * strip.unit : height
        height: match ? strip.height * 0.84 : Math.min(strip.height, 7 * strip.unit)
        radius: match ? virtualKeyboard.keyRadius : height / 4
        color: correctionTap.pressed ? virtualKeyboard.actionKeyPressedColor
               : manager.correction.enabled ? (virtualKeyboard.darkMode ? "#233F5F" : "#D4E7FF")
               : "transparent"
        Accessible.role: match ? Accessible.Button : Accessible.CheckBox
        Accessible.name: match ? caption.text : qsTr("双拼纠错")
        Accessible.checkable: !match
        Accessible.checked: !match && manager.correction.enabled
        Accessible.onPressAction: activate()
        function activate() {
            if (match) virtualKeyboard.applySuggestion()
            else manager.correction.enabled = !manager.correction.enabled
        }
        IconImage {
            objectName: "correctionIcon"
            visible: !correction.match
            anchors.centerIn: parent
            source: "qrc:/img/spellcheck.svg"
            sourceSize: Qt.size(4 * strip.unit, 4 * strip.unit)
            color: !manager.correction.enabled ? virtualKeyboard.iconTint
                   : virtualKeyboard.darkMode ? virtualKeyboard.currentIMColor : "#1262B8"
        }
        Text {
            id: caption
            visible: !!correction.match
            anchors.centerIn: parent
            width: parent.width - 2 * strip.unit
            fontSizeMode: Text.HorizontalFit
            minimumPixelSize: Math.max(1, Math.round(strip.unit * 2))
            textFormat: Text.PlainText
            horizontalAlignment: Text.AlignHCenter
            text: correction.match ? qsTr("改为 ") + correction.match.word + "\n" + correction.match.code : ""
            font.pixelSize: Math.max(1, Math.round(strip.unit * 2.65))
            color: virtualKeyboard.darkMode ? virtualKeyboard.currentIMColor : "#154F92"
        }
        MouseArea {
            id: correctionTap
            anchors.fill: parent
            property bool unchanged: false
            onPressed: unchanged = true
            onClicked: if (unchanged) correction.activate()
        }
    }

    // Use one fixed-height strip so composing never resizes the work area.
    TextInput {
        id: preedit
        visible: text.length > 0
        anchors.left: handle.right
        anchors.leftMargin: 2 * strip.unit
        anchors.right: parent.right
        anchors.rightMargin: strip.rightInset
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
        objectName: "candidateList"
        anchors.left: handle.right
        anchors.right: parent.right
        anchors.rightMargin: strip.rightInset
        anchors.top: preedit.visible ? preedit.bottom : parent.top
        anchors.bottom: parent.bottom
        anchors.bottomMargin: preedit.visible ? strip.unit * 0.45 : 0
    }
}
