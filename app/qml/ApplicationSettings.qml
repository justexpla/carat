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
import Carat

import "utils.js" as Utils

QtObject {
    id: settingsRoot

    readonly property string version: appVersion

    // STATIC CONSTANTS ////////////////////////////////////////////////////////
    readonly property real screenCurvatureSize: 0.6
    readonly property real minimumFontScaling: 0.25
    readonly property real maximumFontScaling: 2.50


    readonly property real minBurnInFadeTime: 0.16
    readonly property real maxBurnInFadeTime: 1.6

    property bool isMacOS: Qt.platform.os === "osx"
    // For the windows of carat; macOS has no font under the name "monospace".
    readonly property string monospaceFont: isMacOS ? "Menlo" : "monospace"

    // GENERAL SETTINGS ///////////////////////////////////////////////////////
    property real windowScaling: 1.0

    property int effectsFrameSkip: 3
    property bool verbose: false
    // --default-settings: the stored settings and session are neither loaded nor replaced.
    readonly property bool defaultSettingsOnly: Qt.application.arguments.indexOf("--default-settings") !== -1

    property real bloomQuality: 0.5
    property real burnInQuality: 0.5

    property bool blinkingCursor: false

    // CARAT SETTINGS /////////////////////////////////////////////////////////
    // Global hotkey that shows and hides the terminal; empty means no hotkey.
    property string toggleShortcut: defaultToggleShortcut
    // On a Mac F12 is the volume key; the key of "`" is the one under Esc.
    readonly property string defaultToggleShortcut: isMacOS ? "Ctrl+`" : "F12"
    // The window of the first start has been shown (see WelcomeWindow.qml).
    property bool welcomeShown: false
    // The drop-down window, like in Guake: its size in percent of the screen, at the top or the
    // bottom edge, and at the left, in the middle or at the right when narrower than the screen.
    property real windowHeightPercent: 50
    property int windowWidthPercent: 100
    // "top" or "bottom"
    property string windowVerticalPosition: "top"
    // "left", "center" or "right"
    property string windowHorizontalAlignment: "center"
    // Hide the terminal when another application takes the focus; with the delay, not if the
    // focus comes back at once (switching desktops, some input methods).
    property bool hideOnFocusLoss: false
    property bool hideOnFocusLossDelayed: true
    // The tab bar above or below the terminal: "top" or "bottom".
    property string tabBarPosition: "top"
    // Maximum width of a tab, in characters (like in Guake).
    property int tabMaxWidth: 55
    property bool hideSingleTabBar: false
    // Close buttons and middle click on tabs; without them tabs close only from the context menu.
    property bool showTabCloseButtons: true
    // Programs' progress (OSC 9;4) shown on their tabs.
    property bool tabProgress: true
    // A mark on background tabs with new output or a bell.
    property bool tabActivity: true
    // Ask before pasting text that the shell would run at once.
    property bool confirmUnsafePaste: true
    // Box drawing and block characters drawn by carat (joined lines), not by the font.
    property bool drawBoxCharacters: true
    // macOS: Option sends Alt to programs instead of typing special characters.
    property bool optionAsAlt: false
    // Scrollback compressed in memory while a terminal is idle.
    property bool compressHistory: true
    // The text of the tabs saved with the session and shown again after a restart.
    property bool restoreTabContents: false
    // The find bar: simple, or advanced with these options.
    property bool findAdvanced: false
    property bool findMatchCase: false
    property bool findRegex: false
    property bool findWholeWords: false
    // "end" or "afterCurrent"
    property string newTabPosition: "end"
    // Where the find bar (Ctrl+Shift+F) shows: "bottom" or "top" (under the tab bar).
    property string findBarPosition: "top"
    // "current" (folder of the current tab) or "home"
    property string newTabDirectory: "current"
    // Colors of the tab bar and dialogs: from the desktop theme, or Qt's built-in ones.
    property bool useSystemTheme: true
    // The language of the interface: "system" (the desktop's, if carat has it) or a code: "en", "ru".
    property string language: "system"
    onLanguageChanged: translator.setLanguage(language)
    // Remember the tabs on exit and reopen them on startup.
    property bool saveSession: true
    // Icon in the system tray (left click shows / hides, right click opens a menu).
    property bool showTrayIcon: true
    // Desktop notifications asked for by programs in the terminal (OSC 9, OSC 777).
    property bool desktopNotifications: true
    // On macOS, the icon in the Dock: with it the terminal cannot show over fullscreen applications.
    property bool showInTaskbar: !isMacOS
    // Lines kept above the screen for scrolling back, in every tab (Guake's "scrollback lines").
    property int scrollbackLines: 1000
    // The terminal's scroll bar: "auto" (while scrolling, or with the pointer over it), "always" or "off".
    property string scrollbarMode: "auto"
    // Mouse wheel step = this many lines; touchpad scrolling follows proportionally.
    property int scrollLinesPerWheelStep: 3
    // Button with the context menu at the very edge of the tab bar: "left", "right" or "off".
    property string menuButtonPosition: "left"
    // Workspaces: named sets of tabs, switched from a button in the tab bar (like in Vivaldi).
    property bool workspacesEnabled: true
    // "left" or "right" of the tabs
    property string workspacesButtonPosition: "left"
    // "iconName" (icon and name of the workspace) or "icon"
    property string workspacesButtonStyle: "iconName"
    // Fullscreen hides the tab bar; it can slide out over the terminal when the pointer stays
    // at the top edge, and for a moment when the tab or the workspace changes.
    property bool fullscreenTabsOnHover: true
    property bool fullscreenTabsOnSwitch: true


    // PROFILE SETTINGS ///////////////////////////////////////////////////////
    // The 16 terminal colors: a .colorscheme file (app/resources/color-schemes, or the user's folder).
    readonly property string defaultColorScheme: "cool-retro-term"
    property string colorScheme: defaultColorScheme
    // Filled in by the first terminal (it knows the palettes), for the settings.
    property var availableColorSchemes: []
    property real windowOpacity: 1.0
    property real ambientLight: 0.2
    property real contrast: 0.80
    property real brightness: 0.5

    // The shell of new tabs: empty for $SHELL, else the path of one (see Shells in shells.h);
    // or, with useCustomCommand, a command line of the user's own.
    property string shellProgram: ""
    property bool loginShell: false
    property bool useCustomCommand: false
    property string customCommand: ""

    property string _backgroundColor: "#000000"
    property string _fontColor: "#ff8100"
    property string _frameColor: "#ffffff"
    property string saturatedColor: Utils.mix(Utils.strToColor(_fontColor), Utils.strToColor("#FFFFFF"), (saturationColor * 0.5))
    property color fontColor: Utils.mix(Utils.strToColor(_backgroundColor), Utils.strToColor(saturatedColor), (0.7 + (contrast * 0.3)))
    property color backgroundColor: Utils.mix(Utils.strToColor(saturatedColor), Utils.strToColor(_backgroundColor), (0.7 + (contrast * 0.3)))
    property color frameColor: Utils.strToColor(_frameColor)

    property real staticNoise: 0.12
    property real screenCurvature: 0.3
    property real glowingLine: 0.2
    property real burnIn: 0.25
    property real bloom: 0.55

    property real chromaColor: 0.25
    property real saturationColor: 0.25

    property real jitter: 0.2

    property real horizontalSync: 0.08
    property real flickering: 0.1

    property real rgbShift: 0.0

    property real _frameShininess: 0.2
    property real frameShininess: _frameShininess * 0.5

    property real _frameSize: 0.2
    property real frameSize: _frameSize * 0.05

    property real _screenRadius: 0.2
    property real screenRadius: Utils.lint(4.0, 120.0, _screenRadius)

    property real _margin: 0.5
    property real margin: Utils.lint(1.0, 40.0, _margin) + (1.0 - Math.SQRT1_2) * screenRadius

    readonly property bool frameEnabled: ambientLight > 0 || _frameSize > 0 || screenCurvature > 0

    readonly property int no_rasterization: 0
    readonly property int scanline_rasterization: 1
    readonly property int pixel_rasterization: 2
    readonly property int subpixel_rasterization: 3
    readonly property int modern_rasterization: 4

    property alias rasterization: fontManager.rasterization

    readonly property int bundled_fonts: 0
    readonly property int system_fonts: 1

    property alias fontSource: fontManager.fontSource

    // FONTS //////////////////////////////////////////////////////////////////
    readonly property real baseFontScaling: 0.75
    property alias fontScaling: fontManager.fontScaling
    property real totalFontScaling: baseFontScaling * fontScaling

    property alias fontWidth: fontManager.fontWidth
    property alias lineSpacing: fontManager.lineSpacing

    property alias lowResolutionFont: fontManager.lowResolutionFont

    property alias fontName: fontManager.fontName
    property alias filteredFontList: fontManager.filteredFontList

    property FontManager fontManager: FontManager {
        id: fontManager
        baseFontScaling: settingsRoot.baseFontScaling
    }

    signal initializedSettings

    function incrementScaling() {
        fontScaling = Math.min(fontScaling + 0.05, maximumFontScaling)
    }

    function decrementScaling() {
        fontScaling = Math.max(fontScaling - 0.05, minimumFontScaling)
    }

    function close() {
        autoSaveTimer.stop()
        storeSettings()
        storeCustomProfiles()
        Qt.quit()
    }

    // AUTOSAVE ///////////////////////////////////////////////////////////////
    // carat runs for days and is usually ended by logout or shutdown, not by Quit, so the
    // settings are saved shortly after every change instead of only on exit. The snapshot is a
    // binding over everything that gets stored: any change re-evaluates it and restarts the timer.
    property bool _autoSaveReady: false
    readonly property string _storedStateSnapshot: composeSettingsString() + composeProfileString()
                                                   + stringify(customProfiles())
    on_StoredStateSnapshotChanged: {
        if (_autoSaveReady)
            autoSaveTimer.restart()
    }

    property Timer autoSaveTimer: Timer {
        interval: 1000
        onTriggered: {
            storeSettings()
            storeCustomProfiles()
        }
    }

    property Storage storage: Storage {}

    // JSON with numbers rounded to four digits.
    function stringify(obj) {
        return JSON.stringify(obj, function(key, val) {
            return typeof val === "number" ? Number(val.toFixed(4)) : val
        }, 2)
    }

    // STORED SETTINGS //////////////////////////////////////////////////////////
    // Properties stored in settings.json, under their own names: a new setting only needs its
    // property and a line here. A setting missing from the file keeps its default.
    readonly property var storedSettings: [
        "activeProfileName",
        "useCustomCommand",
        "customCommand",
        "shellProgram",
        "loginShell",
        "toggleShortcut",
        "welcomeShown",
        "windowHeightPercent",
        "windowWidthPercent",
        "windowVerticalPosition",
        "windowHorizontalAlignment",
        "hideOnFocusLoss",
        "hideOnFocusLossDelayed",
        "tabBarPosition",
        "tabMaxWidth",
        "hideSingleTabBar",
        "showTabCloseButtons",
        "tabProgress",
        "tabActivity",
        "confirmUnsafePaste",
        "drawBoxCharacters",
        "optionAsAlt",
        "compressHistory",
        "restoreTabContents",
        "findAdvanced",
        "findMatchCase",
        "findRegex",
        "findWholeWords",
        "newTabPosition",
        "findBarPosition",
        "newTabDirectory",
        "saveSession",
        "useSystemTheme",
        "language",
        "showTrayIcon",
        "desktopNotifications",
        "showInTaskbar",
        "scrollLinesPerWheelStep",
        "scrollbackLines",
        "scrollbarMode",
        "menuButtonPosition",
        "workspacesEnabled",
        "workspacesButtonPosition",
        "workspacesButtonStyle",
        "fullscreenTabsOnHover",
        "fullscreenTabsOnSwitch",
        "profileShortcuts",
        "hotkeys"
    ]

    // What a profile holds: name in the file -> property. The font name is loaded last, after
    // the rendering and the font source: these limit the fonts to choose from, and FontManager
    // replaces a name that is not among them (see loadProfileObject).
    readonly property var storedProfile: ({
        "backgroundColor": "_backgroundColor",
        "fontColor": "_fontColor",
        "flickering": "flickering",
        "horizontalSync": "horizontalSync",
        "staticNoise": "staticNoise",
        "chromaColor": "chromaColor",
        "saturationColor": "saturationColor",
        "screenCurvature": "screenCurvature",
        "glowingLine": "glowingLine",
        "burnIn": "burnIn",
        "bloom": "bloom",
        "rasterization": "rasterization",
        "jitter": "jitter",
        "rgbShift": "rgbShift",
        "brightness": "brightness",
        "contrast": "contrast",
        "ambientLight": "ambientLight",
        "windowOpacity": "windowOpacity",
        "fontSource": "fontSource",
        "fontName": "fontName",
        "fontWidth": "fontWidth",
        "lineSpacing": "lineSpacing",
        "margin": "_margin",
        "blinkingCursor": "blinkingCursor",
        "frameSize": "_frameSize",
        "screenRadius": "_screenRadius",
        "frameColor": "_frameColor",
        "frameShininess": "_frameShininess",
        "colorScheme": "colorScheme",
        "fontScaling": "fontScaling",
        "effectsFrameSkip": "effectsFrameSkip",
        "windowScaling": "windowScaling",
        "bloomQuality": "bloomQuality",
        "burnInQuality": "burnInQuality"
    })

    // Settings that cool-retro-term's profiles (the built-in and the imported ones) do not have:
    // a profile without them gets these values, not those of the previous profile.
    readonly property var profileDefaults: ({
        "colorScheme": defaultColorScheme,
        "fontScaling": 1.0,
        "effectsFrameSkip": 3,
        "windowScaling": 1.0,
        "bloomQuality": 0.5,
        "burnInQuality": 0.5
    })

    function composeSettingsString() {
        var settings = {}
        for (var i = 0; i < storedSettings.length; i++)
            settings[storedSettings[i]] = settingsRoot[storedSettings[i]]
        return stringify(settings)
    }

    function composeProfileString() {
        var profile = {}
        for (var key in storedProfile)
            profile[key] = settingsRoot[storedProfile[key]]
        return stringify(profile)
    }

    // settings.json: { "settings": application settings, "profile": the current look }.
    function loadSettings() {
        var data = storage.readJson(storage.settingsPath)
        if (!data || !data.settings || !data.profile)
            return false
        if (verbose)
            console.log("Loading settings: " + stringify(data))

        for (var i = 0; i < storedSettings.length; i++) {
            var key = storedSettings[i]
            if (data.settings[key] !== undefined)
                settingsRoot[key] = data.settings[key]
        }
        // Settings from before there was a welcome: not a first start.
        if (data.settings.welcomeShown === undefined)
            welcomeShown = true
        loadProfileObject(data.profile)
        return true
    }

    function storeSettings() {
        // A trial run with the default settings must not replace the user's own.
        if (defaultSettingsOnly)
            return
        var settingsString = composeSettingsString()
        var profileString = composeProfileString()

        storage.writeJson(storage.settingsPath, {
            "settings": JSON.parse(settingsString),
            "profile": JSON.parse(profileString)
        })

        if (verbose) {
            console.log("Storing settings: " + settingsString)
            console.log("Storing profile: " + profileString)
        }
    }

    function loadProfileObject(profile) {
        // The font name last (see storedProfile). Explicitly: compiled QML does not keep the
        // order of the keys of storedProfile.
        var keys = Object.keys(storedProfile).filter((key) => key !== "fontName").concat(["fontName"])
        for (var i = 0; i < keys.length; i++) {
            var key = keys[i]
            var value = profile[key] !== undefined ? profile[key] : profileDefaults[key]
            if (value !== undefined)
                settingsRoot[storedProfile[key]] = value
        }
    }

    // One file per custom profile in ~/.config/carat/profiles (see Storage.qml).
    function storeCustomProfiles() {
        storage.writeProfiles(customProfiles().map(function(profile) {
            return { "name": profile.name, "created": profile.created, "profile": JSON.parse(profile.json) }
        }))
    }

    // The profiles that come with carat: app/resources/profiles/<group>/*.json in the resources, the folder
    // being the group in the lists and the files loaded in name order (so 01-emerald.json first:
    // a carat without settings starts with the first profile). A file is like a custom profile's:
    // { "name": ..., ...the settings of the profile }.
    readonly property var builtinProfileGroups: ["carat", "cool-retro-term"]

    function loadBuiltinProfiles() {
        for (var g = 0; g < builtinProfileGroups.length; g++) {
            var dir = ":/profiles/" + builtinProfileGroups[g]
            var files = configFiles.listFiles(dir, "*.json")
            for (var i = 0; i < files.length; i++) {
                var data
                try {
                    data = JSON.parse(configFiles.readText(dir + "/" + files[i]))
                } catch (e) {
                    console.log("Warning: built-in profile " + files[i] + " is not valid JSON: " + e)
                    continue
                }
                var name = data.name
                delete data.name
                profilesList.append({
                                        "text": name,
                                        "obj_string": JSON.stringify(data),
                                        "builtin": true,
                                        "group": builtinProfileGroups[g],
                                        "created": ""
                                    })
            }
        }
    }

    function loadCustomProfiles() {
        var profiles = storage.readProfiles()
        for (var i = 0; i < profiles.length; i++) {
            if (verbose)
                console.log("Loading custom profile: " + stringify(profiles[i]))
            appendCustomProfile(profiles[i].name, JSON.stringify(profiles[i].profile), profiles[i].created)
        }
    }

    // [{ name, created, json }] of the custom profiles in profilesList.
    function customProfiles() {
        var list = []
        for (var i = 0; i < profilesList.count; i++) {
            var profile = profilesList.get(i)
            if (!profile.builtin)
                list.push({ "name": profile.text, "created": profile.created || "", "json": profile.obj_string })
        }
        return list
    }

    // created: when the profile was made (ISO date), to list the newest custom profiles first.
    function appendCustomProfile(name, profileString, created) {
        profilesList.append({
                                "text": name,
                                "obj_string": profileString,
                                "builtin": false,
                                "group": "custom",
                                "created": created
                            })
    }

    // ACTIVE PROFILE ///////////////////////////////////////////////////////////
    // There is always an active profile. Changes to the look are not saved by themselves: the
    // profile shows as modified, and Save / Save as copy / Revert decide (the settings window
    // asks before closing or switching). Built-in profiles can be tried out too, but only saved
    // as a copy. Unsaved changes are not kept: switching or restarting loads the saved profile.
    property string activeProfileName: ""
    // The profile active before, for the profile hotkeys: pressing the active one's goes back.
    property string previousProfileName: ""
    // Bumped whenever a stored profile changes, so that bindings reading the list follow.
    property int _profilesRevision: 0

    readonly property int activeProfileIndex: getProfileIndexByName(activeProfileName)
    readonly property bool activeProfileBuiltin: activeProfileIndex >= 0
                                                 && profilesList.get(activeProfileIndex).builtin
    readonly property bool activeProfileModified: _differsFromStored(_liveProfileString, activeProfileIndex,
                                                                      _profilesRevision)

    // Profiles in display order, for the Profiles tab and the menus: custom ones newest first,
    // then carat's and cool-retro-term's built-in ones in their own order. [{ name, group }],
    // kept in step with profilesList (only replaced when names or order change).
    property var orderedProfiles: []
    readonly property var profileGroups: ["custom", "carat", "cool-retro-term"]

    function profileGroupTitle(group) {
        if (group === "custom")
            return qsTr("My profiles")
        if (group === "carat")
            return qsTr("carat")
        return qsTr("cool-retro-term")
    }

    function _refreshOrderedProfiles() {
        var groups = { "custom": [], "carat": [], "cool-retro-term": [] }
        for (var i = 0; i < profilesList.count; i++)
            groups[profileGroup(i)].push({ "name": profilesList.get(i).text, "created": profilesList.get(i).created || "" })
        // ISO dates sort as text; profiles without a date (made before) go last.
        groups["custom"].sort(function(a, b) { return b.created.localeCompare(a.created) })
        var list = []
        for (var g = 0; g < profileGroups.length; g++) {
            var entries = groups[profileGroups[g]]
            for (var n = 0; n < entries.length; n++)
                list.push({ "name": entries[n].name, "group": profileGroups[g] })
        }
        if (JSON.stringify(list) !== JSON.stringify(orderedProfiles))
            orderedProfiles = list
    }

    property Connections _profilesListConnections: Connections {
        target: profilesList
        function onCountChanged() { _refreshOrderedProfiles() }
        function onDataChanged() { _refreshOrderedProfiles() }
    }

    function profileGroup(index) {
        return profilesList.get(index).group
    }

    readonly property string _liveProfileString: composeProfileString()

    // The stored profile with the defaults for what it lacks.
    function storedProfileObject(index) {
        var stored = JSON.parse(profilesList.get(index).obj_string)
        for (var key in profileDefaults) {
            if (stored[key] === undefined)
                stored[key] = profileDefaults[key]
        }
        return stored
    }

    // revision: only there so that the binding follows saves.
    function _differsFromStored(liveString, index, revision) {
        if (index < 0)
            return false
        return !_sameProfile(storedProfileObject(index), JSON.parse(liveString))
    }

    // Loads the saved profile; unsaved changes of the active one are dropped.
    function activateProfile(name) {
        var index = getProfileIndexByName(name)
        if (index < 0)
            return false
        if (name !== activeProfileName)
            previousProfileName = activeProfileName
        loadProfileObject(JSON.parse(profilesList.get(index).obj_string))
        activeProfileName = name
        return true
    }

    // The next (1) or the previous (-1) profile in the list of the settings, round the list.
    function switchProfileBy(step) {
        var list = orderedProfiles
        if (list.length === 0)
            return
        var i = list.findIndex((profile) => profile.name === activeProfileName)
        var next = i < 0 ? (step > 0 ? 0 : list.length - 1) : ((i + step) % list.length + list.length) % list.length
        activateProfile(list[next].name)
    }

    // A profile hotkey: switches to the profile, or back to the previous one if it is active.
    function toggleProfile(name) {
        if (name === activeProfileName && previousProfileName !== ""
                && getProfileIndexByName(previousProfileName) !== -1)
            activateProfile(previousProfileName)
        else
            activateProfile(name)
    }

    function saveActiveProfile() {
        if (activeProfileIndex < 0 || activeProfileBuiltin)
            return
        profilesList.setProperty(activeProfileIndex, "obj_string", _liveProfileString)
        _profilesRevision++
    }

    // The current look goes into a new custom profile, which becomes active; the profile it
    // came from goes back to what it was.
    function saveActiveProfileAsCopy() {
        var base = activeProfileName ? activeProfileName + " " + qsTr("(copy)") : qsTr("My profile")
        var name = uniqueProfileName(base)
        appendCustomProfile(name, _liveProfileString, new Date().toISOString())
        previousProfileName = activeProfileName
        activeProfileName = name
        _profilesRevision++
        return name
    }

    function revertActiveProfile() {
        if (activeProfileIndex < 0)
            return
        loadProfileObject(JSON.parse(profilesList.get(activeProfileIndex).obj_string))
    }

    // At startup the active profile is loaded as saved (its file may also have been edited
    // outside carat). If it is gone (its file deleted or broken by hand), the look is not lost: the
    // custom profile that matches it becomes active, or a new one made from it.
    function initActiveProfile(settingsLoaded) {
        if (getProfileIndexByName(activeProfileName) >= 0) {
            activateProfile(activeProfileName)
            return
        }
        if (!settingsLoaded) {
            activeProfileName = ""
            activateProfile(profilesList.get(0).text)
            return
        }
        var live = JSON.parse(_liveProfileString)
        for (var i = 0; i < profilesList.count; i++) {
            if (!profilesList.get(i).builtin && _sameProfile(storedProfileObject(i), live)) {
                activeProfileName = profilesList.get(i).text
                return
            }
        }
        var name = uniqueProfileName(qsTr("My profile"))
        appendCustomProfile(name, _liveProfileString, new Date().toISOString())
        activeProfileName = name
    }

    // Every value of the stored profile is the same in the other one.
    function _sameProfile(stored, other) {
        for (var key in stored) {
            var a = stored[key], b = other[key]
            if (b === undefined)
                continue
            if (typeof a === "number" && typeof b === "number") {
                if (Math.abs(a - b) > 0.0005)
                    return false
            } else if (String(a).toLowerCase() !== String(b).toLowerCase()) {
                return false
            }
        }
        return true
    }

    function uniqueProfileName(base) {
        var name = base
        for (var n = 2; getProfileIndexByName(name) !== -1; n++)
            name = base + " " + n
        return name
    }

    // Returns an error message, or "" when renamed.
    function renameProfile(oldName, newName) {
        newName = String(newName).trim()
        var index = getProfileIndexByName(oldName)
        if (index < 0 || profilesList.get(index).builtin)
            return qsTr("Built-in profiles cannot be renamed.")
        if (newName === "")
            return qsTr("The name cannot be empty.")
        if (newName === oldName)
            return ""
        if (getProfileIndexByName(newName) !== -1)
            return qsTr("There is already a profile with this name.")
        profilesList.setProperty(index, "text", newName)
        if (activeProfileName === oldName)
            activeProfileName = newName
        if (previousProfileName === oldName)
            previousProfileName = newName
        _renameProfileShortcut(oldName, newName)
        return ""
    }

    // Deletes a custom profile (and its file); if it was active, the next one in the list is.
    function deleteProfile(name) {
        var index = getProfileIndexByName(name)
        if (index < 0 || profilesList.get(index).builtin)
            return
        var wasActive = activeProfileName === name
        profilesList.remove(index)
        setProfileShortcut(name, "")
        if (previousProfileName === name)
            previousProfileName = ""
        if (wasActive) {
            activeProfileName = ""
            activateProfile(profilesList.get(Math.min(index, profilesList.count - 1)).text)
        }
    }

    // A profile file of carat, or one exported by cool-retro-term; returns an error message or "".
    function importProfile(url) {
        try {
            var data = JSON.parse(configFiles.readUrl(url))
            if (!data || typeof data !== "object" || Array.isArray(data))
                return qsTr("The file is not a profile.")
            var fileName = decodeURIComponent(String(url).split("/").pop()).replace(/\.json$/i, "")
            var name = uniqueProfileName(data.name ? String(data.name) : fileName)
            delete data.name
            delete data.version
            delete data.created
            appendCustomProfile(name, stringify(data), new Date().toISOString())
            activateProfile(name)
            return ""
        } catch (error) {
            return qsTr("The file could not be read as a profile: ") + error
        }
    }

    // HOTKEYS ////////////////////////////////////////////////////////////////
    // Hotkeys changed by the user: { action: sequence }, empty for a removed one. The actions, their
    // default hotkeys and everything about conflicts are in Hotkeys.qml.
    property var hotkeys: ({})

    property Hotkeys hotkeyList: Hotkeys { settings: settingsRoot }

    // PROFILE HOTKEYS ////////////////////////////////////////////////////////
    // Profiles can have a hotkey that works in the terminal window:
    // [{ "name": profile, "sequence": "Ctrl+F12" }].
    property var profileShortcuts: []

    function profileShortcut(name) {
        for (var i = 0; i < profileShortcuts.length; i++) {
            if (profileShortcuts[i].name === name)
                return profileShortcuts[i].sequence
        }
        return ""
    }

    // An empty sequence removes the hotkey. The settings do this through Hotkeys.assign().
    function setProfileShortcut(name, sequence) {
        var list = []
        for (var i = 0; i < profileShortcuts.length; i++) {
            var entry = profileShortcuts[i]
            if (entry.name !== name)
                list.push({ "name": entry.name, "sequence": entry.sequence })
        }
        if (sequence !== "")
            list.push({ "name": name, "sequence": sequence })
        profileShortcuts = list
    }

    function _renameProfileShortcut(oldName, newName) {
        var list = []
        for (var i = 0; i < profileShortcuts.length; i++) {
            var entry = profileShortcuts[i]
            list.push({ "name": entry.name === oldName ? newName : entry.name, "sequence": entry.sequence })
        }
        profileShortcuts = list
    }

    // PROFILES ///////////////////////////////////////////////////////////////
    // Built-in profiles (see loadBuiltinProfiles()) first, then the custom ones. Roles: text (the
    // name), obj_string (the profile as JSON), builtin, group, created.
    property ListModel profilesList: ListModel { }

    function getProfileIndexByName(name) {
        for (var i = 0; i < profilesList.count; i++) {
            if (profilesList.get(i).text === name)
                return i
        }
        return -1
    }

    Component.onCompleted: {
        // Manage the arguments from the QML side.
        var args = Qt.application.arguments
        verbose = args.indexOf("--verbose") !== -1
        loadBuiltinProfiles()
        var settingsLoaded = false
        if (!defaultSettingsOnly)
            settingsLoaded = loadSettings()

        // Also when the setting is the default one, which does not count as a change.
        translator.setLanguage(language)

        loadCustomProfiles()
        _refreshOrderedProfiles()
        initActiveProfile(settingsLoaded)

        var profileArgPosition = Math.max(args.indexOf("--profile"), args.indexOf("-p"))
        if (profileArgPosition !== -1) {
            if (!activateProfile(args[profileArgPosition + 1]))
                console.log("Warning: selected profile is not valid; ignoring it")
        }

        // Only now: the values loaded above must not be overwritten by the defaults.
        _autoSaveReady = true
        // The first start writes the files at once, not at the first change.
        autoSaveTimer.restart()
        initializedSettings()
    }

    // VARS ///////////////////////////////////////////////////////////////////
    property Label _sampleLabel: Label {
        text: "100%"
    }
    property real labelWidth: _sampleLabel.width
}
