import QtQuick
import QtTest
import Carat

import "qrc:/qt/qml/Carat/utils.js" as Utils

// The settings, the profiles, the hotkeys and the export: what Main.qml has, without windows.
Item {
    id: appRoot

    // The names the parts of carat look for.
    property ApplicationSettings appSettings: null
    property var window: null

    Terminal { id: terminal }

    Component {
        id: settingsComponent
        ApplicationSettings { }
    }

    Component {
        id: transferComponent
        SettingsTransfer { }
    }

    component Tests: TestCase {
        readonly property string configDir: configFiles.configDir
        readonly property string settingsPath: configDir + "/settings.json"
        readonly property var settings: appRoot.appSettings

        // Starts "carat" again, with the files as they are.
        function restart() {
            if (appRoot.appSettings) {
                appRoot.appSettings.autoSaveTimer.stop()
                var old = appRoot.appSettings
                appRoot.appSettings = null
                old.destroy()
            }
            appRoot.appSettings = settingsComponent.createObject(appRoot)
        }

        function save() {
            settings.storeSettings()
            settings.storeCustomProfiles()
        }

        function stored() {
            return JSON.parse(configFiles.readText(settingsPath))
        }

        function init() {
            configFiles.removeFile(settingsPath)
            for (var folder of ["profiles", "color-schemes"]) {
                for (var file of configFiles.listFiles(configDir + "/" + folder, "*"))
                    configFiles.removeFile(configDir + "/" + folder + "/" + file)
            }
            restart()
        }
    }

    Tests {
        name: "Settings"

        function test_firstStart() {
            compare(settings.activeProfileName, "Emerald")
            compare(settings.toggleShortcut, "F12")
            compare(settings.welcomeShown, false)
            verify(!settings.activeProfileModified)
        }

        function test_everySettingComesBack() {
            for (var name of settings.storedSettings) {
                verify(settings[name] !== undefined, name)
                if (typeof settings[name] === "boolean")
                    settings[name] = !settings[name]
            }
            settings.windowHeightPercent = 73
            settings.toggleShortcut = "F9"
            settings.hotkeys = { "newTab": "Ctrl+Alt+T" }
            var before = settings.composeSettingsString()
            save()
            restart()
            compare(settings.composeSettingsString(), before)
            compare(settings.windowHeightPercent, 73)
            compare(settings.hotkeyList.sequences.newTab, "Ctrl+Alt+T")
        }

        function test_savedByThemselves() {
            save()
            settings.windowHeightPercent = 61
            tryVerify(() => stored().settings.windowHeightPercent === 61, 3000)
        }

        function test_brokenFile() {
            configFiles.writeText(settingsPath, '{ "settings": {')
            ignoreWarning(/is not valid JSON/)
            restart()
            compare(settings.activeProfileName, "Emerald")
            compare(settings.toggleShortcut, "F12")
        }

        function test_fileOfAnOlderVersion() {
            configFiles.writeText(settingsPath, JSON.stringify({
                "settings": { "windowHeightPercent": 40, "goneSetting": 1, "activeProfileName": "Onyx" }, "profile": {} }))
            restart()
            compare(settings.windowHeightPercent, 40)
            compare(settings.activeProfileName, "Onyx")
            compare(settings.welcomeShown, true) // not a first start
        }

        function test_commandLine_data() {
            return [
                { tag: "plain", line: "htop -d 10", args: ["htop", "-d", "10"] },
                { tag: "quotes", line: "sh -c \"echo 'a b'\"", args: ["sh", "-c", "echo 'a b'"] },
                { tag: "backslash", line: "my\\ program x", args: ["my program", "x"] },
                { tag: "empty", line: "", args: [] }
            ]
        }

        function test_commandLine(data) {
            compare(Utils.tokenizeCommandLine(data.line), data.args)
        }
    }

    Tests {
        name: "Profiles"

        function names() {
            return settings.orderedProfiles.map((profile) => profile.name)
        }

        function test_builtInProfiles() {
            verify(names().length >= 30)
            compare(new Set(names()).size, names().length)
            for (var name of names()) {
                verify(settings.activateProfile(name), name)
                // Loaded whole: nothing in the file is out of range or replaced (e.g. a missing font).
                verify(!settings.activeProfileModified, name)
                var profile = settings.storedProfileObject(settings.activeProfileIndex)
                for (var key in profile)
                    verify(settings.storedProfile[key] !== undefined, name + ": " + key)
                verify(terminal.availableColorSchemes.indexOf(settings.colorScheme) >= 0, name)
            }
        }

        function test_switching() {
            var list = names()
            settings.switchProfileBy(1)
            compare(settings.activeProfileName, list[1])
            settings.switchProfileBy(-1)
            settings.switchProfileBy(-1)
            compare(settings.activeProfileName, list[list.length - 1])
            settings.switchProfileBy(1)
            compare(settings.activeProfileName, list[0])
        }

        function test_hotkeyOfTheActiveProfileGoesBack() {
            settings.toggleProfile("Onyx")
            compare(settings.activeProfileName, "Onyx")
            settings.toggleProfile("Onyx")
            compare(settings.activeProfileName, "Emerald")
        }

        function test_copyChangeSave() {
            settings.bloom = 0.123
            verify(settings.activeProfileModified)
            var copy = settings.saveActiveProfileAsCopy()
            verify(!settings.activeProfileModified)
            compare(names()[0], copy) // one's own come first

            settings.bloom = 0.456
            settings.revertActiveProfile()
            fuzzyCompare(settings.bloom, 0.123, 0.0001)
            settings.bloom = 0.789
            settings.saveActiveProfile()
            save()
            restart()
            compare(settings.activeProfileName, copy)
            fuzzyCompare(settings.bloom, 0.789, 0.0001)
            // The built-in one is as it was.
            settings.activateProfile("Emerald")
            verify(Math.abs(settings.bloom - 0.789) > 0.01)
        }

        function test_unsavedChangesAreDropped() {
            settings.bloom = 0.123
            save()
            restart()
            verify(!settings.activeProfileModified)
        }

        function test_rename() {
            var copy = settings.saveActiveProfileAsCopy()
            settings.setProfileShortcut(copy, "Ctrl+F1")
            verify(settings.renameProfile(copy, "Onyx") !== "")
            verify(settings.renameProfile(copy, "  ") !== "")
            verify(settings.renameProfile("Emerald", "Mine") !== "")
            compare(settings.renameProfile(copy, "Моя тема"), "")
            compare(settings.activeProfileName, "Моя тема")
            compare(settings.profileShortcut("Моя тема"), "Ctrl+F1")
            save()
            compare(configFiles.listFiles(configDir + "/profiles", "*"), ["моя-тема.json"])
            restart()
            compare(settings.activeProfileName, "Моя тема")
        }

        function test_remove() {
            var copy = settings.saveActiveProfileAsCopy()
            settings.setProfileShortcut(copy, "Ctrl+F1")
            save()
            compare(configFiles.listFiles(configDir + "/profiles", "*").length, 1)
            settings.deleteProfile(copy)
            save()
            compare(configFiles.listFiles(configDir + "/profiles", "*").length, 0)
            compare(settings.profileShortcuts.length, 0)
            verify(settings.activeProfileIndex >= 0)
            settings.deleteProfile("Emerald")
            verify(settings.getProfileIndexByName("Emerald") >= 0)
        }

        function test_unreadableProfileFileIsLeftAlone() {
            var path = configDir + "/profiles/typo.json"
            configFiles.writeText(path, "{ oops")
            ignoreWarning(/is not valid JSON/)
            restart()
            save()
            compare(configFiles.readText(path), "{ oops")
        }

        function test_import() {
            var path = configDir + "/shared.json"
            configFiles.writeText(path, JSON.stringify({ "name": "Emerald", "bloom": 0.25, "version": 3 }))
            compare(settings.importProfile("file://" + path), "")
            compare(settings.activeProfileName, "Emerald 2")
            fuzzyCompare(settings.bloom, 0.25, 0.0001)
            configFiles.writeText(path, "[1]")
            verify(settings.importProfile("file://" + path) !== "")
            compare(settings.activeProfileName, "Emerald 2")
        }
    }

    Tests {
        name: "Hotkeys"

        readonly property var hotkeys: settings ? settings.hotkeyList : null

        function test_defaultsDoNotRepeat() {
            var used = Object.values(hotkeys.sequences).filter((sequence) => sequence !== "")
            verify(used.length > 25)
            compare(new Set(used).size, used.length)
        }

        function test_takenHotkeyMoves() {
            compare(hotkeys.otherOwner("find", "Ctrl+Shift+T"), "newTab")
            hotkeys.assign("find", "Ctrl+Shift+T")
            compare(hotkeys.sequences.find, "Ctrl+Shift+T")
            compare(hotkeys.sequences.newTab, "")
            compare(hotkeys.otherOwner("find", "Ctrl+Shift+T"), "")
        }

        function test_profiles() {
            var id = hotkeys.profileId("Onyx")
            hotkeys.assign(id, "Ctrl+Shift+T")
            compare(settings.profileShortcut("Onyx"), "Ctrl+Shift+T")
            compare(hotkeys.sequences.newTab, "")
            hotkeys.assign("newTab", "Ctrl+Shift+T")
            compare(settings.profileShortcut("Onyx"), "")
            compare(hotkeys.sequences.newTab, "Ctrl+Shift+T")
        }

        function test_global() {
            hotkeys.assign("toggle", "F11")
            compare(settings.toggleShortcut, "F11")
            compare(hotkeys.sequences.fullscreen, "")
        }

        function test_reset() {
            var defaults = JSON.stringify(hotkeys.sequences)
            hotkeys.assign("toggle", "F9")
            hotkeys.assign("find", "")
            hotkeys.assign("copy", "Ctrl+Shift+V")
            hotkeys.assign(hotkeys.profileId("Onyx"), "Ctrl+Shift+Q")
            hotkeys.assign(hotkeys.profileId("Ruby"), "Ctrl+F5")
            compare(hotkeys.profilesOnDefaults(), ["Onyx"])
            hotkeys.resetAll()
            compare(JSON.stringify(hotkeys.sequences), defaults)
            compare(settings.profileShortcut("Onyx"), "")
            compare(settings.profileShortcut("Ruby"), "Ctrl+F5")
        }
    }

    Tests {
        name: "Transfer"

        function test_exportAndImport() {
            var transfer = createTemporaryObject(transferComponent, appRoot)
            settings.windowHeightPercent = 66
            settings.hotkeyList.assign("find", "Ctrl+F")
            settings.bloom = 0.321
            var copy = settings.saveActiveProfileAsCopy()
            var path = configDir + "/my.carat"
            configFiles.writeText(path, JSON.stringify(transfer.exportData(false, true, true)))

            init() // another computer
            transfer = createTemporaryObject(transferComponent, appRoot)
            var file = transfer.readFile("file://" + path)
            compare(file.error, undefined)
            transfer.apply(file.data, false, true, true)
            compare(settings.windowHeightPercent, 66)
            compare(settings.hotkeyList.sequences.find, "Ctrl+F")
            compare(settings.activeProfileName, copy)
            fuzzyCompare(settings.bloom, 0.321, 0.0001)
        }

        function test_onlyWhatWasChosen() {
            var transfer = createTemporaryObject(transferComponent, appRoot)
            settings.hotkeyList.assign("find", "Ctrl+F")
            var data = transfer.exportData(false, false, false)
            compare(data.hotkeys, undefined)
            compare(data.settings.hotkeys, undefined)
            compare(data.profiles, undefined)
        }

        function test_wrongFiles_data() {
            return [
                { tag: "not JSON", text: "hello" },
                { tag: "something else", text: '{ "format": "other", "settings": {} }' },
                { tag: "newer", text: '{ "format": "carat-settings", "version": 99, "settings": {} }' },
                { tag: "empty", text: "" }
            ]
        }

        function test_wrongFiles(data) {
            var transfer = createTemporaryObject(transferComponent, appRoot)
            var path = configDir + "/wrong.carat"
            configFiles.writeText(path, data.text)
            verify(transfer.readFile("file://" + path).error !== undefined)
        }

        function test_valuesOfAnotherTypeAreSkipped() {
            var transfer = createTemporaryObject(transferComponent, appRoot)
            var height = settings.windowHeightPercent
            transfer.apply({ "settings": { "windowHeightPercent": "a lot", "tabMaxWidth": 12 } }, false, false, false)
            compare(settings.windowHeightPercent, height)
            compare(settings.tabMaxWidth, 12)
        }
    }
}
