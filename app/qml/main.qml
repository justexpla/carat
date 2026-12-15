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
import QtQuick 2.2
import QtQuick.Window 2.2
import CoolRetroTerm 1.0

import "menus"

QtObject {
    id: appRoot

    property ApplicationSettings appSettings: ApplicationSettings {
        onInitializedSettings: appRoot.restoreSession()
    }

    property TimeManager timeManager: TimeManager {
        enableTimer: windowsModel.count > 0
    }

    property SettingsWindow settingsWindow: SettingsWindow {
        visible: false
    }

    property AboutDialog aboutDialog: AboutDialog {
        visible: false
    }

    property Component windowComponent: Component {
        TerminalWindow { }
    }

    property ListModel windowsModel: ListModel { }

    // True while the settings record a new hotkey: the old one must not fire meanwhile.
    property bool recordingShortcut: false

    property AppTheme appTheme: AppTheme {
        useSystemTheme: appSettings.useSystemTheme
    }

    property Autostart autostart: Autostart { }

    property TrayIcon trayIcon: TrayIcon {
        visible: appSettings.showTrayIcon
        onToggleRequested: appRoot.toggleFromTray()
        onSettingsRequested: appRoot.showDialog(settingsWindow)
        onAboutRequested: appRoot.showDialog(aboutDialog)
        onQuitRequested: appRoot.quit()
    }

    // --hidden: start in the background (this is how autostart launches carat).
    readonly property bool startHidden: Qt.application.arguments.indexOf("--hidden") !== -1

    property GlobalShortcut globalShortcut: GlobalShortcut {
        sequence: appSettings.toggleShortcut
        enabled: !appRoot.recordingShortcut
        onActivated: appRoot.toggleWindows()
    }

    function hideWindows() {
        for (var i = 0; i < windowsModel.count; i++)
            windowsModel.get(i).window.hide()
    }

    // Like Guake: hide the terminal if it has focus, otherwise bring it to the front.
    function toggleWindows() {
        var hasFocus = false
        for (var i = 0; i < windowsModel.count; i++) {
            var window = windowsModel.get(i).window
            if (window.visible && window.active)
                hasFocus = true
        }

        if (hasFocus)
            hideWindows()
        else
            showWindows()
    }

    // A click on the tray icon takes the focus away from the terminal, so "has focus" cannot
    // be the test there: a visible terminal is hidden, a hidden one shown.
    function toggleFromTray() {
        var visible = false
        for (var i = 0; i < windowsModel.count; i++) {
            if (windowsModel.get(i).window.visible)
                visible = true
        }
        if (visible)
            hideWindows()
        else
            showWindows()
    }

    function showDialog(dialog) {
        if (windowsModel.count > 0)
            windowsModel.get(0).window.showDialog(dialog)
    }

    function showWindows() {
        for (var i = 0; i < windowsModel.count; i++) {
            var window = windowsModel.get(i).window
            window.showDropDown()
            window.raise()
        }
        if (windowsModel.count > 0)
            windowsModel.get(windowsModel.count - 1).window.requestActivate()
    }

    // Like Guake, carat has a single window. Also called from C++ when `carat` is launched while
    // already running: then the existing window is shown instead of opening a second one.
    function createWindow() {
        if (windowsModel.count > 0)
            showWindows()
        else
            createWindowWithSession(null)
    }

    // Quit closes the whole application, not only the window it was chosen from.
    function quit() {
        sessionSaveTimer.stop()
        saveSession()
        appSettings.close()
    }

    function createWindowWithSession(session, hidden) {
        var window = windowComponent.createObject(null, { initialSession: session, startHidden: !!hidden })
        if (!window)
            return

        windowsModel.append({ window: window })
        if (!hidden) {
            window.show()
            window.requestActivate()
        }
    }

    function closeWindow(window) {
        // Quitting: keep the tabs of the last window as the session to restore.
        if (windowsModel.count === 1) {
            sessionSaveTimer.stop()
            saveSession()
        }

        for (var i = 0; i < windowsModel.count; i++) {
            if (windowsModel.get(i).window === window) {
                windowsModel.remove(i)
                break
            }
        }

        window.destroy()

        if (windowsModel.count === 0) {
            appSettings.close()
        } else {
            scheduleSessionSave()
        }
    }

    // SESSION ////////////////////////////////////////////////////////////////
    // The tabs of all windows are saved shortly after every change, so they survive a crash too.

    property Timer sessionSaveTimer: Timer {
        interval: 500
        onTriggered: appRoot.saveSession()
    }

    function scheduleSessionSave() {
        if (appSettings.saveSession)
            sessionSaveTimer.restart()
    }

    function saveSession() {
        if (!appSettings.saveSession || windowsModel.count === 0)
            return
        var windows = []
        for (var i = 0; i < windowsModel.count; i++)
            windows.push(windowsModel.get(i).window.sessionData())
        appSettings.storage.writeJson(appSettings.storage.sessionPath, { "version": 2, "windows": windows })
    }

    function restoreSession() {
        var restored = false
        var useStored = appSettings.saveSession
                && Qt.application.arguments.indexOf("--default-settings") === -1
        if (useStored) {
            try {
                // Sessions saved when carat had several windows: all their workspaces go to one
                // window. Older sessions have plain tabs: they become one workspace.
                var session = appSettings.storage.readJson(appSettings.storage.sessionPath)
                var merged = { "currentWorkspace": 0, "workspaces": [] }
                var tabCount = 0
                for (var i = 0; i < session.windows.length; i++) {
                    var windowSession = session.windows[i]
                    var workspaces = Array.isArray(windowSession.workspaces)
                            ? windowSession.workspaces
                            : (windowSession.tabs ? [{ "name": "", "currentIndex": windowSession.currentIndex || 0,
                                                       "tabs": windowSession.tabs }] : [])
                    if (i === 0)
                        merged.currentWorkspace = windowSession.currentWorkspace || 0
                    for (var w = 0; w < workspaces.length; w++)
                        tabCount += (workspaces[w].tabs || []).length
                    merged.workspaces = merged.workspaces.concat(workspaces)
                }
                if (tabCount > 0) {
                    createWindowWithSession(merged, startHidden)
                    restored = true
                }
            } catch (error) {
                // No session saved yet, or it is unreadable: start with a single tab.
            }
        }
        if (!restored)
            createWindowWithSession(null, startHidden)
    }
}
