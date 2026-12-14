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

ListView {
    id: candidates
    visible: !virtualKeyboard.isToolbarVisible
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    orientation: ListView.Horizontal
    model: virtualKeyboard.wordModel
    reuseItems: true
    currentIndex: virtualKeyboard.globalCursorIndex

    function revealSelection() {
        if (visible && currentIndex >= 0 && currentIndex < count)
            positionViewAtIndex(currentIndex, ListView.Contain)
    }
    onCurrentIndexChanged: Qt.callLater(revealSelection)
    onCountChanged: Qt.callLater(revealSelection)
    Connections {
        target: virtualKeyboard.wordModel
        function onDataChanged() { Qt.callLater(candidates.revealSelection) }
    }
    onWidthChanged: Qt.callLater(revealSelection)

    delegate: Text {
        text: model.display
        textFormat: Text.PlainText
        font.pointSize: virtualKeyboard.candidateFontSize
        color: ListView.isCurrentItem ? virtualKeyboard.candidateHighlightColor
                                      : virtualKeyboard.candidateDefaultColor
        height: candidates.height
        width: Math.max(virtualKeyboard.cardinalNumber * 8, implicitWidth + virtualKeyboard.cardinalNumber * 4)
        verticalAlignment: Text.AlignVCenter
        horizontalAlignment: Text.AlignHCenter

        MouseArea {
            anchors.fill: parent
            onClicked: virtualKeyboard.selectCandidate(index)
        }
    }
}
