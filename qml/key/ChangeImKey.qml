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
import QtQuick.Controls 2.12
import QtQuick.Controls.impl 2.15
import QtQml 2.1
import "../js/utils.js" as Utils

SwitchKey {
    id: changeIm

    readonly property int iconSize: virtualKeyboard.toolbarSize * 1.2
    property string inputIconName: virtualKeyboard.currentIM.split("|")[3] || ""
    keyLabel.visible: false

    IconImage {
        anchors.centerIn: parent
        sourceSize: Qt.size(changeIm.iconSize, changeIm.iconSize)
        name: changeIm.inputIconName
        source: "qrc:/img/language.svg"
        color: virtualKeyboard.changeIMState == "OPEN" ? "white" : virtualKeyboard.iconTint
    }

    Binding {
        target: changeIm
        property: "switchKeyState"
        value: virtualKeyboard.changeIMState
    }

    Connections {
        target: virtualKeyboard
        onQmlImDeactivated: {
            imList.close()
        }
    }
    multiPointTouchArea.onReleased: {
        if(virtualKeyboard.changeIMState == "NORMAL"){
            virtualKeyboard.changeIMState = "OPEN"
            imList.open()
        }else {
            imList.close()
        }
    }

    multiPointTouchArea.onPressed: {
        imList.currentIndex =
                virtualKeyboard.currentIMList.indexOf(virtualKeyboard.currentIM)
    }

    state: virtualKeyboard.changeIMState
    states: [
        State {
            name: "NORMAL"
            PropertyChanges {
                target: keyBackground
                state: "NORMAL"
            }
            PropertyChanges {
                target: virtualKeyboard
                isCurrentIMListVisible : false
            }
        },
        State {
            name: "OPEN"
            PropertyChanges {
                target: keyBackground
                state: "OPEN"
            }
            PropertyChanges {
                target: virtualKeyboard
                isCurrentIMListVisible : true
            }
        }
    ]

    Rectangle {
        id: imListRectangle
        anchors.bottom: parent.top
        anchors.horizontalCenter: parent.horizontalCenter
        visible: virtualKeyboard.isCurrentIMListVisible
        width: imList.width
        height: imList.height
        color: "transparent"
        radius: 8
        Menu {
            id: imList

            visible: virtualKeyboard.isCurrentIMListVisible
            property var backOpacity: 1
            width: virtualKeyboard.imListItemWidth + 16 //(16为左右边距)
            // 输入法列表的最大高度可以完整显示四个条目，
            // 输入法列表条目数量超过4之后输入法列表显示滚动条
            height: imList.count == 0 ? 0 : imList.itemAt(0).height * Math.min(imList.count, 4) + 16 //(16为上下边距)
            modal: true
            Instantiator {
                id: menuInstantiator
                model: virtualKeyboard.currentIMList
                delegate: MenuItem {
                    id: menuItem

                    padding: 0
                    property string uniqueName: modelData.split("|")[0]
                    property string localName: modelData.split("|")[1]
                    property string label: modelData.split("|")[2]
                    property string iconString: modelData.split("|")[3]
                    icon.name: iconString
                    icon.width: iconSize
                    icon.height: iconSize
                    text: localName

                    MouseArea{
                        anchors.fill: parent
                        onReleased: {
                            virtualKeyboard.setCurrentIM(uniqueName)
                            imList.close()
                        }
                    }
                    Component.onCompleted: {
                        console.info('iconString:',iconString)
                    }
                }

                onObjectAdded: imList.insertItem(index, object)
                onObjectRemoved: imList.removeItem(object)
            }

            onClosed: {
                virtualKeyboard.changeIMState = "NORMAL"
            }
        }
    }
}
