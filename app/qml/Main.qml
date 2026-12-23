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
import Carat


QtObject {
    id: appRoot

    property ApplicationSettings appSettings: ApplicationSettings {
        onInitializedSettings: appRoot.restoreSession()
    }

    property TimeManager timeManager: TimeManager {
        enableTimer: window !== null
    }

    property SettingsWindow settingsWindow: SettingsWindow {
        visible: false
    }

    property AboutDialog aboutDialog: AboutDialog {
        visible: false
    }

    property CreditsWindow creditsWindow: CreditsWindow {
        visible: false
    }

    property WelcomeWindow welcomeWindow: WelcomeWindow {
        visible: false
    }

    property Component windowComponent: Component {
        TerminalWindow { }
    }

    // Like Guake, carat has a single window (null while starting and quitting).
    property var window: null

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
                                        || Qt.application.arguments.indexOf("--hide") !== -1

    property GlobalShortcut globalShortcut: GlobalShortcut {
        sequence: appSettings.toggleShortcut
        enabled: !appRoot.recordingShortcut
        // The X11 grab comes with the time of the key press, so the window may take the focus by
        // itself; the portal's hotkey does not (see TaskbarHint.activate()).
        onActivated: appRoot.toggleWindow(backend !== "x11")
    }

    // Like Guake: hide the terminal if it has focus, otherwise bring it to the front.
    function toggleWindow(fromOutside) {
        // The welcome has the focus and keeps it: there the hotkey is tried out.
        if (welcomeWindow.visible && window) {
            if (window.visible)
                window.hide()
            else
                window.showDropDown()
            welcomeWindow.raise()
            welcomeWindow.requestActivate()
            return
        }
        if (window && window.visible && window.active)
            window.hide()
        else
            showWindow(fromOutside)
    }

    // A message from another launch of carat (see main.cpp): "toggle", "show" or "hide".
    function runCommand(command) {
        if (command === "toggle")
            toggleWindow(true)
        else if (command === "hide")
            window && window.hide()
        else
            showWindow(true)
    }

    // A click on the tray icon takes the focus away from the terminal, so "has focus" cannot
    // be the test there: a visible terminal is hidden, a hidden one shown. With hiding on focus
    // loss, that same click has just hidden it: it stays hidden.
    function toggleFromTray() {
        if (window && window.visible)
            window.hide()
        else if (Date.now() - hiddenOnFocusLossAt > 700)
            showWindow()
    }

    // HIDE ON FOCUS LOSS //////////////////////////////////////////////////////
    // When another application takes the focus. Not for carat's own windows (Settings, About,
    // the file dialog of the import), which leave the terminal in view.
    property double hiddenOnFocusLossAt: 0

    function hideOnFocusLoss() {
        if (!appSettings.hideOnFocusLoss || !window || !window.visible || window.active
                || Qt.application.state === Qt.ApplicationActive || settingsWindow.visible || aboutDialog.visible
                || creditsWindow.visible || welcomeWindow.visible)
            return
        window.hide()
        hiddenOnFocusLossAt = Date.now()
    }

    property Timer focusLossTimer: Timer {
        interval: 300
        onTriggered: appRoot.hideOnFocusLoss()
    }

    property Connections applicationStateConnection: Connections {
        target: Qt.application
        function onStateChanged() {
            if (Qt.application.state === Qt.ApplicationActive)
                appRoot.focusLossTimer.stop()
            else if (appSettings.hideOnFocusLossDelayed)
                appRoot.focusLossTimer.restart()
            else
                appRoot.hideOnFocusLoss()
        }
    }

    function showDialog(dialog) {
        if (window)
            window.showDialog(dialog)
    }

    // fromOutside: asked by another program (carat --toggle, the desktop's hotkey), which the
    // window manager does not let a window take the focus for by itself.
    function showWindow(fromOutside) {
        if (!window)
            return
        window.showDropDown()
        window.raise()
        // On macOS a window never takes the focus from another application by itself.
        if (fromOutside || appSettings.isMacOS)
            window.activateFromOutside()
        else
            window.requestActivate()
    }

    // Quit closes the whole application, not only the window.
    function quit() {
        saveSessionNow()
        appSettings.close()
    }

    // session: the tabs to open (see TerminalTabs.sessionData()), or null for a single new one.
    function createWindow(session) {
        window = windowComponent.createObject(null, { initialSession: session, startHidden: startHidden })
        if (window && !startHidden) {
            window.show()
            if (appSettings.isMacOS)
                window.activateFromOutside()
            else
                window.requestActivate()
        }
    }

    // The window is closed, e.g. with its last tab: carat quits, keeping the tabs of the window as
    // the session to restore.
    function closeWindow() {
        saveSessionNow()
        var closing = window
        window = null
        closing.destroy()
        appSettings.close()
    }

    // SESSION ////////////////////////////////////////////////////////////////
    // The tabs are saved shortly after every change, so they survive a crash too.

    property Timer sessionSaveTimer: Timer {
        interval: 500
        onTriggered: appRoot.saveSession()
    }

    function scheduleSessionSave() {
        if (appSettings.saveSession)
            sessionSaveTimer.restart()
    }

    function saveSession() {
        if (!appSettings.saveSession || appSettings.defaultSettingsOnly || !window)
            return
        appSettings.storage.writeJson(appSettings.storage.sessionPath,
                                      { "version": 2, "windows": [window.sessionData()] })
        window.saveTabContents()
    }

    // On quitting: with the folders of this moment.
    function saveSessionNow() {
        if (window)
            window.refreshDirs()
        sessionSaveTimer.stop()
        saveSession()
    }

    // The saved tabs, or a single new one if there are none (or the file is unreadable).
    function restoreSession() {
        var session = null
        if (appSettings.saveSession && !appSettings.defaultSettingsOnly) {
            var stored = appSettings.storage.readJson(appSettings.storage.sessionPath)
            if (stored && stored.windows && stored.windows.length > 0)
                session = stored.windows[0]
        }
        createWindow(session)
    }
}
