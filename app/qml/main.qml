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

        for (var j = 0; j < windowsModel.count; j++) {
            var w = windowsModel.get(j).window
            if (hasFocus) {
                w.hide()
            } else {
                if (w.visibility === Window.Minimized)
                    w.showNormal()
                else
                    w.show()
                w.raise()
            }
        }

        if (!hasFocus && windowsModel.count > 0)
            windowsModel.get(windowsModel.count - 1).window.requestActivate()
    }

    // Called without arguments from C++ as well (a second `carat` launch asks for a new window).
    function createWindow() {
        createWindowWithSession(null)
    }

    function createWindowWithSession(session) {
        var window = windowComponent.createObject(null, { initialSession: session })
        if (!window)
            return

        windowsModel.append({ window: window })
        window.show()
        window.requestActivate()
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
    readonly property string sessionKey: "_CARAT_SESSION"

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
        appSettings.storage.setSetting(sessionKey, JSON.stringify({ "version": 1, "windows": windows }))
    }

    function restoreSession() {
        var restored = false
        var useStored = appSettings.saveSession
                && Qt.application.arguments.indexOf("--default-settings") === -1
        if (useStored) {
            try {
                var session = JSON.parse(appSettings.storage.getSetting(sessionKey))
                for (var i = 0; i < session.windows.length; i++) {
                    var windowSession = session.windows[i]
                    if (windowSession.tabs && windowSession.tabs.length > 0) {
                        createWindowWithSession(windowSession)
                        restored = true
                    }
                }
            } catch (error) {
                // No session saved yet, or it is unreadable: start with a single tab.
            }
        }
        if (!restored)
            createWindow()
    }
}
