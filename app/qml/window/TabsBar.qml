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
import Carat

// The tab bar: menu and workspaces buttons, the tabs of the current workspace (drag to reorder or
// onto the workspaces button), new tab and list of tabs. Only the view: the tabs themselves and
// everything done to them are in TerminalTabs.qml, which also slides the bar out in fullscreen.
Rectangle {
    id: tabBar

    // The TerminalTabs this bar belongs to.
    property var tabs

    readonly property int innerPadding: 6
    readonly property bool hovered: hoverHandler.hovered
    // A menu or a list of the bar is open: in fullscreen the bar must not slide away meanwhile.
    readonly property bool popupsOpen: tabMenu.visible || tabsMenu.visible
                                       || leftWorkspacesButton.popupOpened || rightWorkspacesButton.popupOpened
                                       || leftMenuButton.popupOpened || rightMenuButton.popupOpened

    // Scroll buttons are shown only when the tabs do not fit.
    readonly property bool overflow: tabList.contentWidth > tabList.width + 1

    function showCurrentTab() {
        tabList.showCurrentTab()
    }

    height: Math.max(28, Math.ceil(tabFont.height) + 2 * innerPadding)
    color: palette.window

    FontMetrics {
        id: tabFont
    }

    HoverHandler { id: hoverHandler }

    // Double click on the empty part of the bar opens a new tab. Tabs and buttons lie on top
    // and take their clicks themselves, so only the empty space reaches this area.
    MouseArea {
        anchors.fill: parent
        onDoubleClicked: tabBar.tabs.addTab()
    }

    RowLayout {
        anchors.fill: parent
        spacing: 0

        // At the very edge; the workspaces button comes after it.
        MenuButton {
            id: leftMenuButton
            tabs: tabBar.tabs
            side: "left"
            Layout.preferredWidth: tabBar.height
            visible: appSettings.menuButtonPosition === "left"
        }

        WorkspacesButton {
            id: leftWorkspacesButton
            tabs: tabBar.tabs
            side: "left"
            visible: appSettings.workspacesEnabled && appSettings.workspacesButtonPosition !== "right"
        }

        TabBarButton {
            size: tabBar.height
            text: "‹"
            visible: tabBar.overflow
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
            model: tabBar.tabs.tabsModel
            delegate: tabDelegate

            onWidthChanged: Qt.callLater(showCurrentTab)

            function scrollBy(delta) {
                var maxX = originX + Math.max(0, contentWidth - width)
                contentX = Math.max(originX, Math.min(maxX, contentX + delta))
            }

            function showCurrentTab() {
                if (tabBar.tabs.currentIndex >= 0 && tabBar.tabs.currentIndex < count)
                    positionViewAtIndex(tabBar.tabs.currentIndex, ListView.Contain)
            }

            // DRAG AND DROP of tabs. The dragged tab follows the pointer (a Translate over
            // its place in the list); it takes a neighbour's place once its edge passes
            // the middle of that neighbour, which then slides aside (moveDisplaced).
            // Tabs of other workspaces are in the list too, with no width: the neighbours
            // are the nearest tabs of the same workspace.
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
                var nextIndex = tabBar.tabs.neighbourInWorkspace(from, 1)
                var next = nextIndex >= 0 ? itemAtIndex(nextIndex) : null
                if (next && left > item.x + next.width / 2) {
                    tabBar.tabs.moveTab(from, nextIndex)
                    return
                }
                var previousIndex = tabBar.tabs.neighbourInWorkspace(from, -1)
                var previous = previousIndex >= 0 ? itemAtIndex(previousIndex) : null
                if (previous && left < item.x - previous.width / 2)
                    tabBar.tabs.moveTab(from, previousIndex)
            }

            WheelHandler {
                onWheel: (event) => {
                    var delta = event.angleDelta.y !== 0 ? event.angleDelta.y : event.angleDelta.x
                    tabList.scrollBy(-delta)
                }
            }
        }

        TabBarButton {
            size: tabBar.height
            text: "›"
            visible: tabBar.overflow
            enabled: !tabList.atXEnd
            autoRepeat: true
            onClicked: tabList.scrollBy(tabList.width / 2)
        }

        TabBarButton {
            size: tabBar.height
            text: "+"
            onClicked: tabBar.tabs.addTab()
        }

        TabBarButton {
            size: tabBar.height
            id: tabsMenuButton
            text: "▾"
            onClicked: tabsMenu.open()

            Menu {
                id: tabsMenu
                y: appSettings.tabBarPosition === "bottom" ? -height : tabsMenuButton.height
                x: tabsMenuButton.width - width
                onClosed: tabBar.tabs.focusCurrentTerminal()

                Instantiator {
                    model: tabBar.tabs.tabsModel
                    // Only the tabs of the current workspace.
                    delegate: MenuItem {
                        visible: model.workspace === tabBar.tabs.currentWorkspace
                        height: visible ? implicitHeight : 0
                        text: tabBar.tabs.tabName(model.customTitle, model.dir)
                        font.bold: index === tabBar.tabs.currentIndex
                        onTriggered: tabBar.tabs.currentIndex = index
                    }
                    onObjectAdded: (index, object) => tabsMenu.insertItem(index, object)
                    onObjectRemoved: (index, object) => tabsMenu.removeItem(object)
                }
            }
        }

        WorkspacesButton {
            id: rightWorkspacesButton
            tabs: tabBar.tabs
            side: "right"
            visible: appSettings.workspacesEnabled && appSettings.workspacesButtonPosition === "right"
        }

        MenuButton {
            id: rightMenuButton
            tabs: tabBar.tabs
            side: "right"
            Layout.preferredWidth: tabBar.height
            visible: appSettings.menuButtonPosition === "right"
        }
    }

    // Line between the tab bar and the terminal.
    Rectangle {
        anchors { left: parent.left; right: parent.right }
        y: appSettings.tabBarPosition === "bottom" ? 0 : parent.height - height
        height: 1
        color: palette.mid
    }

    // Right click on a tab.
    Menu {
        id: tabMenu
        property int tabIndex: -1

        MenuItem {
            text: qsTr("New Tab")
            onTriggered: tabBar.tabs.addTab()
        }
        MenuItem {
            text: qsTr("Rename...")
            onTriggered: tabBar.tabs.renameTab(tabMenu.tabIndex)
        }
        // "Move to workspace", only with workspaces on (a submenu cannot simply be hidden).
        Instantiator {
            model: appSettings.workspacesEnabled ? 1 : 0
            delegate: Menu {
                id: moveMenu
                title: qsTr("Move to workspace")

                Instantiator {
                    model: tabBar.tabs.workspacesModel
                    delegate: MenuItem {
                        text: model.name
                        enabled: tabMenu.tabIndex >= 0 && tabMenu.tabIndex < tabBar.tabs.tabsModel.count
                                 && model.uid !== tabBar.tabs.tabsModel.get(tabMenu.tabIndex).workspace
                        onTriggered: tabBar.tabs.moveTabToWorkspace(tabMenu.tabIndex, model.uid)
                    }
                    onObjectAdded: (index, object) => moveMenu.insertItem(index, object)
                    onObjectRemoved: (index, object) => moveMenu.removeItem(object)
                }
                MenuSeparator { }
                MenuItem {
                    text: qsTr("New workspace...")
                    onTriggered: tabBar.tabs.createWorkspace(tabMenu.tabIndex)
                }
            }
            onObjectAdded: (index, object) => tabMenu.insertMenu(2, object)
            onObjectRemoved: (index, object) => tabMenu.removeMenu(object)
        }
        MenuSeparator { }
        MenuItem {
            text: qsTr("Close Tab")
            onTriggered: tabBar.tabs.closeTab(tabMenu.tabIndex)
        }
        onClosed: tabBar.tabs.focusCurrentTerminal()
    }

    // DRAGGING A TAB ONTO THE WORKSPACES BUTTON: held there, the list opens; dropped on a
    // workspace of the list, the tab moves there.
    readonly property var workspacesButton: appSettings.workspacesButtonPosition === "right"
                                            ? rightWorkspacesButton : leftWorkspacesButton
    // The tab is over the button or its list: it does not reorder meanwhile.
    property bool tabDragOverWorkspaces: false

    function overItem(item, point) {
        if (!item || !item.visible)
            return false
        var p = item.mapFromItem(tabBar, point.x, point.y)
        return p.x >= 0 && p.y >= 0 && p.x < item.width && p.y < item.height
    }

    // point: the pointer, in tabBar coordinates.
    function tabDragMoved(point) {
        if (!appSettings.workspacesEnabled) {
            tabDragOverWorkspaces = false
            return
        }
        var overButton = overItem(workspacesButton, point)
        var dropIndex = workspacesButton.popupOpened ? workspacesButton.dropIndexAt(tabBar, point) : -1
        tabDragOverWorkspaces = overButton || dropIndex >= 0
                || (workspacesButton.popupOpened && workspacesButton.overPopup(tabBar, point))
        workspacesButton.setDropIndex(dropIndex)
        if (overButton && !workspacesButton.popupOpened) {
            if (!dragOpenTimer.running)
                dragOpenTimer.restart()
        } else {
            dragOpenTimer.stop()
        }
    }

    // Returns true if the tab was dropped on a workspace.
    function tabDragEnded(index, point) {
        dragOpenTimer.stop()
        var wasOver = tabDragOverWorkspaces
        tabDragOverWorkspaces = false
        if (!appSettings.workspacesEnabled || !workspacesButton.popupOpened)
            return false
        var dropIndex = workspacesButton.dropIndexAt(tabBar, point)
        workspacesButton.setDropIndex(-1)
        workspacesButton.closePopup()
        if (dropIndex < 0)
            return wasOver
        tabs.moveTabToWorkspace(index, tabs.workspacesModel.get(dropIndex).uid)
        return true
    }

    Timer {
        id: dragOpenTimer
        interval: 500
        onTriggered: tabBar.workspacesButton.openPopup()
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

            readonly property bool isCurrent: index === tabBar.tabs.currentIndex
            // Tabs of other workspaces stay in the list, invisible and without width.
            readonly property bool shown: model.workspace === tabBar.tabs.currentWorkspace
            // Where the tab was grabbed, from its left edge (see dragging below).
            readonly property real dragPressX: mouseArea.pressX

            visible: shown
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

            readonly property real markWidth: activityMark.visible ? activityMark.implicitWidth + innerPadding : 0
            width: shown ? Math.max(80, Math.min(label.implicitWidth + markWidth + closeButtonWidth + 3 * innerPadding, maxWidth + markWidth)) : 0
            height: ListView.view.height
            color: isCurrent ? palette.base
                             : (mouseArea.containsMouse ? Qt.darker(palette.window, 1.06) : palette.window)

            // Progress of the program in the tab (OSC 9;4): the tab fills up, red on an error,
            // amber when paused; without a number, a block slides to and fro.
            Rectangle {
                id: progressFill
                readonly property int state: appSettings.tabProgress ? model.progressState : 0
                readonly property bool sliding: state === 3 || (state === 1 && model.progressValue < 0)
                visible: state !== 0
                color: state === 2 ? "#d9534f" : (state === 4 ? "#e0a030" : palette.highlight)
                opacity: 0.3
                height: parent.height
                width: sliding ? parent.width / 4
                       : parent.width * (model.progressValue < 0 ? 1 : Math.max(0.03, model.progressValue / 100))
                x: sliding ? slideAnimation.position * (parent.width - width) : 0
                Behavior on width { enabled: !progressFill.sliding; NumberAnimation { duration: 200 } }

                QtObject {
                    id: slideAnimation
                    property real position: 0
                }
                SequentialAnimation {
                    running: progressFill.visible && progressFill.sliding
                    loops: Animation.Infinite
                    NumberAnimation { target: slideAnimation; property: "position"; from: 0; to: 1; duration: 900; easing.type: Easing.InOutQuad }
                    NumberAnimation { target: slideAnimation; property: "position"; from: 1; to: 0; duration: 900; easing.type: Easing.InOutQuad }
                }
            }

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
                        tabBar.tabs.currentIndex = index
                    }
                }
                onPositionChanged: (mouse) => {
                    if (!(mouse.buttons & Qt.LeftButton))
                        return
                    if (!dragging && Math.abs(mouse.x - pressX) < Qt.styleHints.startDragDistance)
                        return
                    dragging = true
                    tabBar.tabDragMoved(mapToItem(tabBar, mouse.x, mouse.y))
                    if (tabBar.tabDragOverWorkspaces)
                        return
                    tabList.dragPointerX = mapToItem(tabList.contentItem, mouse.x, mouse.y).x
                    tabList.dragStep(tab, index)
                }
                onReleased: (mouse) => {
                    if (dragging)
                        tabBar.tabDragEnded(index, mapToItem(tabBar, mouse.x, mouse.y))
                    dragging = false
                }
                onCanceled: {
                    dragging = false
                    tabBar.tabDragOverWorkspaces = false
                }
                onClicked: (mouse) => {
                    if (mouse.button === Qt.MiddleButton) {
                        if (appSettings.showTabCloseButtons)
                            tabBar.tabs.closeTab(index)
                    } else if (mouse.button === Qt.RightButton) {
                        tabMenu.tabIndex = index
                        tabMenu.popup()
                    } else {
                        tabBar.tabs.currentIndex = index
                    }
                }
                onDoubleClicked: (mouse) => {
                    if (mouse.button === Qt.LeftButton)
                        tabBar.tabs.renameTab(index)
                }
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 2 * innerPadding
                anchors.rightMargin: innerPadding
                spacing: 0

                // Something happened in the tab while it was out of sight: new output, or the bell
                // (a bigger, amber mark).
                Rectangle {
                    id: activityMark
                    readonly property bool marked: appSettings.tabActivity && (model.activity || model.bell)
                    visible: marked
                    Layout.alignment: Qt.AlignVCenter
                    Layout.rightMargin: innerPadding
                    implicitWidth: model.bell ? 8 : 6
                    implicitHeight: implicitWidth
                    radius: width / 2
                    color: model.bell ? "#e0a030" : palette.highlight
                }

                Label {
                    id: label
                    text: tabBar.tabs.tabName(model.customTitle, model.dir)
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
                    onClicked: tabBar.tabs.closeTab(index)
                }
            }

            // The current tab is marked with an accent line on its side towards the terminal.
            Rectangle {
                anchors { left: parent.left; right: parent.right }
                y: appSettings.tabBarPosition === "bottom" ? 0 : parent.height - height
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
