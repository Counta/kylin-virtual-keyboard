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
import "js/utils.js" as Utils
import "js/keycode.js" as Keycode
import QtQuick.Window 2.15

Rectangle {
    id: virtualKeyboard
    property bool isFloatMode : view.isFloatMode
    anchors.fill: parent
    color: virtualKeyboardColor
    radius: isFloatMode ? virtualKeyboardFloatPlacementRadius :  0

    //候选词
    readonly property var wordModel: model.words
    //候选列表高亮候选的索引
    property int globalCursorIndex : -1
    //可用输入法列表
    property var currentIMList : model.currentIMList
    //当前输入法名称
    property string uniqueName : model.uniqueName
    //当前输入法，组成为"uniqueName|localName|label"
    //TOOD 目前以“|”分割数据
    property string currentIM: "|||"

    //大小相关
    /*设置默认值，防止报错，fontSize为0时会报错，加载qml文件时height为0，会导致fontSize为0*/
    property real cardinalNumber: height == 0 ? 8 : (isFloatMode ? height/59 : dockReferenceHeight/64)
    property int preeditHeight: cardinalNumber * 3.8
    property int toolAndCandidateHeight: Math.max(0, view.contentHeight - keyboardLayoutHeight)
    property int keyboardLayoutHeight: cardinalNumber * 49
    property int keySpacing: cardinalNumber
    property int keyWidth: (virtualKeyboardContent.width - 5*cardinalNumber) * 2/31 - cardinalNumber
    property int spaceKeyWidth: keyWidth * 5.5 + keySpacing * 5
    property int keyHeight: cardinalNumber * 9
    property int firstRowKeyHeight: keyHeight * 7/9
    property int keyLableAlignment: keyWidth / 3
    property int keyIconAlignment: keyWidth / 3
    property int virtualKeyboardAvailableHeight: virtualKeyboard.height
    property int imListItemHeight: virtualKeyboardAvailableHeight * 1/10
    property int imListItemWidth: virtualKeyboardAvailableHeight * 5/13
    property real fontSize: keyHeight * 6/11 * 7/12
    property real shiftFontSize: fontSize / 2
    property real switchKeyFontSize: fontSize * 3/4
    property real fnSymbolKeyFontSize: fontSize * 3/4
    property real actionKeyFontSize: fontSize * 3/4
    property real preeditTextFontSize: fontSize * 3/4
    property real candidateFontSize: fontSize * 1.08
    property real imListFontSize: fontSize * 3/4
    property int toolbarSize: cardinalNumber * 3
    property int keyRadius: cardinalNumber
    property int longPressInterval: 1000
    property int shiftLeftMargin: cardinalNumber
    property int shiftTopMargin: cardinalNumber/2
    property int imLeftMargin: cardinalNumber
    property int dropShadowVerticalOffset: cardinalNumber/4

    //颜色相关
    SystemPalette { id: systemPalette }
    readonly property bool darkMode: systemPalette.window.hslLightness < systemPalette.windowText.hslLightness
    readonly property color keyTextColor: darkMode ? "#F5F7FA" : "black"
    readonly property color iconTint: darkMode ? keyTextColor : "transparent"
    readonly property color symbolHintColor: darkMode ? "#C4CEDA" : "#525e69"
    readonly property color preeditTextColor: darkMode ? "#CFDBE8" : "#46586b"
    readonly property color dragHandleColor: darkMode ? "#A9B6C4" : "#687481"

    property color virtualKeyboardColor: darkMode ? "#202329" : "#EBEDEF"   /*虚拟键盘背景色*/
    property color charKeyNormalColor: darkMode ? "#414752" : "#FFFFFF"    /*字符按键默认态颜色*/
    property color charKeyPressedColor: darkMode ? "#596371" : "#DDE0E4"   /*字符按键按下态颜色*/
    property color charKeyHoverColor: darkMode ? "#4C5461" : "#EDF1F5"    /*字符按键悬浮态颜色*/
    property color charKeyDropShadowColor: darkMode ? "#101216" : "#95A0AD"    /*字符按键偏移色*/

    property color actionKeyNormalColor: darkMode ? "#303641" : "#CED3D9"     /*动作按键默认态*/
    property color actionKeyPressedColor: darkMode ? "#515D6C" : "#A5ACB5"    /*动作按键按下态*/
    property color actionKeyHoverColor: darkMode ? "#3D4652" : "#C0C6CE"  /*动作按键悬浮态*/

    property color switchKeyNormalColor: actionKeyNormalColor     /*开关按键默认态*/
    property color switchKeyPressedColor: actionKeyPressedColor    /*开关按键按下态*/
    property color switchKeyOpenColor: darkMode ? "#246AB8" : "#3690F8"   /*开关按键开启态*/
    property color switchKeyOpenPressedColor: darkMode ? "#194E86" : "#2C73C6"    /*开关按键开启_按下态*/
    property color switchKeyHoverNormalColor: actionKeyHoverColor    /*开关按键默认hover态*/
    property color switchKeyHoverOpenColor: darkMode ? "#2973C4" : "#328AF0"  /*开关按键按下hover态*/
    property color switchKeyNormalDropShadowColor: charKeyDropShadowColor    /*开关按键默认偏移色*/
    property color switchKeyOpenDropShadowColor: darkMode ? "#12447B" : "#1174E5"    /*开关按键开启偏移色*/
    property color switchKeyOpenPressedDropShadowColor: darkMode ? "#0C325D" : "#165FB3"    /*开关按键开启_按下偏移色*/

    property color currentIMColor: darkMode ? candidateHighlightColor : "#328AF0"  /*输入法列表中当前输入法高亮*/
    property color candidateDefaultColor: darkMode ? "#F0F4FA" : "#262626"  /*候选词默认前景色*/
    property color candidateHighlightColor: darkMode ? "#91CAFF" : "#3790FA"  /*候选词高亮前景色*/
    property color preeditBottomColor: darkMode ? "#424A55" : "#E4E6E9" /*预编辑下方分割线颜色*/

    //圆角相关
    property int virtualKeyboardFloatPlacementRadius: 16

    //状态相关
    property string letterState: "NORMAL"
    property string symbolState: "NORMAL"
    property string fnSymbolState: "NORMAL"
    property string capslockState: "NORMAL"
    property string shiftState: "NORMAL"
    property string altState: "NORMAL"
    property string ctrlState: "NORMAL"
    property string winState: "NORMAL"
    property string changeIMState: "NORMAL"
    property string switchLayoutButtonState: "NORMAL"
    property string placementMode: isFloatMode ? "FLOAT" : "EXPANSION"

    //可见性相关
    property bool isToolbarVisible: true
    property bool isToolAreaVisible: false
    property bool isKeyBoardLayoutVisible: true
    property bool isAllLayoutListVisible: false
    property string dockLayout: "letters"
    property bool isCurrentIMListVisible: false
    property bool isShiftKeyLongPressed: shiftState === "LONG_PRESSED" ||
                                         shiftState === "OPEN_LONG_PRESSED"

    //内部使用
    signal showToolbar()
    signal showCandidateList()
    signal charKeyClicked()
    signal shiftClicked()
    signal altClicked()
    signal ctrlClicked()
    signal winClicked()

    //后台发送给前台的信号
    signal qmlUpdateCandidateList(var candidateList, int globalCursorIndex)
    signal qmlImDeactivated()

    // Only mirror presses from this keyboard. A candidate response must
    // confirm composition before showing any locally reconstructed text.
    property string rawCode: ""
    property int rawCaret: 0
    property bool confirmed: false
    property bool pendingEdit: false
    property bool correcting: false
    property bool hasChoices: false
    property bool replaying: false
    readonly property string localPreedit: confirmed && hasChoices && uniqueName === "rime"
                                           ? rawCode : ""

    Timer {
        id: unconfirmedTimeout
        interval: 600
        onTriggered: if (!confirmed) clearLocalCode()
    }

    Timer {
        id: correctionTimeout
        interval: 15000
        onTriggered: if (correcting) clearLocalCode()
    }

    function clearLocalCode() {
        replaying = false
        rawCode = ""
        rawCaret = 0
        confirmed = false
        pendingEdit = false
        correcting = false
    }

    function rememberPress(key, modifiers) {
        if (uniqueName !== "rime" || modifiers || key === 0xffe1 || key === 0xffe2) {
            clearLocalCode()
            return
        }
        if (key === 0xff08 || key === 0xffff) {
            var pos = rawCaret - (key === 0xff08 ? 1 : 0)
            if (pos < 0 || pos >= rawCode.length) return
            rawCode = rawCode.slice(0, pos) + rawCode.slice(pos + 1)
            rawCaret = pos
            pendingEdit = true
            if (!rawCode.length) clearLocalCode()
            return
        }
        if (key === 0xff51 || key === 0xff53) {
            rawCaret = Math.max(0, Math.min(rawCode.length, rawCaret + (key === 0xff51 ? -1 : 1)))
            return
        }
        if (key === 0xff52 || key === 0xff54 || key === 0xff55 || key === 0xff56) return
        // Microsoft double pinyin includes semicolon, backtick and the delimiter.
        if ((key >= 97 && key <= 122) || (rawCode.length && (key === 59 || key === 39 || key === 96))) {
            if (rawCode.length >= 96) { clearLocalCode(); return }
            rawCode = rawCode.slice(0, rawCaret) + String.fromCharCode(key) + rawCode.slice(rawCaret)
            ++rawCaret
            pendingEdit = true
            if (!confirmed && rawCode.length === 1) unconfirmedTimeout.restart()
            return
        }
        // Selection keys, space, return, escape, punctuation and shortcuts.
        clearLocalCode()
    }

    function observeChoices(available) {
        hasChoices = available
        // Esc's empty reply may arrive after the corrected keys were queued.
        if (replaying && !available) return
        replaying = false
        if (available && pendingEdit && rawCode.length) {
            confirmed = true
            correcting = false
            unconfirmedTimeout.stop()
            correctionTimeout.stop()
        } else if (!available) {
            // No candidates after an ordinary edit is not a commit signal.
            // Keep only an established composition for subsequent correction.
            if (confirmed && (pendingEdit || correcting)) {
                if (!correcting) correctionTimeout.restart()
                correcting = true
            } else clearLocalCode()
        }
        pendingEdit = false
    }

    readonly property var suggestion: {
        if (!manager.correction.enabled || !manager.correction.ready ||
                uniqueName !== "rime" || !confirmed || pendingEdit || !hasChoices ||
                rawCaret !== rawCode.length || Utils.getModifierKeyStates()) return null
        // A converted segment or an unrelated preedit must never be replaced.
        if (model.preeditText && (model.preeditText.replace(/ /g, "") !== rawCode ||
                                  model.preeditCaret !== model.preeditText.length)) return null
        const match = manager.correction.suggest(rawCode, keyboardLayoutArea.split)
        return match.code ? match : null
    }

    function applySuggestion() {
        if (!suggestion) return
        const code = suggestion.code
        if (!/^[a-z][a-z;]([a-z][a-z;]){1,3}$/.test(code)) return
        // Cancel the uncommitted composition, never backspace into the document.
        // Leave selection and commit to Rime and the user.
        processKeyEvent(0xff1b, Keycode.KEY_ESC, 0, false, 0)
        processKeyEvent(0xff1b, Keycode.KEY_ESC, 0, true, 0)
        replaying = true
        for (let i = 0; i < code.length; ++i) {
            const key = Keycode.printable[code[i]].code
            processKeyEvent(code.charCodeAt(i), key, 0, false, 0)
            processKeyEvent(code.charCodeAt(i), key, 0, true, 0)
        }
    }

    onQmlImDeactivated: clearLocalCode()
    Connections {
        target: virtualKeyboard.Window.window
        function onVisibleChanged() { if (!target.visible) virtualKeyboard.clearLocalCode() }
    }

    function processKeyEvent(key, keycode, modifierKeyStates, isRelease, time) {
        model.processKeyEvent(key, keycode, modifierKeyStates, isRelease, time)
        if (!isRelease) rememberPress(key, modifierKeyStates)
    }

    function selectCandidate(index) {
        model.selectCandidate(index)
        clearLocalCode()
    }

    function setCurrentIM(imName) {
        model.setCurrentIM(imName)
    }

    function hideVirtualKeyboard() {
        clearLocalCode()
        manager.hide()
    }

    function flipPlacementMode() {
        manager.flipPlacementMode()
    }

    function moveBy(offsetX, offsetY) {
        manager.moveBy(offsetX, offsetY)
    }

    function endDrag() {
        manager.endDrag()
    }

    Connections {
        target: virtualKeyboard
        onShowToolbar: {
            isToolbarVisible = true
        }
        onShowCandidateList: {
            isToolbarVisible = false
        }
        onQmlUpdateCandidateList: (candidateList, globalCursorIndex) => {
            virtualKeyboard.observeChoices(candidateList.length > 0)
            if(candidateList.length === 0) {
                showToolbar()
            } else {
                virtualKeyboard.globalCursorIndex = Math.max(0, globalCursorIndex)
                showCandidateList()
            }
        }
    }

    Component.onCompleted: {
        charKeyClicked.connect(onCharKeyClicked)
        shiftClicked.connect(onShiftClicked)
        ctrlClicked.connect(onCtrlClicked)
        altClicked.connect(onAltClicked)
        winClicked.connect(onWinClicked)
    }

    function onCharKeyClicked() {
        updateShiftKeyNormalState()
        ctrlState = "NORMAL"
        altState = "NORMAL"
        winState = "NORMAL"
    }

    function onShiftClicked() {
        ctrlState = "NORMAL"
        altState = "NORMAL"
        winState = "NORMAL"
    }

    function onCtrlClicked() {
        updateShiftKeyNormalState()
        altState = "NORMAL"
        winState = "NORMAL"
    }

    function onAltClicked() {
        updateShiftKeyNormalState()
        ctrlState = "NORMAL"
        winState = "NORMAL"
    }

    function onWinClicked() {
        updateShiftKeyNormalState()
        altState = "NORMAL"
        ctrlState = "NORMAL"
    }

    function updateShiftKeyNormalState() {
        if (!isShiftKeyLongPressed) {
            shiftState = "NORMAL"
        }
    }

    onUniqueNameChanged: {
        clearLocalCode()
        for(var i = 0; currentIMList && i<currentIMList.length; i++){
            if(currentIMList[i].includes(uniqueName)){
                currentIM = currentIMList[i]
            }
        }
    }

    Rectangle {
        id: virtualKeyboardContent
        color: virtualKeyboard.virtualKeyboardColor
        radius: virtualKeyboard.radius
        width: view.contentWidth
        height: view.contentHeight

        anchors.horizontalCenter: parent.horizontalCenter
        
        ToolbarAndCandidateArea {
            anchors.top: parent.top
            composition: model.preeditText || virtualKeyboard.localPreedit
            caret: model.preeditText ? model.preeditCaret : virtualKeyboard.rawCaret
        }

        KeyboardLayoutArea {
            id: keyboardLayoutArea
            anchors.bottom: virtualKeyboardContent.bottom
        }
        
    }
}
