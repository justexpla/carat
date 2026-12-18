import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs

// carat: the settings in one file, to take them to another computer. A .carat file is JSON:
// { "format": "carat-settings", "version": 1, "carat": version, "exported": date,
//   "settings": the application settings, "profile": the current look,
//   and, if chosen: "hotkeys", "profiles" + "colorSchemes", "workspaces" }.
// Importing changes only what the file has; workspaces are added next to the open ones, and
// profiles and color schemes replace those of the same name.
Item {
    id: transfer

    readonly property string formatName: "carat-settings"
    readonly property int formatVersion: 1
    readonly property string schemesDir: appSettings.storage.configDir + "/color-schemes"
    // Kept out of "settings": they belong to the hotkeys group.
    readonly property var hotkeySettings: ["hotkeys", "profileShortcuts"]

    function openExport() {
        exportDialog.open()
    }

    function openImport() {
        importFileDialog.open()
    }

    // EXPORT /////////////////////////////////////////////////////////////////
    function exportData(withWorkspaces, withHotkeys, withProfiles) {
        var settings = JSON.parse(appSettings.composeSettingsString())
        for (var i = 0; i < hotkeySettings.length; i++)
            delete settings[hotkeySettings[i]]
        var data = {
            "format": formatName,
            "version": formatVersion,
            "carat": appSettings.version,
            "exported": new Date().toISOString(),
            "settings": settings,
            "profile": JSON.parse(appSettings.composeProfileString())
        }
        if (withHotkeys)
            data.hotkeys = { "hotkeys": appSettings.hotkeys, "profileShortcuts": appSettings.profileShortcuts }
        if (withProfiles) {
            data.profiles = appSettings.customProfiles().map(function(profile) {
                return { "name": profile.name, "created": profile.created, "profile": JSON.parse(profile.json) }
            })
            var files = configFiles.listFiles(schemesDir, "*.colorscheme")
            data.colorSchemes = []
            for (var f = 0; f < files.length; f++) {
                data.colorSchemes.push({ "name": files[f].replace(/\.colorscheme$/, ""),
                                         "text": configFiles.readText(schemesDir + "/" + files[f]) })
            }
        }
        if (withWorkspaces && appRoot.window) {
            // Names, folders and order; not the text of the tabs.
            var session = appRoot.window.sessionData()
            data.workspaces = session.workspaces.map(function(workspace) {
                return { "name": workspace.name, "tabs": workspace.tabs.map(function(tab) {
                    return { "title": tab.title, "dir": tab.dir }
                }) }
            })
        }
        return data
    }

    // IMPORT /////////////////////////////////////////////////////////////////
    // The data of a file, or an error message.
    function readFile(url) {
        var text = configFiles.readUrl(url)
        if (text === "")
            return { "error": qsTr("The file could not be read.") }
        var data
        try {
            data = JSON.parse(text)
        } catch (e) {
            return { "error": qsTr("This is not a carat settings file.") }
        }
        if (!data || data.format !== formatName || typeof data.settings !== "object" || data.settings === null)
            return { "error": qsTr("This is not a carat settings file.") }
        if (data.version > formatVersion)
            return { "error": qsTr("The file comes from a newer carat (%1): update carat first.").arg(data.carat || "?") }
        return { "data": data }
    }

    // "1 tab", "3 tabs" (the strings are English, as the rest of the interface).
    function count(n, one, many) {
        return n + " " + (n === 1 ? one : many)
    }

    function tabCount(workspaces) {
        var n = 0
        for (var i = 0; i < workspaces.length; i++)
            n += (workspaces[i].tabs || []).length
        return n
    }

    // The shell of the file, if this computer does not have it.
    function missingShell(data) {
        var shell = data.settings.shellProgram
        var custom = data.settings.useCustomCommand !== undefined ? data.settings.useCustomCommand : appSettings.useCustomCommand
        if (custom || !shell || configFiles.isExecutable(shell))
            return ""
        return shell
    }

    function apply(data, withWorkspaces, withHotkeys, withProfiles) {
        // Color schemes and profiles first: the settings name the active profile.
        if (withProfiles) {
            var schemes = data.colorSchemes || []
            var names = appSettings.availableColorSchemes.slice ? appSettings.availableColorSchemes.slice() : []
            for (var s = 0; s < schemes.length; s++) {
                var name = String(schemes[s].name || "").replace(/[\/\\]/g, "")
                if (!name || typeof schemes[s].text !== "string")
                    continue
                configFiles.writeText(schemesDir + "/" + name + ".colorscheme", schemes[s].text)
                if (names.indexOf(name) < 0)
                    names.push(name)
            }
            names.sort(function(a, b) { return a.toLowerCase().localeCompare(b.toLowerCase()) })
            appSettings.availableColorSchemes = names

            var profiles = data.profiles || []
            for (var p = 0; p < profiles.length; p++) {
                if (!profiles[p].name || typeof profiles[p].profile !== "object")
                    continue
                var json = appSettings.stringify(profiles[p].profile)
                var index = appSettings.getProfileIndexByName(profiles[p].name)
                if (index >= 0 && !appSettings.profilesList.get(index).builtin) {
                    appSettings.profilesList.setProperty(index, "obj_string", json)
                } else {
                    // A built-in profile is never replaced: the imported one gets a name of its own.
                    var profileName = index >= 0 ? appSettings.uniqueProfileName(profiles[p].name) : profiles[p].name
                    appSettings.appendCustomProfile(profileName, json, profiles[p].created || new Date().toISOString())
                }
            }
            appSettings._profilesRevision++
        }

        if (withHotkeys && data.hotkeys) {
            if (data.hotkeys.hotkeys && typeof data.hotkeys.hotkeys === "object")
                appSettings.hotkeys = data.hotkeys.hotkeys
            if (data.hotkeys.profileShortcuts && data.hotkeys.profileShortcuts.length !== undefined)
                appSettings.profileShortcuts = data.hotkeys.profileShortcuts
        }

        // The settings the file has; values of another type (a broken file) are skipped.
        var stored = appSettings.storedSettings
        for (var i = 0; i < stored.length; i++) {
            var key = stored[i]
            if (hotkeySettings.indexOf(key) >= 0 || key === "activeProfileName")
                continue
            var value = data.settings[key]
            if (value !== undefined && typeof value === typeof appSettings[key])
                appSettings[key] = value
        }

        // The active profile, by its name; a look without its profile here becomes one.
        var active = data.settings.activeProfileName
        if (active && appSettings.getProfileIndexByName(active) >= 0) {
            appSettings.activateProfile(active)
        } else if (data.profile && typeof data.profile === "object") {
            var lookName = appSettings.uniqueProfileName(active || qsTr("Imported"))
            appSettings.appendCustomProfile(lookName, appSettings.stringify(data.profile), new Date().toISOString())
            appSettings._profilesRevision++
            appSettings.activateProfile(lookName)
        }

        if (withWorkspaces && data.workspaces && appRoot.window)
            appRoot.window.importWorkspaces(data.workspaces)
    }

    // DIALOGS ////////////////////////////////////////////////////////////////
    Dialog {
        id: exportDialog
        parent: Overlay.overlay
        anchors.centerIn: parent
        modal: true
        title: qsTr("Export settings")
        standardButtons: Dialog.Ok | Dialog.Cancel

        ColumnLayout {
            anchors.fill: parent
            // Enter confirms, Esc cancels (as in the other dialogs of carat).
            Label {
                id: exportQuestion
                focus: true
                Layout.preferredWidth: 380
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                text: qsTr("All settings go to the file. Also:")
                Keys.onReturnPressed: exportDialog.accept()
                Keys.onEnterPressed: exportDialog.accept()
            }
            CheckBox { id: exportWorkspaces; checked: true; text: qsTr("Workspaces and tabs (names, folders)") }
            CheckBox { id: exportHotkeys; checked: true; text: qsTr("Hotkeys") }
            CheckBox { id: exportProfiles; checked: true; text: qsTr("My profiles and color schemes") }
        }

        onOpened: exportQuestion.forceActiveFocus()
        onAccepted: saveFileDialog.open()
    }

    FileDialog {
        id: saveFileDialog
        title: qsTr("Export settings")
        fileMode: FileDialog.SaveFile
        nameFilters: [qsTr("carat settings (*.carat)")]
        defaultSuffix: "carat"
        currentFolder: "file://" + homeDir
        selectedFile: "file://" + homeDir + "/carat-settings.carat"
        onAccepted: {
            var data = transfer.exportData(exportWorkspaces.checked, exportHotkeys.checked, exportProfiles.checked)
            if (!configFiles.writeUrl(selectedFile, JSON.stringify(data, null, 2) + "\n"))
                messageDialog.show(qsTr("The file could not be written."))
        }
    }

    FileDialog {
        id: importFileDialog
        title: qsTr("Import settings")
        fileMode: FileDialog.OpenFile
        nameFilters: [qsTr("carat settings (*.carat)")]
        currentFolder: "file://" + homeDir
        onAccepted: {
            var result = transfer.readFile(selectedFile)
            if (result.error)
                messageDialog.show(result.error)
            else
                importDialog.ask(result.data, String(selectedFile).split("/").pop())
        }
    }

    Dialog {
        id: importDialog
        property var data: null
        property string fileName: ""
        readonly property var workspaces: data && data.workspaces ? data.workspaces : []
        readonly property int profileCount: data && data.profiles ? data.profiles.length : 0
        readonly property int schemeCount: data && data.colorSchemes ? data.colorSchemes.length : 0
        readonly property string missingShell: data ? transfer.missingShell(data) : ""

        function ask(fileData, name) {
            data = fileData
            fileName = decodeURIComponent(name)
            importWorkspaces.checked = true
            importHotkeys.checked = true
            importProfiles.checked = true
            open()
        }

        parent: Overlay.overlay
        anchors.centerIn: parent
        modal: true
        title: qsTr("Import settings")
        standardButtons: Dialog.Ok | Dialog.Cancel

        ColumnLayout {
            anchors.fill: parent
            Label {
                id: importQuestion
                focus: true
                Keys.onReturnPressed: importDialog.accept()
                Keys.onEnterPressed: importDialog.accept()
                Layout.preferredWidth: 420
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                text: qsTr("“%1”, exported by carat %2. All its settings are taken; settings it does not have stay as they are. Also:")
                      .arg(importDialog.fileName).arg(importDialog.data ? importDialog.data.carat || "?" : "")
            }
            CheckBox {
                id: importWorkspaces
                visible: importDialog.workspaces.length > 0
                text: qsTr("Workspaces and tabs: %1, %2 (added next to yours)")
                      .arg(transfer.count(importDialog.workspaces.length, qsTr("workspace"), qsTr("workspaces")))
                      .arg(transfer.count(transfer.tabCount(importDialog.workspaces), qsTr("tab"), qsTr("tabs")))
            }
            CheckBox {
                id: importHotkeys
                visible: !!(importDialog.data && importDialog.data.hotkeys)
                text: qsTr("Hotkeys")
            }
            CheckBox {
                id: importProfiles
                visible: importDialog.profileCount + importDialog.schemeCount > 0
                text: qsTr("My profiles and color schemes: %1, %2 (the same names are replaced)")
                      .arg(transfer.count(importDialog.profileCount, qsTr("profile"), qsTr("profiles")))
                      .arg(transfer.count(importDialog.schemeCount, qsTr("color scheme"), qsTr("color schemes")))
            }
            Label {
                visible: importDialog.missingShell !== ""
                Layout.preferredWidth: 420
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                color: "#d08000"
                text: qsTr("The shell %1 is not installed here: tabs will start %2 instead.")
                      .arg(importDialog.missingShell).arg(shells.systemShell)
            }
        }

        onOpened: importQuestion.forceActiveFocus()
        onAccepted: {
            transfer.apply(data, importWorkspaces.visible && importWorkspaces.checked,
                           importHotkeys.visible && importHotkeys.checked,
                           importProfiles.visible && importProfiles.checked)
            data = null
        }
        onRejected: data = null
    }

    Dialog {
        id: messageDialog
        function show(text) {
            messageText.text = text
            open()
        }
        parent: Overlay.overlay
        anchors.centerIn: parent
        modal: true
        title: qsTr("Settings file")
        standardButtons: Dialog.Ok
        // A width of its own: the text must not make the dialog's width depend on itself.
        ColumnLayout {
            anchors.fill: parent
            Label {
                id: messageText
                Layout.preferredWidth: 360
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
            }
        }
    }
}
