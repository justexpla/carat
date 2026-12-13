/*******************************************************************************
* Copyright (c) 2013-2021 "Filippo Scognamiglio"
* https://github.com/Swordfish90/cool-retro-term
*
* This file is part of cool-retro-term.
*
* cool-retro-term is free software: you can redistribute it and/or modify
* it under the terms of the GNU General Public License as published by
* the Free Software Foundation, either version 3 of the License, or
* (at your option) any later version.
*
* This program is distributed in the hope that it will be useful,
* but WITHOUT ANY WARRANTY; without even the implied warranty of
* MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
* GNU General Public License for more details.
*
* You should have received a copy of the GNU General Public License
* along with this program.  If not, see <http://www.gnu.org/licenses/>.
*******************************************************************************/
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQml.Models

Item {
    id: tabsRoot

    readonly property int innerPadding: 6
    readonly property string currentTitle: tabsModel.count > currentIndex
                                           ? tabName(tabsModel.get(currentIndex).customTitle, tabsModel.get(currentIndex).dir)
                                           : "carat"
    property int currentIndex: 0
    readonly property int count: tabsModel.count
    property size terminalSize: Qt.size(0, 0)

    // Tab model roles:
    //   customTitle  name given by the user; empty means "name it after the folder"
    //   dir          current folder of the tab, refreshed by refreshDirs()
    //   workDir      folder the tab's shell started in
    function newTabEntry(dir, customTitle) {
        return { "customTitle": customTitle || "", "dir": dir || "", "workDir": dir || "" }
    }

    // What a tab shows: the user's name, else the last part of its folder.
    function tabName(customTitle, dir) {
        if (customTitle)
            return customTitle
        if (dir) {
            var trimmed = dir.replace(/\/+$/, "")
            return trimmed === "" ? "/" : trimmed.substring(trimmed.lastIndexOf("/") + 1)
        }
        return qsTr("Terminal")
    }

    function addTab() {
        var dir = ""
        if (appSettings.newTabDirectory === "home") {
            dir = homeDir
        } else {
            var current = terminalsRepeater.itemAt(currentIndex)
            dir = current ? current.currentDir() : ""
        }
        var position = appSettings.newTabPosition === "afterCurrent" && tabsModel.count > 0
                ? currentIndex + 1 : tabsModel.count
        tabsModel.insert(position, newTabEntry(dir))
        currentIndex = position
        appRoot.scheduleSessionSave()
    }

    function renameTab(index) {
        if (index < 0 || index >= tabsModel.count)
            return
        renameDialog.tabIndex = index
        renameField.text = tabName(tabsModel.get(index).customTitle, tabsModel.get(index).dir)
        renameDialog.open()
    }

    function setCustomTitle(index, title) {
        if (index < 0 || index >= tabsModel.count)
            return
        tabsModel.setProperty(index, "customTitle", title.trim())
        appRoot.scheduleSessionSave()
    }

    // Folders change with every `cd`: there is no signal for it, so they are polled.
    function refreshDirs() {
        var changed = false
        for (var i = 0; i < tabsModel.count; i++) {
            var terminal = terminalsRepeater.itemAt(i)
            var dir = terminal ? terminal.currentDir() : ""
            if (dir && dir !== tabsModel.get(i).dir) {
                tabsModel.setProperty(i, "dir", dir)
                changed = true
            }
        }
        if (changed)
            appRoot.scheduleSessionSave()
    }

    function sessionData() {
        var tabs = []
        for (var i = 0; i < tabsModel.count; i++) {
            var tab = tabsModel.get(i)
            tabs.push({ "title": tab.customTitle, "dir": tab.dir || tab.workDir })
        }
        return { "currentIndex": currentIndex, "tabs": tabs }
    }

    function closeTab(index) {
        if (tabsModel.count <= 1) {
            terminalWindow.close()
            return
        }

        var current = currentIndex
        tabsModel.remove(index)
        // Keep the same tab selected when a tab before it goes away.
        currentIndex = index < current ? current - 1 : Math.min(current, tabsModel.count - 1)
        appRoot.scheduleSessionSave()
    }

    // Drag and drop of tabs. The terminals are moved too, not recreated: Repeater keeps its items
    // on a model move and StackLayout follows the new order, so the shells keep running.
    function moveTab(from, to) {
        if (from === to || from < 0 || to < 0 || from >= tabsModel.count || to >= tabsModel.count)
            return
        var current = currentIndex
        tabsModel.move(from, to, 1)
        // The same tab stays current.
        if (current === from)
            currentIndex = to
        else if (from < current && to >= current)
            currentIndex = current - 1
        else if (from > current && to <= current)
            currentIndex = current + 1
        appRoot.scheduleSessionSave()
    }

    function focusCurrentTerminal() {
        if (renameDialog.visible)
            return
        if (findBar.visible) {
            findBar.focusField()
            return
        }
        var terminal = terminalsRepeater.itemAt(currentIndex)
        if (terminal)
            terminal.activate()
    }

    // SEARCH //////////////////////////////////////////////////////////////////
    // The terminal the find bar searched last: its match is cleared when another one is searched.
    property var findTerminal: null

    function openFind() {
        findBar.open()
    }

    function findInCurrentTerminal(text, direction) {
        var terminal = terminalsRepeater.itemAt(currentIndex)
        if (findTerminal && findTerminal !== terminal)
            findTerminal.clearFind()
        findTerminal = terminal
        if (terminal)
            terminal.find(text, direction)
    }

    function closeFind() {
        if (findTerminal)
            findTerminal.clearFind()
        findTerminal = null
        focusCurrentTerminal()
    }

    onCurrentIndexChanged: {
        // The open find bar follows the tab switched to.
        if (findBar.visible && findBar.text !== "")
            Qt.callLater(function() { tabsRoot.findInCurrentTerminal(findBar.text, 0) })
        Qt.callLater(tabList.showCurrentTab)
        appRoot.scheduleSessionSave()
    }

    ListModel {
        id: tabsModel
    }

    Component.onCompleted: {
        var session = terminalWindow.initialSession
        if (session && session.tabs && session.tabs.length > 0) {
            for (var i = 0; i < session.tabs.length; i++)
                tabsModel.append(newTabEntry(session.tabs[i].dir, session.tabs[i].title))
            currentIndex = Math.max(0, Math.min(session.currentIndex || 0, tabsModel.count - 1))
        } else {
            // The first tab starts where carat was started.
            tabsModel.append(newTabEntry(""))
            currentIndex = 0
        }
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: tabsRoot.refreshDirs()
    }

    // Right click on a tab.
    Menu {
        id: tabMenu
        property int tabIndex: -1

        MenuItem {
            text: qsTr("New Tab")
            onTriggered: tabsRoot.addTab()
        }
        MenuItem {
            text: qsTr("Rename...")
            onTriggered: tabsRoot.renameTab(tabMenu.tabIndex)
        }
        MenuSeparator { }
        MenuItem {
            text: qsTr("Close Tab")
            onTriggered: tabsRoot.closeTab(tabMenu.tabIndex)
        }
        onClosed: tabsRoot.focusCurrentTerminal()
    }

    // A dialog inside the terminal window: a separate window would end up under the terminal.
    Dialog {
        id: renameDialog
        property int tabIndex: -1

        parent: Overlay.overlay
        anchors.centerIn: parent
        modal: true
        title: qsTr("Rename tab")
        standardButtons: Dialog.Ok | Dialog.Cancel

        ColumnLayout {
            anchors.fill: parent
            TextField {
                id: renameField
                Layout.preferredWidth: 320
                Layout.fillWidth: true
                placeholderText: qsTr("Folder name")
                onAccepted: renameDialog.accept()
            }
            Label {
                text: qsTr("Leave empty to name the tab after its folder.")
                opacity: 0.7
            }
        }

        onOpened: {
            renameField.forceActiveFocus()
            renameField.selectAll()
        }
        onAccepted: tabsRoot.setCustomTitle(tabIndex, renameField.text)
        onClosed: tabsRoot.focusCurrentTerminal()
    }

    FontMetrics {
        id: tabFont
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        Rectangle {
            id: tabRow
            Layout.fillWidth: true
            Layout.preferredHeight: Math.max(28, Math.ceil(tabFont.height) + 2 * innerPadding)
            color: palette.window
            // Hidden in fullscreen, like in Guake.
            visible: !terminalWindow.fullscreen && !(appSettings.hideSingleTabBar && tabsModel.count <= 1)

            // Scroll buttons are shown only when the tabs do not fit.
            readonly property bool overflow: tabList.contentWidth > tabList.width + 1

            // Double click on the empty part of the bar opens a new tab. Tabs and buttons lie on top
            // and take their clicks themselves, so only the empty space reaches this area.
            MouseArea {
                anchors.fill: parent
                onDoubleClicked: tabsRoot.addTab()
            }

            RowLayout {
                anchors.fill: parent
                spacing: 0

                TabBarButton {
                    size: tabRow.height
                    text: "‹"
                    visible: tabRow.overflow
                    enabled: !tabList.atXBeginning
                    autoRepeat: true
                    onClicked: tabList.scrollBy(-tabList.width / 2)
                }

                ListView {
                    id: tabList
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    orientation: ListView.Horizontal
                    clip: true
                    interactive: false
                    boundsBehavior: Flickable.StopAtBounds
                    model: tabsModel
                    delegate: tabDelegate

                    onWidthChanged: Qt.callLater(showCurrentTab)

                    function scrollBy(delta) {
                        var maxX = originX + Math.max(0, contentWidth - width)
                        contentX = Math.max(originX, Math.min(maxX, contentX + delta))
                    }

                    function showCurrentTab() {
                        if (tabsRoot.currentIndex >= 0 && tabsRoot.currentIndex < count)
                            positionViewAtIndex(tabsRoot.currentIndex, ListView.Contain)
                    }

                    // DRAG AND DROP of tabs. The dragged tab follows the pointer (a Translate over
                    // its place in the list); it takes a neighbour's place once its edge passes
                    // the middle of that neighbour, which then slides aside (moveDisplaced).
                    property real dragPointerX: 0  // pointer, in content coordinates

                    moveDisplaced: Transition {
                        NumberAnimation { property: "x"; duration: 150; easing.type: Easing.OutCubic }
                    }

                    // Left edge of the dragged tab as drawn, kept inside the tab bar.
                    function dragLeft(item) {
                        var left = dragPointerX - item.dragPressX
                        return Math.max(originX, Math.min(left, originX + contentWidth - item.width))
                    }

                    function dragStep(item, from) {
                        // Past an edge, the tabs scroll so that hidden ones can be reached.
                        var pointerInView = dragPointerX - contentX
                        if (pointerInView < 0)
                            scrollBy(-20)
                        else if (pointerInView > width)
                            scrollBy(20)

                        var left = dragLeft(item)
                        var next = itemAtIndex(from + 1)
                        if (next && left > item.x + next.width / 2) {
                            tabsRoot.moveTab(from, from + 1)
                            return
                        }
                        var previous = itemAtIndex(from - 1)
                        if (previous && left < item.x - previous.width / 2)
                            tabsRoot.moveTab(from, from - 1)
                    }

                    WheelHandler {
                        onWheel: (event) => {
                            var delta = event.angleDelta.y !== 0 ? event.angleDelta.y : event.angleDelta.x
                            tabList.scrollBy(-delta)
                        }
                    }
                }

                TabBarButton {
                    size: tabRow.height
                    text: "›"
                    visible: tabRow.overflow
                    enabled: !tabList.atXEnd
                    autoRepeat: true
                    onClicked: tabList.scrollBy(tabList.width / 2)
                }

                TabBarButton {
                    size: tabRow.height
                    text: "+"
                    onClicked: tabsRoot.addTab()
                }

                TabBarButton {
                    size: tabRow.height
                    id: tabsMenuButton
                    text: "▾"
                    onClicked: tabsMenu.open()

                    Menu {
                        id: tabsMenu
                        y: tabsMenuButton.height
                        x: tabsMenuButton.width - width
                        onClosed: tabsRoot.focusCurrentTerminal()

                        Instantiator {
                            model: tabsModel
                            delegate: MenuItem {
                                text: tabsRoot.tabName(model.customTitle, model.dir)
                                font.bold: index === tabsRoot.currentIndex
                                onTriggered: tabsRoot.currentIndex = index
                            }
                            onObjectAdded: (index, object) => tabsMenu.insertItem(index, object)
                            onObjectRemoved: (index, object) => tabsMenu.removeItem(object)
                        }
                    }
                }
            }

            // Line between the tab bar and the terminal.
            Rectangle {
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: 1
                color: palette.mid
            }
        }

        StackLayout {
            id: stack
            Layout.fillWidth: true
            Layout.fillHeight: true
            currentIndex: tabsRoot.currentIndex

            Repeater {
                id: terminalsRepeater
                model: tabsModel
                TerminalContainer {
                    id: terminalDelegate
                    property bool shouldHaveFocus: terminalWindow.active && StackLayout.isCurrentItem
                    isActive: StackLayout.isCurrentItem
                    onShouldHaveFocusChanged: {
                        if (shouldHaveFocus) {
                            tabsRoot.focusCurrentTerminal()
                        }
                    }
                    onFindFinished: (found, index, total) => {
                        if (isActive)
                            findBar.setResult(found, index, total)
                    }
                    Component.onDestruction: {
                        if (tabsRoot.findTerminal === terminalDelegate)
                            tabsRoot.findTerminal = null
                    }
                    initialWorkDir: model.workDir
                    // The shell sets the title at every prompt: a good moment to look at the folder.
                    onTitleChanged: Qt.callLater(tabsRoot.refreshDirs)
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    onSessionFinished: tabsRoot.closeTab(index)
                    onTerminalSizeChanged: updateTerminalSize()

                    function updateTerminalSize() {
                        // Every tab will have the same size so we can simply take the first one.
                        if (index == 0) {
                            tabsRoot.terminalSize = terminalSize
                        }
                    }
                }
            }
        }
    }

    // Over the terminals, at the right; under the tab bar or at the bottom (see the Carat settings).
    FindBar {
        id: findBar
        z: 10
        anchors.right: parent.right
        anchors.rightMargin: 12
        y: appSettings.findBarPosition === "top"
           ? stack.y + 8
           : stack.y + stack.height - height - 8
        onSearch: (text, direction) => tabsRoot.findInCurrentTerminal(text, direction)
        onClosed: tabsRoot.closeFind()
    }

    // A square button of the tab bar; it never takes the keyboard focus away from the terminal.
    // (Inline components cannot see the ids of this file, hence the size property.)
    component TabBarButton: ToolButton {
        property real size: 28
        focusPolicy: Qt.NoFocus
        Layout.fillHeight: true
        Layout.preferredWidth: size
        padding: 0
        font.pixelSize: Math.round(size * 0.55)
    }

    Component {
        id: tabDelegate

        Rectangle {
            id: tab

            readonly property bool isCurrent: index === tabsRoot.currentIndex
            // Where the tab was grabbed, from its left edge (see dragging below).
            readonly property real dragPressX: mouseArea.pressX

            // Dragged: drawn under the pointer and above its neighbours; dropped: slides into place.
            z: mouseArea.dragging ? 1 : 0
            transform: Translate {
                x: mouseArea.dragging ? tabList.dragLeft(tab) - tab.x : 0
                Behavior on x {
                    enabled: !mouseArea.dragging
                    NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
                }
            }
            // Once the list has laid the tab out at its new place, it may have to move on.
            onXChanged: if (mouseArea.dragging) Qt.callLater(tabList.dragStep, tab, index)
            // The limit is set in characters, like in Guake.
            readonly property real closeButtonWidth: closeButton.visible ? closeButton.width : innerPadding
            readonly property real maxWidth: tabFont.averageCharacterWidth * appSettings.tabMaxWidth
                                             + closeButtonWidth + 3 * innerPadding

            width: Math.max(80, Math.min(label.implicitWidth + closeButtonWidth + 3 * innerPadding, maxWidth))
            height: ListView.view.height
            color: isCurrent ? palette.base
                             : (mouseArea.containsMouse ? Qt.darker(palette.window, 1.06) : palette.window)

            MouseArea {
                id: mouseArea
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton

                // Drag to reorder: the tab moves once the pointer went past the drag distance.
                property real pressX: 0
                property bool dragging: false

                onPressed: (mouse) => {
                    if (mouse.button === Qt.LeftButton) {
                        pressX = mouse.x
                        dragging = false
                        tabsRoot.currentIndex = index
                    }
                }
                onPositionChanged: (mouse) => {
                    if (!(mouse.buttons & Qt.LeftButton))
                        return
                    if (!dragging && Math.abs(mouse.x - pressX) < Qt.styleHints.startDragDistance)
                        return
                    dragging = true
                    tabList.dragPointerX = mapToItem(tabList.contentItem, mouse.x, mouse.y).x
                    tabList.dragStep(tab, index)
                }
                onReleased: dragging = false
                onCanceled: dragging = false
                onClicked: (mouse) => {
                    if (mouse.button === Qt.MiddleButton) {
                        if (appSettings.showTabCloseButtons)
                            tabsRoot.closeTab(index)
                    } else if (mouse.button === Qt.RightButton) {
                        tabMenu.tabIndex = index
                        tabMenu.popup()
                    } else {
                        tabsRoot.currentIndex = index
                    }
                }
                onDoubleClicked: (mouse) => {
                    if (mouse.button === Qt.LeftButton)
                        tabsRoot.renameTab(index)
                }
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 2 * innerPadding
                anchors.rightMargin: innerPadding
                spacing: 0

                Label {
                    id: label
                    text: tabsRoot.tabName(model.customTitle, model.dir)
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignVCenter
                }

                ToolButton {
                    id: closeButton
                    visible: appSettings.showTabCloseButtons
                    text: "×"
                    focusPolicy: Qt.NoFocus
                    flat: true
                    padding: 2
                    Layout.preferredWidth: tab.height - 8
                    Layout.preferredHeight: tab.height - 8
                    Layout.alignment: Qt.AlignVCenter
                    onClicked: tabsRoot.closeTab(index)
                }
            }

            // The current tab is marked with an accent line at its bottom.
            Rectangle {
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: 2
                color: palette.highlight
                visible: tab.isCurrent
            }

            // Separator between tabs: visible, but softer than the text.
            Rectangle {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: 1
                height: parent.height - 2 * innerPadding
                color: palette.mid
            }
        }
    }
}
