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
import QtQuick.Window
import QtQuick.Controls
import CoolRetroTerm 1.0

import "menus"

ApplicationWindow {
    id: terminalWindow

    width: 1024
    height: 768

    // Like Guake: stick to the top edge of the screen, full width and half of the height.
    readonly property real dropDownHeightRatio: 0.5

    function placeAtTop() {
        x = screen.virtualX
        y = screen.virtualY
        width = screen.width
        height = Math.round(screen.height * dropDownHeightRatio)
    }

    // Started with --hidden (e.g. on login): the window waits for the hotkey.
    property bool startHidden: false

    // Show the window once it is ready.
    Component.onCompleted: {
        placeAtTop()
        if (!startHidden)
            visible = true
    }

    minimumWidth: 320
    minimumHeight: 240

    visible: false

    // No title bar or borders from the window manager: closing is done from the context menu.
    // Like Guake, the terminal stays above other windows.
    flags: Qt.Window | Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint

    // Out of the taskbar with the EWMH "skip taskbar" state; a tool window (Qt.Tool) would do it
    // too, but window managers do not let tool windows go fullscreen.
    TaskbarHint {
        window: terminalWindow
        skipTaskbar: !appSettings.showInTaskbar
    }

    // Dialogs (Settings, About) open centered over the terminal, which stays in view: changes to
    // the profile show at once. They are modal and stay on top (see SettingsWindow.qml and
    // AboutDialog.qml), so the always-on-top terminal neither covers them nor reacts meanwhile.
    function showDialog(dialog) {
        appRoot.showWindows()
        dialog.screen = terminalWindow.screen
        // Smaller than they would like on small screens.
        if (dialog.preferredWidth !== undefined)
            dialog.width = Math.min(dialog.preferredWidth, screen.width - 40)
        if (dialog.preferredHeight !== undefined)
            dialog.height = Math.min(dialog.preferredHeight, screen.height - 80)
        dialog.x = screen.virtualX + Math.round((screen.width - dialog.width) / 2)
        dialog.y = screen.virtualY + Math.round((screen.height - dialog.height) / 2)
        dialog.show()
        dialog.raise()
        dialog.requestActivate()
    }

    // Tabs to open instead of a single new one (see appRoot.restoreSession()).
    property var initialSession: null

    function sessionData() {
        return terminalTabs.sessionData()
    }

    property bool fullscreen: false
    onFullscreenChanged: {
        if (!visible)
            return
        if (fullscreen) {
            showFullScreen()
        } else {
            showNormal()
            placeAtTop()
            restartKeepingPlacement()
        }
    }

    // Shows the window the way it was left: fullscreen, or at the top of the screen.
    function showDropDown() {
        if (fullscreen) {
            showFullScreen()
        } else {
            placeAtTop()
            showNormal()
            restartKeepingPlacement()
        }
    }

    // The window manager can leave fullscreen on its own: keep the flag (tab bar, menu) in step.
    onVisibilityChanged: function(state) {
        if (state === Window.FullScreen && !fullscreen)
            fullscreen = true
        else if (state === Window.Windowed && fullscreen)
            fullscreen = false
    }

    // Leaving fullscreen, the window manager restores the size it remembers, sometimes late and
    // sometimes the fullscreen one. The window has no borders to resize it by hand, so out of
    // fullscreen any other geometry than the drop-down one is put back.
    function isPlacedAtTop() {
        return x === screen.virtualX && y === screen.virtualY && width === screen.width
                && height === Math.round(screen.height * dropDownHeightRatio)
    }

    // A few attempts after each show or fullscreen exit, so as not to fight a window manager
    // that insists on its own geometry.
    property int placementAttempts: 0

    function restartKeepingPlacement() {
        placementAttempts = 0
        keepPlacementTimer.restart()
    }

    Timer {
        id: keepPlacementTimer
        interval: 200
        onTriggered: {
            if (!terminalWindow.visible || terminalWindow.fullscreen || terminalWindow.isPlacedAtTop())
                return
            if (terminalWindow.placementAttempts >= 5)
                return
            terminalWindow.placementAttempts++
            terminalWindow.placeAtTop()
        }
    }

    onXChanged: if (visible && !fullscreen) keepPlacementTimer.restart()
    onYChanged: if (visible && !fullscreen) keepPlacementTimer.restart()
    onWidthChanged: if (visible && !fullscreen) keepPlacementTimer.restart()
    onHeightChanged: if (visible && !fullscreen) keepPlacementTimer.restart()

    menuBar: WindowMenu { }

    property real normalizedWindowScale: 1024 / ((0.5 * width + 0.5 * height))

    color: "#00000000"

    title: terminalTabs.currentTitle

    Action {
        id: fullscreenAction
        text: qsTr("Fullscreen")
        enabled: !appSettings.isMacOS
        shortcut: StandardKey.FullScreen
        onTriggered: fullscreen = !fullscreen
        checkable: true
        checked: fullscreen
    }
    Action {
        id: quitAction
        text: qsTr("Quit")
        shortcut: appSettings.isMacOS ? StandardKey.Close : "Ctrl+Shift+Q"
        onTriggered: appRoot.quit()
    }
    Action {
        id: showsettingsAction
        text: qsTr("Settings")
        onTriggered: showDialog(settingsWindow)
    }
    Action {
        id: copyAction
        text: qsTr("Copy")
        shortcut: appSettings.isMacOS ? StandardKey.Copy : "Ctrl+Shift+C"
    }
    Action {
        id: pasteAction
        text: qsTr("Paste")
        shortcut: appSettings.isMacOS ? StandardKey.Paste : "Ctrl+Shift+V"
    }
    Action {
        id: findAction
        text: qsTr("Find...")
        shortcut: appSettings.isMacOS ? StandardKey.Find : "Ctrl+Shift+F"
        onTriggered: terminalTabs.openFind()
    }
    Action {
        id: zoomIn
        text: qsTr("Zoom In")
        shortcut: StandardKey.ZoomIn
        onTriggered: appSettings.incrementScaling()
    }
    Action {
        id: zoomOut
        text: qsTr("Zoom Out")
        shortcut: StandardKey.ZoomOut
        onTriggered: appSettings.decrementScaling()
    }
    Action {
        id: showAboutAction
        text: qsTr("About")
        onTriggered: showDialog(aboutDialog)
    }
    Action {
        id: newTabAction
        text: qsTr("New Tab")
        shortcut: appSettings.isMacOS ? "Meta+T" : "Ctrl+Shift+T"
        onTriggered: terminalTabs.addTab()
    }
    Action {
        id: closeTabAction
        text: qsTr("Close Tab")
        shortcut: appSettings.isMacOS ? "Meta+W" : "Ctrl+Shift+W"
        onTriggered: terminalTabs.closeTab(terminalTabs.currentIndex)
    }
    // Profile hotkeys (see appSettings.profileShortcuts), as many as there are. Each Shortcut sits
    // in an item: that is how it finds its window (Instantiator objects have no item parent).
    Repeater {
        model: appSettings.profileShortcuts
        delegate: Item {
            required property var modelData
            Shortcut {
                sequence: modelData.sequence
                enabled: modelData.sequence !== ""
                context: Qt.WindowShortcut
                onActivated: appSettings.toggleProfile(modelData.name)
            }
        }
    }
    Shortcut {
        sequence: appSettings.isMacOS ? "Meta+1" : "Alt+1"
        context: Qt.WindowShortcut
        onActivated: if (terminalTabs.count > 0) terminalTabs.currentIndex = 0
    }
    Shortcut {
        sequence: appSettings.isMacOS ? "Meta+2" : "Alt+2"
        context: Qt.WindowShortcut
        onActivated: if (terminalTabs.count > 1) terminalTabs.currentIndex = 1
    }
    Shortcut {
        sequence: appSettings.isMacOS ? "Meta+3" : "Alt+3"
        context: Qt.WindowShortcut
        onActivated: if (terminalTabs.count > 2) terminalTabs.currentIndex = 2
    }
    Shortcut {
        sequence: appSettings.isMacOS ? "Meta+4" : "Alt+4"
        context: Qt.WindowShortcut
        onActivated: if (terminalTabs.count > 3) terminalTabs.currentIndex = 3
    }
    Shortcut {
        sequence: appSettings.isMacOS ? "Meta+5" : "Alt+5"
        context: Qt.WindowShortcut
        onActivated: if (terminalTabs.count > 4) terminalTabs.currentIndex = 4
    }
    Shortcut {
        sequence: appSettings.isMacOS ? "Meta+6" : "Alt+6"
        context: Qt.WindowShortcut
        onActivated: if (terminalTabs.count > 5) terminalTabs.currentIndex = 5
    }
    Shortcut {
        sequence: appSettings.isMacOS ? "Meta+7" : "Alt+7"
        context: Qt.WindowShortcut
        onActivated: if (terminalTabs.count > 6) terminalTabs.currentIndex = 6
    }
    Shortcut {
        sequence: appSettings.isMacOS ? "Meta+8" : "Alt+8"
        context: Qt.WindowShortcut
        onActivated: if (terminalTabs.count > 7) terminalTabs.currentIndex = 7
    }
    Shortcut {
        sequence: appSettings.isMacOS ? "Meta+9" : "Alt+9"
        context: Qt.WindowShortcut
        onActivated: if (terminalTabs.count > 8) terminalTabs.currentIndex = 8
    }
    TerminalTabs {
        id: terminalTabs
        width: parent.width
        height: (parent.height + Math.abs(y))
    }
    Loader {
        anchors.centerIn: parent
        active: appSettings.showTerminalSize
        sourceComponent: SizeOverlay {
            z: 3
            terminalSize: terminalTabs.terminalSize
        }
    }
    onClosing: {
        appRoot.closeWindow(terminalWindow)
    }
}
