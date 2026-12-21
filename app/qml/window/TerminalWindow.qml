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
import Carat


ApplicationWindow {
    id: terminalWindow

    width: 1024
    height: 768

    // The whole screen; on macOS without the menu bar, which would cover the tabs, and the Dock.
    readonly property rect screenArea: appSettings.isMacOS
            ? taskbarHint.availableArea
            : Qt.rect(screen.virtualX, screen.virtualY, screen.width, screen.height)

    // Like Guake: at the top (or bottom) edge of the screen, with the size and alignment of the
    // General settings. Re-placed at once when they change.
    readonly property rect dropDownRect: {
        var w = Math.round(screenArea.width * Math.max(10, Math.min(100, appSettings.windowWidthPercent)) / 100)
        var h = Math.round(screenArea.height * Math.max(10, Math.min(100, appSettings.windowHeightPercent)) / 100)
        var align = appSettings.windowHorizontalAlignment
        var left = align === "left" ? 0 : (align === "right" ? screenArea.width - w : Math.round((screenArea.width - w) / 2))
        var top = appSettings.windowVerticalPosition === "bottom" ? screenArea.height - h : 0
        return Qt.rect(screenArea.x + left, screenArea.y + top, w, h)
    }
    onDropDownRectChanged: if (visible && !fullscreen) placeDropDown()

    function placeDropDown() {
        x = dropDownRect.x
        y = dropDownRect.y
        width = dropDownRect.width
        height = dropDownRect.height
    }

    // Started with --hidden (e.g. on login): the window waits for the hotkey.
    property bool startHidden: false

    // Show the window once it is ready.
    Component.onCompleted: {
        placeDropDown()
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
        id: taskbarHint
        window: terminalWindow
        skipTaskbar: !appSettings.showInTaskbar
    }

    function activateFromOutside() {
        taskbarHint.activate()
    }

    // Dialogs (Settings, About) open centered over the terminal, which stays in view: changes to
    // the profile show at once. They are modal and stay on top (see SettingsWindow.qml and
    // AboutDialog.qml), so the always-on-top terminal neither covers them nor reacts meanwhile.
    function showDialog(dialog) {
        appRoot.showWindow()
        dialog.screen = terminalWindow.screen
        // Smaller than they would like on small screens.
        if (dialog.preferredWidth !== undefined)
            dialog.width = Math.min(dialog.preferredWidth, screen.width - 40)
        if (dialog.preferredHeight !== undefined)
            dialog.height = Math.min(dialog.preferredHeight, screen.height - 80)
        dialogPlacement.start(dialog, screen.virtualX + Math.round((screen.width - dialog.width) / 2),
                              screen.virtualY + Math.round((screen.height - dialog.height) / 2))
        dialog.show()
        dialog.raise()
        dialog.requestActivate()
    }

    // Cinnamon and MATE ignore the place a new window asks for: they put it where the terminal
    // leaves room, in a corner below it. Once the window is shown, asking again works.
    Timer {
        id: dialogPlacement
        property var dialog: null
        property point place
        property int attempts: 0

        function start(newDialog, x, y) {
            dialog = newDialog
            place = Qt.point(x, y)
            attempts = 0
            move()
            restart()
        }

        function move() {
            dialog.x = place.x
            dialog.y = place.y
        }

        interval: 40
        repeat: true
        onTriggered: {
            // A little off is the frame of the window, which not every window manager counts alike.
            var misplaced = Math.abs(dialog.x - place.x) > 60 || Math.abs(dialog.y - place.y) > 60
            if (misplaced)
                move()
            // Only at first: later it is the user who moves the window.
            if (++attempts >= 10 || !dialog.visible)
                stop()
        }
    }

    // Tabs to open instead of a single new one (see appRoot.restoreSession()).
    property var initialSession: null

    function importWorkspaces(workspaces) {
        terminalTabs.importWorkspaces(workspaces)
    }

    function saveTabContents() {
        terminalTabs.saveContents()
    }

    function sessionData() {
        return terminalTabs.sessionData()
    }

    // For the settings: turning workspaces off keeps only the current one.
    readonly property int workspaceCount: terminalTabs.workspaceCount
    function otherWorkspacesTabCount() {
        return terminalTabs.otherWorkspacesTabCount()
    }
    function closeOtherWorkspaces() {
        terminalTabs.closeOtherWorkspaces()
    }

    property bool fullscreen: false
    onFullscreenChanged: {
        if (!visible)
            return
        if (fullscreen) {
            showFullScreen()
        } else {
            showNormal()
            placeDropDown()
            restartKeepingPlacement()
        }
    }

    // Shows the window the way it was left: fullscreen, or at the edge of the screen.
    function showDropDown() {
        if (fullscreen) {
            showFullScreen()
        } else {
            placeDropDown()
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
    function isPlaced() {
        return x === dropDownRect.x && y === dropDownRect.y && width === dropDownRect.width
                && height === dropDownRect.height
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
            if (!terminalWindow.visible || terminalWindow.fullscreen || terminalWindow.isPlaced())
                return
            if (terminalWindow.placementAttempts >= 5)
                return
            terminalWindow.placementAttempts++
            terminalWindow.placeDropDown()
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
        shortcut: appSettings.hotkeyList.sequences.fullscreen || ""
        onTriggered: fullscreen = !fullscreen
        checkable: true
        checked: fullscreen
    }
    Action {
        id: quitAction
        text: qsTr("Quit")
        shortcut: appSettings.hotkeyList.sequences.quit
        onTriggered: appRoot.quit()
    }
    Action {
        id: showsettingsAction
        text: qsTr("Settings")
        shortcut: appSettings.hotkeyList.sequences.settings
        onTriggered: showDialog(settingsWindow)
    }
    Action {
        id: copyAction
        text: qsTr("Copy")
        shortcut: appSettings.hotkeyList.sequences.copy
    }
    Action {
        id: pasteAction
        text: qsTr("Paste")
        shortcut: appSettings.hotkeyList.sequences.paste
    }
    Action {
        id: findAction
        text: qsTr("Find...")
        shortcut: appSettings.hotkeyList.sequences.find
        onTriggered: terminalTabs.openFind()
    }
    Action {
        id: zoomIn
        text: qsTr("Zoom In")
        shortcut: appSettings.hotkeyList.sequences.zoomIn
        onTriggered: appSettings.incrementScaling()
    }
    Action {
        id: zoomOut
        text: qsTr("Zoom Out")
        shortcut: appSettings.hotkeyList.sequences.zoomOut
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
        shortcut: appSettings.hotkeyList.sequences.newTab
        onTriggered: terminalTabs.addTab()
    }
    Action {
        id: closeTabAction
        text: qsTr("Close Tab")
        shortcut: appSettings.hotkeyList.sequences.closeTab
        onTriggered: terminalTabs.closeTab(terminalTabs.currentIndex)
    }
    // "Hide" of every Mac application; without an icon in the Dock macOS does not do it by itself.
    Shortcut {
        sequence: "Meta+H"
        enabled: appSettings.isMacOS
        onActivated: terminalWindow.hide()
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
                onActivated: {
                    appSettings.toggleProfile(modelData.name)
                    terminalWindow.showProfileNotice()
                }
            }
        }
    }
    // The hotkeys without a menu item of their own (the others are in the actions above): what they
    // do, by their names in Hotkeys.qml.
    readonly property var hotkeyHandlers: ({
        "newTabHome": () => terminalTabs.addTab(homeDir),
        "renameTab": () => terminalTabs.renameTab(terminalTabs.currentIndex),
        "previousTab": () => terminalTabs.switchTabBy(-1),
        "previousTabAlt": () => terminalTabs.switchTabBy(-1),
        "nextTab": () => terminalTabs.switchTabBy(1),
        "nextTabAlt": () => terminalTabs.switchTabBy(1),
        "moveTabLeft": () => terminalTabs.moveCurrentTabBy(-1),
        "moveTabRight": () => terminalTabs.moveCurrentTabBy(1),
        "zoomInAlt": () => appSettings.incrementScaling(),
        "previousWorkspace": () => terminalTabs.switchWorkspaceBy(-1),
        "nextWorkspace": () => terminalTabs.switchWorkspaceBy(1),
        "newWorkspace": () => terminalTabs.createWorkspace(),
        "renameWorkspace": () => terminalTabs.renameWorkspace(terminalTabs.currentWorkspace),
        "closeWorkspace": () => terminalTabs.askCloseWorkspace(terminalTabs.currentWorkspace),
        "nextProfile": () => { appSettings.switchProfileBy(1); terminalWindow.showProfileNotice() },
        "previousProfile": () => { appSettings.switchProfileBy(-1); terminalWindow.showProfileNotice() }
    })

    // The name of the profile, over the terminal for a moment, after a profile hotkey.
    function showProfileNotice() {
        profileNotice.show(qsTr("Profile: %1").arg(appSettings.activeProfileName))
    }

    // On the first start: how to hide carat and how to quit. On macOS only, where it has neither a
    // title bar nor a menu bar of its own to look for that.
    function showStartHint() {
        var sequences = appSettings.hotkeyList.sequences
        var lines = [[qsTr("Show and hide: %1"), sequences.toggle], [qsTr("Settings: %1"), sequences.settings],
                     [qsTr("Quit: %1"), sequences.quit]].filter((line) => line[1] !== "").map((line) => {
            // "⌃`" is hard to make out: "~" is on the same key.
            if (line[1] === "Ctrl+`")
                return line[0].arg(qsTr("%1 (under Esc)").arg("<b>Ctrl + ~</b>"))
            var keys = appRoot.globalShortcut.displayText(line[1]).replace(/&/g, "&amp;").replace(/</g, "&lt;")
            return line[0].arg("<b>" + keys + "</b>")
        })
        startHint.show(lines.join("<br>"), 8000)
        appSettings.startHintShown = true
    }
    Timer {
        interval: 1000 // once the window and the shell are there
        running: terminalWindow.visible && appSettings.isMacOS && !appSettings.startHintShown
        onTriggered: terminalWindow.showStartHint()
    }

    Repeater {
        model: Object.keys(terminalWindow.hotkeyHandlers)
        delegate: Item {
            required property string modelData
            Shortcut {
                sequence: appSettings.hotkeyList.sequences[modelData]
                enabled: appSettings.workspacesEnabled || !modelData.endsWith("Workspace")
                context: Qt.WindowShortcut
                onActivated: terminalWindow.hotkeyHandlers[modelData]()
            }
        }
    }
    // The n-th tab (of the current workspace).
    Repeater {
        model: 9
        delegate: Item {
            required property int index
            Shortcut {
                sequence: appSettings.hotkeyList.sequences["tab" + (index + 1)]
                context: Qt.WindowShortcut
                onActivated: terminalTabs.selectTabInWorkspace(index)
            }
        }
    }
    TerminalTabs {
        id: terminalTabs
        width: parent.width
        height: (parent.height + Math.abs(y))
    }
    // The edge away from the screen edge: dragged, it changes the height (in the General settings too).
    MouseArea {
        id: resizeHandle
        readonly property bool atTop: appSettings.windowVerticalPosition === "bottom"
        property real pressY: 0
        property real pressHeight: 0

        z: 4
        anchors.left: parent.left
        anchors.right: parent.right
        y: atTop ? 0 : parent.height - height
        height: 6
        visible: !terminalWindow.fullscreen
        hoverEnabled: true
        cursorShape: Qt.SizeVerCursor

        onPressed: (mouse) => {
            pressY = mapToGlobal(mouse.x, mouse.y).y
            pressHeight = terminalWindow.height
        }
        onPositionChanged: (mouse) => {
            if (!pressed)
                return
            var delta = mapToGlobal(mouse.x, mouse.y).y - pressY
            var newHeight = pressHeight + (atTop ? -delta : delta)
            appSettings.windowHeightPercent = Math.max(10, Math.min(100, newHeight * 100 / terminalWindow.screenArea.height))
        }

        Rectangle {
            anchors.fill: parent
            color: palette.highlight
            opacity: resizeHandle.pressed ? 0.8 : (resizeHandle.containsMouse ? 0.5 : 0)
            Behavior on opacity { NumberAnimation { duration: 120 } }
        }
    }
    SizeOverlay {
        anchors.centerIn: parent
        z: 3
        terminalSize: terminalTabs.terminalSize
    }
    NoticeOverlay {
        id: profileNotice
        anchors.centerIn: parent
        z: 3
    }
    NoticeOverlay {
        id: startHint
        textFormat: Text.StyledText
        anchors.centerIn: parent
        z: 3
    }
    onClosing: {
        appRoot.closeWindow()
    }
}
