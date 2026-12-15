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
import QtQuick.Controls 2.0
import CoolRetroTerm 1.0

import "utils.js" as Utils

QtObject {
    readonly property string version: appVersion
    readonly property int profileVersion: 2

    // STATIC CONSTANTS ////////////////////////////////////////////////////////
    readonly property real screenCurvatureSize: 0.6
    readonly property real minimumFontScaling: 0.25
    readonly property real maximumFontScaling: 2.50

    readonly property int defaultMargin: 16

    readonly property real minBurnInFadeTime: 0.16
    readonly property real maxBurnInFadeTime: 1.6

    property bool isMacOS: Qt.platform.os === "osx"

    // GENERAL SETTINGS ///////////////////////////////////////////////////////
    property bool showMenubar: false

    property bool showTerminalSize: true
    property real windowScaling: 1.0

    property int effectsFrameSkip: 3
    property bool verbose: false

    property real bloomQuality: 0.5
    property real burnInQuality: 0.5

    property bool blinkingCursor: false

    // CARAT SETTINGS /////////////////////////////////////////////////////////
    readonly property string defaultToggleShortcut: "F10"
    // Global hotkey that shows and hides the terminal; empty means no hotkey.
    property string toggleShortcut: defaultToggleShortcut
    // Maximum width of a tab, in characters (like in Guake).
    property int tabMaxWidth: 55
    property bool hideSingleTabBar: false
    // Close buttons and middle click on tabs; without them tabs close only from the context menu.
    property bool showTabCloseButtons: true
    // "end" or "afterCurrent"
    property string newTabPosition: "end"
    // Where the find bar (Ctrl+Shift+F) shows: "bottom" or "top" (under the tab bar).
    property string findBarPosition: "bottom"
    // "current" (folder of the current tab) or "home"
    property string newTabDirectory: "current"
    // Colors of the tab bar and dialogs: from the desktop theme, or Qt's built-in ones.
    property bool useSystemTheme: true
    // Remember the tabs on exit and reopen them on startup.
    property bool saveSession: true
    // Icon in the system tray (left click shows / hides, right click opens a menu).
    property bool showTrayIcon: true
    // Like Guake, the terminal is not in the taskbar by default.
    property bool showInTaskbar: false
    // Mouse wheel step = this many lines; touchpad scrolling follows proportionally.
    property int scrollLinesPerWheelStep: 3
    // Button with the context menu at the very edge of the tab bar: "left", "right" or "off".
    property string menuButtonPosition: "left"
    // Workspaces: named sets of tabs, switched from a button in the tab bar (like in Vivaldi).
    property bool workspacesEnabled: false
    // "left" or "right" of the tabs
    property string workspacesButtonPosition: "left"
    // "iconName" (icon and name of the workspace) or "icon"
    property string workspacesButtonStyle: "iconName"
    // Fullscreen hides the tab bar; it can slide out over the terminal when the pointer stays
    // at the top edge, and for a moment when the tab or the workspace changes.
    property bool fullscreenTabsOnHover: true
    property bool fullscreenTabsOnSwitch: true


    // PROFILE SETTINGS ///////////////////////////////////////////////////////
    // The 16 terminal colors: a .colorscheme file of qmltermwidget (app/color-schemes holds ours).
    readonly property string defaultColorScheme: "cool-retro-term"
    property string colorScheme: defaultColorScheme
    // Filled in by the first terminal (qmltermwidget knows the palettes), for the settings.
    property var availableColorSchemes: []
    property real windowOpacity: 1.0
    property real ambientLight: 0.2
    property real contrast: 0.80
    property real brightness: 0.5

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
        baseFontScaling: baseFontScaling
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
                                                   + composeCustomProfilesString()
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

    function stringify(obj) {
        var replacer = function (key, val) {
            return val.toFixed ? Number(val.toFixed(4)) : val
        }
        return JSON.stringify(obj, replacer, 2)
    }

    function composeSettingsString() {
        var settings = {
            "activeProfileName": activeProfileName,
            "showTerminalSize": showTerminalSize,
            "showMenubar": showMenubar,
            "useCustomCommand": useCustomCommand,
            "customCommand": customCommand,
            "toggleShortcut": toggleShortcut,
            "tabMaxWidth": tabMaxWidth,
            "hideSingleTabBar": hideSingleTabBar,
            "showTabCloseButtons": showTabCloseButtons,
            "newTabPosition": newTabPosition,
            "findBarPosition": findBarPosition,
            "newTabDirectory": newTabDirectory,
            "saveSession": saveSession,
            "useSystemTheme": useSystemTheme,
            "showTrayIcon": showTrayIcon,
            "showInTaskbar": showInTaskbar,
            "scrollLinesPerWheelStep": scrollLinesPerWheelStep,
            "menuButtonPosition": menuButtonPosition,
            "workspacesEnabled": workspacesEnabled,
            "workspacesButtonPosition": workspacesButtonPosition,
            "workspacesButtonStyle": workspacesButtonStyle,
            "fullscreenTabsOnHover": fullscreenTabsOnHover,
            "fullscreenTabsOnSwitch": fullscreenTabsOnSwitch,
            "profileShortcuts": profileShortcuts
        }
        return stringify(settings)
    }

    function composeProfileObject() {
        var profile = {
            "backgroundColor": _backgroundColor,
            "fontColor": _fontColor,
            "flickering": flickering,
            "horizontalSync": horizontalSync,
            "staticNoise": staticNoise,
            "chromaColor": chromaColor,
            "saturationColor": saturationColor,
            "screenCurvature": screenCurvature,
            "glowingLine": glowingLine,
            "burnIn": burnIn,
            "bloom": bloom,
            "rasterization": rasterization,
            "jitter": jitter,
            "rgbShift": rgbShift,
            "brightness": brightness,
            "contrast": contrast,
            "ambientLight": ambientLight,
            "windowOpacity": windowOpacity,
            "fontName": fontName,
            "fontSource": fontSource,
            "fontWidth": fontWidth,
            "lineSpacing": lineSpacing,
            "margin": _margin,
            "blinkingCursor": blinkingCursor,
            "frameSize": _frameSize,
            "screenRadius": _screenRadius,
            "frameColor": _frameColor,
            "frameShininess": _frameShininess,
            "colorScheme": colorScheme,
            "fontScaling": fontScaling,
            "effectsFrameSkip": effectsFrameSkip,
            "windowScaling": windowScaling,
            "bloomQuality": bloomQuality,
            "burnInQuality": burnInQuality
        }
        return profile
    }

    function composeProfileString() {
        return stringify(composeProfileObject())
    }

    // settings.json: { "settings": application settings, "profile": the current look }.
    function loadSettings() {
        var data = storage.readJson(storage.settingsPath)
        if (!data || !data.settings || !data.profile)
            return false

        // Settings files from before the font size and performance were part of profiles.
        for (var key in profileDefaults) {
            if (data.profile[key] === undefined && data.settings[key] !== undefined)
                data.profile[key] = data.settings[key]
        }

        var settingsString = JSON.stringify(data.settings)
        var profileString = JSON.stringify(data.profile)
        loadSettingsString(settingsString)
        loadProfileString(profileString)

        if (verbose)
            console.log("Loading settings: " + settingsString + profileString)
        return true
    }

    function storeSettings() {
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

    function loadSettingsString(settingsString) {
        var settings = JSON.parse(settingsString)

        showTerminalSize = settings.showTerminalSize
                !== undefined ? settings.showTerminalSize : showTerminalSize

        effectsFrameSkip = settings.effectsFrameSkip !== undefined ? settings.effectsFrameSkip : effectsFrameSkip
        windowScaling = settings.windowScaling
                !== undefined ? settings.windowScaling : windowScaling

        fontScaling = settings.fontScaling !== undefined ? settings.fontScaling : fontScaling

        showMenubar = settings.showMenubar !== undefined ? settings.showMenubar : showMenubar

        bloomQuality = settings.bloomQuality !== undefined ? settings.bloomQuality : bloomQuality
        burnInQuality = settings.burnInQuality
                !== undefined ? settings.burnInQuality : burnInQuality

        useCustomCommand = settings.useCustomCommand
                !== undefined ? settings.useCustomCommand : useCustomCommand
        customCommand = settings.customCommand
                !== undefined ? settings.customCommand : customCommand

        toggleShortcut = settings.toggleShortcut
                !== undefined ? settings.toggleShortcut : toggleShortcut
        tabMaxWidth = settings.tabMaxWidth !== undefined ? settings.tabMaxWidth : tabMaxWidth
        hideSingleTabBar = settings.hideSingleTabBar
                !== undefined ? settings.hideSingleTabBar : hideSingleTabBar
        showTabCloseButtons = settings.showTabCloseButtons
                !== undefined ? settings.showTabCloseButtons : showTabCloseButtons
        newTabPosition = settings.newTabPosition !== undefined ? settings.newTabPosition : newTabPosition
        findBarPosition = settings.findBarPosition !== undefined ? settings.findBarPosition : findBarPosition
        newTabDirectory = settings.newTabDirectory
                !== undefined ? settings.newTabDirectory : newTabDirectory
        saveSession = settings.saveSession !== undefined ? settings.saveSession : saveSession
        useSystemTheme = settings.useSystemTheme
                !== undefined ? settings.useSystemTheme : useSystemTheme
        showTrayIcon = settings.showTrayIcon !== undefined ? settings.showTrayIcon : showTrayIcon
        showInTaskbar = settings.showInTaskbar !== undefined ? settings.showInTaskbar : showInTaskbar
        scrollLinesPerWheelStep = settings.scrollLinesPerWheelStep
                !== undefined ? settings.scrollLinesPerWheelStep : scrollLinesPerWheelStep
        menuButtonPosition = settings.menuButtonPosition
                !== undefined ? settings.menuButtonPosition : menuButtonPosition
        workspacesEnabled = settings.workspacesEnabled !== undefined ? settings.workspacesEnabled : workspacesEnabled
        workspacesButtonPosition = settings.workspacesButtonPosition
                !== undefined ? settings.workspacesButtonPosition : workspacesButtonPosition
        workspacesButtonStyle = settings.workspacesButtonStyle
                !== undefined ? settings.workspacesButtonStyle : workspacesButtonStyle
        fullscreenTabsOnHover = settings.fullscreenTabsOnHover
                !== undefined ? settings.fullscreenTabsOnHover : fullscreenTabsOnHover
        fullscreenTabsOnSwitch = settings.fullscreenTabsOnSwitch
                !== undefined ? settings.fullscreenTabsOnSwitch : fullscreenTabsOnSwitch
        activeProfileName = settings.activeProfileName
                !== undefined ? settings.activeProfileName : activeProfileName
        if (Array.isArray(settings.profileShortcuts)) {
            profileShortcuts = settings.profileShortcuts
        } else if (settings.focusShortcut && settings.focusProfileName) {
            // The focus mode of earlier versions becomes the hotkey of its profile.
            profileShortcuts = [{ "name": settings.focusProfileName, "sequence": settings.focusShortcut }]
        }
    }

    function loadProfileString(profileString) {
        var settings = JSON.parse(profileString)

        _backgroundColor = settings.backgroundColor
                !== undefined ? settings.backgroundColor : _backgroundColor
        _fontColor = settings.fontColor !== undefined ? settings.fontColor : _fontColor

        horizontalSync = settings.horizontalSync
                !== undefined ? settings.horizontalSync : horizontalSync
        flickering = settings.flickering !== undefined ? settings.flickering : flickering
        staticNoise = settings.staticNoise !== undefined ? settings.staticNoise : staticNoise
        chromaColor = settings.chromaColor !== undefined ? settings.chromaColor : chromaColor
        saturationColor = settings.saturationColor
                !== undefined ? settings.saturationColor : saturationColor
        screenCurvature = settings.screenCurvature
                !== undefined ? settings.screenCurvature : screenCurvature
        glowingLine = settings.glowingLine !== undefined ? settings.glowingLine : glowingLine

        burnIn = settings.burnIn !== undefined ? settings.burnIn : burnIn
        bloom = settings.bloom !== undefined ? settings.bloom : bloom

        rasterization = settings.rasterization
                !== undefined ? settings.rasterization : rasterization

        jitter = settings.jitter !== undefined ? settings.jitter : jitter

        rgbShift = settings.rgbShift !== undefined ? settings.rgbShift : rgbShift

        ambientLight = settings.ambientLight !== undefined ? settings.ambientLight : ambientLight
        contrast = settings.contrast !== undefined ? settings.contrast : contrast
        brightness = settings.brightness !== undefined ? settings.brightness : brightness
        windowOpacity = settings.windowOpacity
                !== undefined ? settings.windowOpacity : windowOpacity

        fontSource = settings.fontSource !== undefined ? settings.fontSource : fontSource
        fontName = settings.fontName !== undefined ? settings.fontName : fontName
        fontWidth = settings.fontWidth !== undefined ? settings.fontWidth : fontWidth
        lineSpacing = settings.lineSpacing !== undefined ? settings.lineSpacing : lineSpacing

        _margin = settings.margin !== undefined ? settings.margin : _margin
        _frameSize = settings.frameSize !== undefined ? settings.frameSize : _frameSize
        _screenRadius = settings.screenRadius !== undefined ? settings.screenRadius : _screenRadius
        _frameColor = settings.frameColor !== undefined ? settings.frameColor : _frameColor
        _frameShininess = settings.frameShininess !== undefined ? settings.frameShininess : _frameShininess

        blinkingCursor = settings.blinkingCursor !== undefined ? settings.blinkingCursor : blinkingCursor
        // Profiles from before the palette setting use the original one, not the previous profile's.
        colorScheme = settings.colorScheme !== undefined ? settings.colorScheme : defaultColorScheme

        // Not part of the built-in profiles: their defaults, not the previous profile's values.
        fontScaling = settings.fontScaling !== undefined ? settings.fontScaling : profileDefaults.fontScaling
        effectsFrameSkip = settings.effectsFrameSkip !== undefined ? settings.effectsFrameSkip : profileDefaults.effectsFrameSkip
        windowScaling = settings.windowScaling !== undefined ? settings.windowScaling : profileDefaults.windowScaling
        bloomQuality = settings.bloomQuality !== undefined ? settings.bloomQuality : profileDefaults.bloomQuality
        burnInQuality = settings.burnInQuality !== undefined ? settings.burnInQuality : profileDefaults.burnInQuality
    }

    // One file per custom profile in ~/.config/carat/profiles (see Storage.qml).
    function storeCustomProfiles() {
        var customProfiles = JSON.parse(composeCustomProfilesString())
        var profiles = []
        for (var i = 0; i < customProfiles.length; i++)
            profiles.push({ "name": customProfiles[i].text, "created": customProfiles[i].created,
                            "profile": JSON.parse(customProfiles[i].obj_string) })
        storage.writeProfiles(profiles)
    }

    function loadCustomProfiles() {
        var profiles = storage.readProfiles()
        var customProfiles = []
        for (var i = 0; i < profiles.length; i++)
            customProfiles.push({ "text": profiles[i].name, "obj_string": JSON.stringify(profiles[i].profile),
                                  "builtin": false, "created": profiles[i].created })
        loadCustomProfilesString(JSON.stringify(customProfiles))
    }

    function loadCustomProfilesString(customProfilesString) {
        var customProfiles = JSON.parse(customProfilesString)
        for (var i = 0; i < customProfiles.length; i++) {
            var profile = customProfiles[i]

            if (verbose)
                console.log("Loading custom profile: " + stringify(profile))

            profilesList.append(profile)
        }
    }

    function composeCustomProfilesString() {
        var customProfiles = []
        for (var i = 0; i < profilesList.count; i++) {
            var profile = profilesList.get(i)
            if (profile.builtin)
                continue
            customProfiles.push({
                                    "text": profile.text,
                                    "obj_string": profile.obj_string,
                                    "builtin": false,
                                    "created": profile.created || ""
                                })
        }
        return stringify(customProfiles)
    }

    function loadProfile(index) {
        activateProfile(profilesList.get(index).text)
    }

    // created: when the profile was made (ISO date), to list the newest custom profiles first.
    function appendCustomProfile(name, profileString) {
        profilesList.append({
                                "text": name,
                                "obj_string": profileString,
                                "builtin": false,
                                "created": new Date().toISOString()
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

    readonly property int activeProfileIndex: _profileIndexOf(activeProfileName, profilesList.count)
    readonly property bool activeProfileBuiltin: activeProfileIndex >= 0
                                                 && profilesList.get(activeProfileIndex).builtin
    readonly property bool activeProfileModified: _differsFromStored(_liveProfileString, activeProfileIndex,
                                                                      _profilesRevision)

    // Built-in profiles made for carat; the other built-in ones come from cool-retro-term.
    readonly property var caratProfileNames: ["Plain", "Plain 2"]

    // Values of the settings that were not part of profiles at first: a profile without them
    // gets these (so switching does not carry the font size over from the previous profile).
    readonly property var profileDefaults: ({
        "colorScheme": defaultColorScheme,
        "fontScaling": 1.0,
        "effectsFrameSkip": 3,
        "windowScaling": 1.0,
        "bloomQuality": 0.5,
        "burnInQuality": 0.5
    })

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
        var profile = profilesList.get(index)
        if (!profile.builtin)
            return "custom"
        return caratProfileNames.indexOf(profile.text) !== -1 ? "carat" : "cool-retro-term"
    }

    // count: only there so that bindings follow additions and removals.
    function _profileIndexOf(name, count) {
        return getProfileIndexByName(name)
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
        loadProfileString(profilesList.get(index).obj_string)
        activeProfileName = name
        return true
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
        appendCustomProfile(name, _liveProfileString)
        previousProfileName = activeProfileName
        activeProfileName = name
        _profilesRevision++
        return name
    }

    function revertActiveProfile() {
        if (activeProfileIndex < 0)
            return
        loadProfileString(profilesList.get(activeProfileIndex).obj_string)
    }

    // At startup the active profile is loaded as saved (its file may also have been edited
    // outside carat). Settings from before active profiles get the custom profile that matches
    // the current look, or a new one made from it.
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
        appendCustomProfile(name, _liveProfileString)
        activeProfileName = name
    }

    // Custom profiles made before some settings were part of profiles get the values those
    // settings had then (the current ones), not the defaults.
    function _completeCustomProfiles() {
        var live = composeProfileObject()
        for (var i = 0; i < profilesList.count; i++) {
            if (profilesList.get(i).builtin)
                continue
            var stored = JSON.parse(profilesList.get(i).obj_string)
            var changed = false
            for (var key in profileDefaults) {
                if (stored[key] === undefined) {
                    stored[key] = live[key]
                    changed = true
                }
            }
            if (changed)
                profilesList.setProperty(i, "obj_string", stringify(stored))
        }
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
            var data = JSON.parse(fileIO.read(url))
            if (!data || typeof data !== "object" || Array.isArray(data))
                return qsTr("The file is not a profile.")
            var fileName = decodeURIComponent(String(url).split("/").pop()).replace(/\.json$/i, "")
            var name = uniqueProfileName(data.name ? String(data.name) : fileName)
            delete data.name
            delete data.version
            delete data.created
            appendCustomProfile(name, stringify(data))
            activateProfile(name)
            return ""
        } catch (error) {
            return qsTr("The file could not be read as a profile: ") + error
        }
    }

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

    // An empty sequence removes the hotkey. A sequence taken by another profile moves to this
    // one. Returns an error message, or "".
    function setProfileShortcut(name, sequence) {
        var list = []
        for (var i = 0; i < profileShortcuts.length; i++) {
            var entry = profileShortcuts[i]
            if (entry.name !== name && entry.sequence !== sequence)
                list.push({ "name": entry.name, "sequence": entry.sequence })
        }
        if (sequence !== "")
            list.push({ "name": name, "sequence": sequence })
        profileShortcuts = list
        return ""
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
    property ListModel profilesList: ListModel {
        ListElement {
            text: "Default Amber"
            obj_string: '{
                "ambientLight": 0.3,
                "backgroundColor": "#000000",
                "bloom": 0.6,
                "brightness": 0.5,
                "burnIn": 0.3,
                "chromaColor": 0.2,
                "contrast": 0.8,
                "flickering": 0.1,
                "fontColor": "#ff8100",
                "fontName": "TERMINESS_SCALED",
                "fontSource": 0,
                "fontWidth": 1,
                "lineSpacing": 0.1,
                "glowingLine": 0.2,
                "horizontalSync": 0.1,
                "jitter": 0.2,
                "rasterization": 0,
                "rgbShift": 0,
                "saturationColor": 0.2,
                "screenCurvature": 0.2,
                "screenRadius": 0.1,
                "staticNoise": 0.1,
                "windowOpacity": 1,
                "margin": 0.3,
                "blinkingCursor": false,
                "frameSize": 0.1,
                "frameColor": "#cfcfcf",
                "frameShininess": 0.3
            }'
            builtin: true
        }
        ListElement {
            text: "Monochrome Green"
            obj_string: '{
                "ambientLight": 0.3,
                "backgroundColor": "#000000",
                "bloom": 0.5,
                "brightness": 0.5,
                "burnIn": 0.3,
                "chromaColor": 0.0,
                "contrast": 0.8,
                "flickering": 0.1,
                "fontColor": "#0ccc68",
                "fontName": "DEPARTURE_MONO_SCALED",
                "fontSource": 0,
                "fontWidth": 1,
                "lineSpacing": 0.1,
                "glowingLine": 0.2,
                "horizontalSync": 0.1,
                "jitter": 0.2,
                "rasterization": 0,
                "rgbShift": 0,
                "saturationColor": 0.0,
                "screenCurvature": 0.3,
                "screenRadius": 0.2,
                "staticNoise": 0.1,
                "windowOpacity": 1,
                "margin": 0.3,
                "blinkingCursor": false,
                "frameSize": 0.1,
                "frameColor": "#d4d4d4",
                "frameShininess": 0.1
            }'
            builtin: true
        }
        ListElement {
            text: "Deep Blue"
            obj_string: '{
                "ambientLight": 0.0,
                "backgroundColor": "#000000",
                "bloom": 0.6,
                "brightness": 0.5,
                "burnIn": 0.3,
                "chromaColor": 1.0,
                "contrast": 0.8,
                "flickering": 0.1,
                "fontColor": "#7fb4ff",
                "fontName": "BIGBLUE_TERMINAL_SCALED",
                "fontSource": 0,
                "fontWidth": 1,
                "lineSpacing": 0.1,
                "glowingLine": 0.2,
                "horizontalSync": 0.1,
                "jitter": 0.2,
                "rasterization": 0,
                "rgbShift": 0,
                "saturationColor": 0.2,
                "screenCurvature": 0.4,
                "screenRadius": 0.1,
                "staticNoise": 0.1,
                "windowOpacity": 1,
                "margin": 0.3,
                "blinkingCursor": false,
                "frameSize": 0.1,
                "frameColor": "#ffffff",
                "frameShininess": 0.9
            }'
            builtin: true
        }
        ListElement {
            text: "Commodore 64"
            obj_string: '{
                "ambientLight": 0.4,
                "backgroundColor": "#3b3b8f",
                "bloom": 0.4,
                "brightness": 0.6,
                "burnIn": 0.1,
                "chromaColor": 0.0,
                "contrast": 0.7,
                "flickering": 0.1,
                "fontColor": "#a9a7ff",
                "fontName": "COMMODORE_64_SCALED",
                "fontSource": 0,
                "fontWidth": 1,
                "lineSpacing": 0.1,
                "glowingLine": 0.1,
                "horizontalSync": 0.0,
                "jitter": 0.0,
                "rasterization": 1,
                "rgbShift": 0,
                "saturationColor": 0,
                "screenCurvature": 0.5,
                "screenRadius": 0.1,
                "staticNoise": 0.1,
                "windowOpacity": 1,
                "margin": 0.3,
                "blinkingCursor": false,
                "frameSize": 0.5,
                "frameColor": "#999999",
                "frameShininess": 0.0
            }'
            builtin: true
        }
        ListElement {
            text: "Commodore PET"
            obj_string: '{
                "ambientLight": 0.0,
                "backgroundColor": "#000000",
                "bloom": 0.4,
                "brightness": 0.5,
                "burnIn": 0.4,
                "chromaColor": 0,
                "contrast": 0.8,
                "flickering": 0.2,
                "fontColor": "#ffffff",
                "fontName": "COMMODORE_PET_SCALED",
                "fontSource": 0,
                "fontWidth": 1.25,
                "lineSpacing": 0.1,
                "glowingLine": 0.3,
                "horizontalSync": 0.2,
                "jitter": 0.15,
                "rasterization": 1,
                "rgbShift": 0.0,
                "saturationColor": 0,
                "screenCurvature": 0.7,
                "screenRadius": 0.3,
                "staticNoise": 0.2,
                "windowOpacity": 1,
                "margin": 0.2,
                "blinkingCursor": false,
                "frameSize": 0.5,
                "frameColor": "#000000",
                "frameShininess": 0.6
            }'
            builtin: true
        }
        ListElement {
            text: "Apple ]["
            obj_string: '{
                "ambientLight": 1.0,
                "backgroundColor": "#001100",
                "bloom": 0.3,
                "brightness": 0.5,
                "burnIn": 0.3,
                "chromaColor": 0,
                "contrast": 0.8,
                "flickering": 0.2,
                "fontColor": "#4dff6b",
                "fontName": "APPLE_II_SCALED",
                "fontSource": 0,
                "fontWidth": 1.25,
                "lineSpacing": 0.1,
                "glowingLine": 0.3,
                "horizontalSync": 0.2,
                "jitter": 0.2,
                "rasterization": 1,
                "rgbShift": 0.0,
                "saturationColor": 0,
                "screenCurvature": 0.5,
                "screenRadius": 0.3,
                "staticNoise": 0.2,
                "windowOpacity": 1,
                "margin": 0.0,
                "blinkingCursor": false,
                "frameSize": 0.2,
                "frameColor": "#ffffff",
                "frameShininess": 0.8
            }'
            builtin: true
        }
        ListElement {
            text: "Atari 400"
            obj_string: '{
                "ambientLight": 0.1,
                "backgroundColor": "#0f1f5a",
                "bloom": 0.1,
                "brightness": 0.6,
                "burnIn": 0.2,
                "chromaColor": 0,
                "contrast": 0.9,
                "flickering": 0.1,
                "fontColor": "#8ed6ff",
                "fontName": "ATARI_400_SCALED",
                "fontSource": 0,
                "fontWidth": 1,
                "lineSpacing": 0.1,
                "glowingLine": 0.1,
                "horizontalSync": 0.0,
                "jitter": 0.0,
                "rasterization": 1,
                "rgbShift": 0.0,
                "saturationColor": 0,
                "screenCurvature": 0.4,
                "screenRadius": 0.2,
                "staticNoise": 0.1,
                "windowOpacity": 1,
                "margin": 0.2,
                "blinkingCursor": false,
                "frameSize": 0.4,
                "frameColor": "#cccccc",
                "frameShininess": 0.3
            }'
            builtin: true
        }
        ListElement {
            text: "IBM VGA 8x16"
            obj_string: '{
                "ambientLight": 0.2,
                "backgroundColor": "#000000",
                "bloom": 0.2,
                "brightness": 0.6,
                "burnIn": 0.1,
                "chromaColor": 0.5,
                "contrast": 1.0,
                "flickering": 0.1,
                "fontColor": "#c0c0c0",
                "fontName": "IBM_VGA_8x16",
                "fontSource": 0,
                "fontWidth": 1,
                "lineSpacing": 0.1,
                "glowingLine": 0.1,
                "horizontalSync": 0.0,
                "jitter": 0.0,
                "rasterization": 1,
                "rgbShift": 0.1,
                "saturationColor": 0,
                "screenCurvature": 0.3,
                "screenRadius": 0.1,
                "staticNoise": 0.0,
                "windowOpacity": 1,
                "margin": 0.2,
                "blinkingCursor": false,
                "frameSize": 0.1,
                "frameColor": "#ffffff",
                "frameShininess": 0.3
            }'
            builtin: true
        }
        ListElement {
            text: "IBM 3278 Reborn"
            obj_string: '{
                "ambientLight": 0.2,
                "backgroundColor": "#000000",
                "bloom": 0.2,
                "brightness": 0.5,
                "burnIn": 0.5,
                "chromaColor": 0,
                "contrast": 0.8,
                "flickering": 0,
                "fontColor": "#3cff7a",
                "fontName": "IBM_3278",
                "fontSource": 0,
                "fontWidth": 1,
                "lineSpacing": 0.1,
                "glowingLine": 0.0,
                "horizontalSync": 0,
                "jitter": 0,
                "rasterization": 4,
                "rgbShift": 0,
                "saturationColor": 0,
                "screenCurvature": 0,
                "screenRadius": 0.0,
                "staticNoise": 0.0,
                "windowOpacity": 1,
                "margin": 0.1,
                "blinkingCursor": false,
                "frameSize": 0,
                "frameColor": "#ffffff",
                "frameShininess": 0.2
            }'
            builtin: true
        }
        ListElement {
            text: "Neon Cyan"
            obj_string: '{
                "ambientLight": 0.1,
                "backgroundColor": "#001018",
                "bloom": 0.6,
                "brightness": 0.6,
                "burnIn": 0.1,
                "chromaColor": 1,
                "contrast": 0.9,
                "flickering": 0.1,
                "fontColor": "#52f7ff",
                "fontName": "IOSEVKA",
                "fontSource": 0,
                "fontWidth": 1,
                "lineSpacing": 0.1,
                "glowingLine": 0.2,
                "horizontalSync": 0.0,
                "jitter": 0.1,
                "rasterization": 4,
                "rgbShift": 0.0,
                "saturationColor": 0.6,
                "screenCurvature": 0,
                "screenRadius": 0.0,
                "staticNoise": 0.1,
                "windowOpacity": 0.8,
                "margin": 0.1,
                "blinkingCursor": false,
                "frameSize": 0,
                "frameColor": "#c3c3c3",
                "frameShininess": 0.2
            }'
            builtin: true
        }
        ListElement {
            text: "Ghost Terminal"
            obj_string: '{
                "ambientLight": 0.3,
                "backgroundColor": "#0b1014",
                "bloom": 0.3,
                "brightness": 0.6,
                "burnIn": 0.2,
                "chromaColor": 0,
                "contrast": 0.5,
                "flickering": 0.0,
                "fontColor": "#a6b3c0",
                "fontName": "JETBRAINS_MONO",
                "fontSource": 0,
                "fontWidth": 1,
                "lineSpacing": 0.1,
                "glowingLine": 0.1,
                "horizontalSync": 0.0,
                "jitter": 0.0,
                "rasterization": 4,
                "rgbShift": 0.0,
                "saturationColor": 0.0,
                "screenCurvature": 0,
                "screenRadius": 0.0,
                "staticNoise": 0.1,
                "windowOpacity": 0.7,
                "margin": 0.1,
                "blinkingCursor": false,
                "frameSize": 0,
                "frameColor": "#a7a7a7",
                "frameShininess": 0.2
            }'
            builtin: true
        }
        ListElement {
            text: "Plasma"
            obj_string: '{
                "ambientLight": 0.1,
                "backgroundColor": "#070014",
                "bloom": 0.7,
                "brightness": 0.6,
                "burnIn": 0.1,
                "chromaColor": 1,
                "contrast": 0.8,
                "flickering": 0.1,
                "fontColor": "#ff9bd6",
                "fontName": "FIRA_CODE",
                "fontSource": 0,
                "fontWidth": 1,
                "lineSpacing": 0.1,
                "glowingLine": 0.2,
                "horizontalSync": 0.0,
                "jitter": 0.1,
                "rasterization": 4,
                "rgbShift": 0.1,
                "saturationColor": 0.8,
                "screenCurvature": 0,
                "screenRadius": 0.0,
                "staticNoise": 0.1,
                "windowOpacity": 1.0,
                "margin": 0.1,
                "blinkingCursor": false,
                "frameSize": 0,
                "frameColor": "#d0d0d0",
                "frameShininess": 0.2
            }'
            builtin: true
        }
        ListElement {
            text: "Boring"
            obj_string: '{
                "ambientLight": 0.1,
                "backgroundColor": "#000000",
                "bloom": 0.5,
                "brightness": 0.5,
                "burnIn": 0.05,
                "chromaColor": 1,
                "contrast": 0.8,
                "flickering": 0.0,
                "fontColor": "#ffffff",
                "fontName": "JETBRAINS_MONO",
                "fontSource": 0,
                "fontWidth": 1,
                "lineSpacing": 0.1,
                "glowingLine": 0.1,
                "horizontalSync": 0,
                "jitter": 0.0,
                "rasterization": 4,
                "rgbShift": 0,
                "saturationColor": 0.0,
                "screenCurvature": 0,
                "screenRadius": 0.0,
                "staticNoise": 0.0,
                "windowOpacity": 1.0,
                "margin": 0.0,
                "blinkingCursor": false,
                "frameSize": 0,
                "frameColor": "#c0c0c0",
                "frameShininess": 0.2
            }'
            builtin: true
        }
        ListElement {
            text: "E-Ink"
            obj_string: '{
                "ambientLight": 0.6,
                "backgroundColor": "#f2f2ec",
                "bloom": 0.0,
                "brightness": 1.0,
                "burnIn": 0.6,
                "chromaColor": 0,
                "contrast": 0.5,
                "flickering": 0.0,
                "fontColor": "#101010",
                "fontName": "HACK",
                "fontSource": 0,
                "fontWidth": 1,
                "lineSpacing": 0.1,
                "glowingLine": 0.0,
                "horizontalSync": 0.0,
                "jitter": 0.0,
                "rasterization": 4,
                "rgbShift": 0,
                "saturationColor": 0,
                "screenCurvature": 0,
                "screenRadius": 0.0,
                "staticNoise": 0.0,
                "windowOpacity": 1,
                "margin": 0.1,
                "blinkingCursor": false,
                "frameSize": 0,
                "frameColor": "#cdcdcd",
                "frameShininess": 0.2
            }'
            builtin: true
        }
        // carat: a plain terminal like Guake's default look: the
        // Thayer Bright palette, #f8f8f8 on #1b1d1e, the system monospace font. Full chroma and
        // contrast show the palette's colors as they are.
        ListElement {
            text: "Plain"
            obj_string: '{
                "ambientLight": 0,
                "backgroundColor": "#1b1d1e",
                "bloom": 0,
                "brightness": 0.5,
                "burnIn": 0,
                "chromaColor": 1,
                "contrast": 1,
                "flickering": 0,
                "fontColor": "#f8f8f8",
                "fontName": "DejaVu Sans Mono",
                "fontSource": 1,
                "fontWidth": 1,
                "lineSpacing": 0,
                "glowingLine": 0,
                "horizontalSync": 0,
                "jitter": 0,
                "rasterization": 4,
                "rgbShift": 0,
                "saturationColor": 0,
                "screenCurvature": 0,
                "screenRadius": 0,
                "staticNoise": 0,
                "windowOpacity": 1,
                "margin": 0.1,
                "blinkingCursor": false,
                "frameSize": 0,
                "frameColor": "#c0c0c0",
                "frameShininess": 0,
                "colorScheme": "ThayerBright"
            }'
            builtin: true
        }
        // carat: the first plain profile, white on pure black with the original saturated palette.
        ListElement {
            text: "Plain 2"
            obj_string: '{
                "ambientLight": 0,
                "backgroundColor": "#000000",
                "bloom": 0,
                "brightness": 0.5,
                "burnIn": 0,
                "chromaColor": 1,
                "contrast": 1,
                "flickering": 0,
                "fontColor": "#ffffff",
                "fontName": "JETBRAINS_MONO",
                "fontSource": 0,
                "fontWidth": 1,
                "lineSpacing": 0,
                "glowingLine": 0,
                "horizontalSync": 0,
                "jitter": 0,
                "rasterization": 4,
                "rgbShift": 0,
                "saturationColor": 0,
                "screenCurvature": 0,
                "screenRadius": 0,
                "staticNoise": 0,
                "windowOpacity": 1,
                "margin": 0.1,
                "blinkingCursor": false,
                "frameSize": 0,
                "frameColor": "#c0c0c0",
                "frameShininess": 0
            }'
            builtin: true
        }
    }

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
        if (args.indexOf("--verbose") !== -1) {
            verbose = true
        }
        var settingsLoaded = false
        if (args.indexOf("--default-settings") === -1) {
            settingsLoaded = loadSettings()
        }

        loadCustomProfiles()
        _completeCustomProfiles()
        _refreshOrderedProfiles()
        initActiveProfile(settingsLoaded)

        var profileArgPosition = args.indexOf("--profile")
        if (profileArgPosition !== -1) {
            if (!activateProfile(args[profileArgPosition + 1]))
                console.log("Warning: selected profile is not valid; ignoring it")
        }

        // Only now: the values loaded above must not be overwritten by the defaults.
        _autoSaveReady = true
        // Settings migrated above (active profile chosen, values moved into the profile) are
        // written at once, not at the first change.
        autoSaveTimer.restart()
        initializedSettings()
    }

    // VARS ///////////////////////////////////////////////////////////////////
    property Label _sampleLabel: Label {
        text: "100%"
    }
    property real labelWidth: _sampleLabel.width
}
