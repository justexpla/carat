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
    readonly property string currentTitle: tabLabel(tabsModel.count > currentIndex ? tabsModel.get(currentIndex).title : "")
    property int currentIndex: 0
    readonly property int count: tabsModel.count
    property size terminalSize: Qt.size(0, 0)

    function normalizeTitle(rawTitle) {
        if (rawTitle === undefined || rawTitle === null) {
            return ""
        }
        return String(rawTitle).trim()
    }

    // What a tab shows: its title, or a placeholder while the shell has not set one.
    function tabLabel(title) {
        return title ? title : qsTr("Terminal")
    }

    function addTab() {
        tabsModel.append({ title: "" })
        currentIndex = tabsModel.count - 1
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
    }

    function focusCurrentTerminal() {
        var terminal = terminalsRepeater.itemAt(currentIndex)
        if (terminal)
            terminal.activate()
    }

    onCurrentIndexChanged: Qt.callLater(tabList.showCurrentTab)

    ListModel {
        id: tabsModel
    }

    Component.onCompleted: addTab()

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
                                text: tabsRoot.tabLabel(model.title)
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
                    property bool shouldHaveFocus: terminalWindow.active && StackLayout.isCurrentItem
                    isActive: StackLayout.isCurrentItem
                    onShouldHaveFocusChanged: {
                        if (shouldHaveFocus) {
                            activate()
                        }
                    }
                    onTitleChanged: tabsModel.setProperty(index, "title", normalizeTitle(title))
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
            // The limit is set in characters, like in Guake.
            readonly property real maxWidth: tabFont.averageCharacterWidth * appSettings.tabMaxWidth
                                             + closeButton.width + 3 * innerPadding

            width: Math.max(80, Math.min(label.implicitWidth + closeButton.width + 3 * innerPadding, maxWidth))
            height: ListView.view.height
            color: isCurrent ? palette.base
                             : (mouseArea.containsMouse ? Qt.darker(palette.window, 1.06) : palette.window)

            MouseArea {
                id: mouseArea
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                onClicked: (mouse) => {
                    if (mouse.button === Qt.MiddleButton)
                        tabsRoot.closeTab(index)
                    else
                        tabsRoot.currentIndex = index
                }
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 2 * innerPadding
                anchors.rightMargin: innerPadding
                spacing: 0

                Label {
                    id: label
                    text: tabsRoot.tabLabel(model.title)
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignVCenter
                }

                ToolButton {
                    id: closeButton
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
