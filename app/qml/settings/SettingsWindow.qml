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
import QtQuick.Window
import QtQuick.Layouts
import QtQuick.Dialogs
import Carat

ApplicationWindow {
    readonly property real tabButtonPadding: 10

    id: settings_window
    title: qsTr("Settings")
    // carat: over the always-on-top terminal (which stays in view to show profile changes), and
    // modal, so that the terminal does not react while the settings are open.
    // A normal window, not Qt.Dialog: Cinnamon attaches modal dialogs and leaves them without the
    // close button. Modal all the same (Qt blocks the other windows of carat).
    flags: Qt.Window | Qt.WindowStaysOnTopHint
    modality: Qt.ApplicationModal

    // As every window on a Mac; not while a hotkey is being recorded.
    Shortcut {
        sequence: "Meta+W"
        enabled: appSettings.isMacOS && !appRoot.recordingShortcut
        onActivated: settings_window.close()
    }
    // Smaller on small screens (see TerminalWindow.showDialog).
    readonly property int preferredWidth: 880
    readonly property int preferredHeight: 560

    // Unsaved changes of the profile: the window asks first (see SettingsProfilesTab).
    property bool _closeConfirmed: false
    onClosing: (close) => {
        generalTab.commitEdits()
        if (_closeConfirmed || !appSettings.activeProfileModified) {
            _closeConfirmed = false
            return
        }
        close.accepted = false
        bar.currentIndex = 1 // Profiles
        profilesTab.whenSaved(function() {
            settings_window._closeConfirmed = true
            settings_window.close()
        })
    }

    // After an update; asks about unsaved changes too.
    function restart() {
        generalTab.commitEdits()
        if (appSettings.activeProfileModified)
            bar.currentIndex = 1 // Profiles
        profilesTab.whenSaved(function() {
            generalTab.updater.startAfterQuit()
            appRoot.quit()
        })
    }

    width: preferredWidth
    height: preferredHeight
    minimumWidth: 640
    minimumHeight: 320

    // Gives a hotkey to an action or a profile (see Hotkeys.qml); asks first if it is taken.
    function assignHotkey(id, sequence) {
        hotkeyDialog.assign(id, sequence)
    }

    HotkeyDialog { id: hotkeyDialog }

    Item {
        anchors { fill: parent; }

        TabBar {
            id: bar
            anchors { left: parent.left; right: parent.right; top: parent.top; }
            TabButton {
                padding: tabButtonPadding
                text: qsTr("General")
            }
            TabButton {
                padding: tabButtonPadding
                text: qsTr("Profiles")
            }
            TabButton {
                padding: tabButtonPadding
                text: qsTr("Hotkeys")
            }
        }

        StackLayout {
            anchors {
                top: bar.bottom
                left: parent.left
                right: parent.right
                bottom: parent.bottom
                margins: 16
            }

            currentIndex: bar.currentIndex

            SettingsGeneralTab {
                id: generalTab
                onRestartRequested: settings_window.restart()
            }
            SettingsProfilesTab { id: profilesTab }
            SettingsHotkeysTab { }
        }
    }
}
