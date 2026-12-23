import QtQuick

// carat: everything that can have a hotkey, and which hotkey it has. Besides the actions listed here
// these are the profiles, with "profile:<name>" as their id. A sequence belongs to one of them at
// a time: to give a taken one to another, the settings ask first (see HotkeyDialog.qml).
// What the actions do is in TerminalWindow.qml. The defaults are mostly those of Guake.
QtObject {
    id: hotkeyList

    // The ApplicationSettings, which store the changes.
    property var settings

    // On macOS Ctrl is Control, which belongs to the programs in the terminal, and Meta is Command.
    readonly property bool _mac: settings.isMacOS

    // [{ title, actions: [{ id, title, key (the default hotkey) }] }], in the order of the settings.
    readonly property var groups: [
        { "title": qsTr("Window"), "actions": [
            // The only global one (see GlobalShortcut); stored as appSettings.toggleShortcut.
            { "id": "toggle", "title": qsTr("Show / hide the terminal"), "key": settings.defaultToggleShortcut },
            { "id": "fullscreen", "title": qsTr("Fullscreen"), "key": "F11" },
            { "id": "settings", "title": qsTr("Settings"), "key": _mac ? "Meta+," : "" },
            { "id": "quit", "title": qsTr("Quit"), "key": _mac ? "Meta+Q" : "Ctrl+Shift+Q" }
        ].filter((action) => !_mac || action.id !== "fullscreen") }, // not there on macOS
        { "title": qsTr("Terminal"), "actions": [
            { "id": "copy", "title": qsTr("Copy"), "key": _mac ? "Meta+C" : "Ctrl+Shift+C" },
            { "id": "paste", "title": qsTr("Paste"), "key": _mac ? "Meta+V" : "Ctrl+Shift+V" },
            { "id": "find", "title": qsTr("Find"), "key": _mac ? "Meta+F" : "Ctrl+Shift+F" },
            { "id": "zoomIn", "title": qsTr("Zoom in"), "key": _mac ? "Meta++" : "Ctrl++" },
            { "id": "zoomInAlt", "title": qsTr("Zoom in (second hotkey)"), "key": _mac ? "Meta+=" : "Ctrl+=" },
            { "id": "zoomOut", "title": qsTr("Zoom out"), "key": _mac ? "Meta+-" : "Ctrl+-" }
        ] },
        { "title": qsTr("History"), "actions": [
            // Handled by the terminal itself: on the alternate screen (vim, mc...) the program
            // gets these keys (see TerminalItem::scrollKeys).
            { "id": "scrollPageUp", "title": qsTr("Scroll up a page"), "key": "Shift+PgUp" },
            { "id": "scrollPageDown", "title": qsTr("Scroll down a page"), "key": "Shift+PgDown" },
            { "id": "scrollTop", "title": qsTr("Scroll to the top"), "key": "Shift+Home" },
            { "id": "scrollBottom", "title": qsTr("Scroll to the bottom"), "key": "Shift+End" }
        ] },
        { "title": qsTr("Profiles"), "actions": [
            { "id": "nextProfile", "title": qsTr("Next profile"), "key": _mac ? "Meta+Shift+D" : "Ctrl+Shift+D" },
            { "id": "previousProfile", "title": qsTr("Previous profile"), "key": _mac ? "Meta+Shift+A" : "Ctrl+Shift+A" }
        ] },
        { "title": qsTr("Tabs"), "actions": [
            { "id": "newTab", "title": qsTr("New tab"), "key": _mac ? "Meta+T" : "Ctrl+Shift+T" },
            { "id": "newTabHome", "title": qsTr("New tab in the home folder"), "key": "Ctrl+Shift+H" },
            { "id": "closeTab", "title": qsTr("Close tab"), "key": _mac ? "Meta+W" : "Ctrl+Shift+W" },
            { "id": "renameTab", "title": qsTr("Rename tab"), "key": "" },
            { "id": "previousTab", "title": qsTr("Previous tab"), "key": "Ctrl+PgUp" },
            { "id": "previousTabAlt", "title": qsTr("Previous tab (second hotkey)"), "key": "Ctrl+Shift+Tab" },
            { "id": "nextTab", "title": qsTr("Next tab"), "key": "Ctrl+PgDown" },
            { "id": "nextTabAlt", "title": qsTr("Next tab (second hotkey)"), "key": "Ctrl+Tab" },
            { "id": "moveTabLeft", "title": qsTr("Move tab left"), "key": "Ctrl+Shift+PgUp" },
            { "id": "moveTabRight", "title": qsTr("Move tab right"), "key": "Ctrl+Shift+PgDown" }
        ] },
        { "title": qsTr("Go to a tab"), "actions": [1, 2, 3, 4, 5, 6, 7, 8, 9].map((n) => (
            { "id": "tab" + n, "title": qsTr("Tab %1").arg(n), "key": (_mac ? "Meta+" : "Alt+") + n }
        )) },
        { "title": qsTr("Workspaces"), "actions": [
            { "id": "previousWorkspace", "title": qsTr("Previous workspace"), "key": "Ctrl+Alt+PgUp" },
            { "id": "nextWorkspace", "title": qsTr("Next workspace"), "key": "Ctrl+Alt+PgDown" },
            { "id": "newWorkspace", "title": qsTr("New workspace"), "key": "" },
            { "id": "renameWorkspace", "title": qsTr("Rename workspace"), "key": "" },
            { "id": "closeWorkspace", "title": qsTr("Close workspace"), "key": "" }
        ] }
    ]

    readonly property var _actions: {
        var actions = {}
        groups.forEach((group) => group.actions.forEach((action) => actions[action.id] = action))
        return actions
    }

    // The hotkeys in use: { action: sequence }, empty for none.
    readonly property var sequences: {
        var chosen = { "toggle": settings.toggleShortcut }
        for (var id in _actions) {
            if (id !== "toggle" && settings.hotkeys[id] !== undefined)
                chosen[id] = settings.hotkeys[id]
        }
        // A default hotkey gives way to the same one chosen by the user for something else: with
        // two owners, neither would work.
        var taken = settings.profileShortcuts.map((entry) => entry.sequence).concat(Object.values(chosen))
        var all = {}
        for (id in _actions) {
            var key = _actions[id].key
            all[id] = chosen[id] !== undefined ? chosen[id] : (taken.indexOf(key) === -1 ? key : "")
        }
        return all
    }

    function profileId(name) {
        return "profile:" + name
    }

    // The profile an id stands for, or "" if it is an action.
    function _profileName(id) {
        return id.startsWith("profile:") ? id.substring("profile:".length) : ""
    }

    function actionTitle(id) {
        return _actions[id].title
    }

    // In quotes, for a sentence.
    function title(id) {
        var profile = _profileName(id)
        return profile !== "" ? qsTr("Profile “%1”").arg(profile) : "“" + actionTitle(id) + "”"
    }

    function sequenceOf(id) {
        var profile = _profileName(id)
        return profile !== "" ? settings.profileShortcut(profile) : sequences[id]
    }

    function defaultOf(id) {
        return _profileName(id) !== "" ? "" : _actions[id].key
    }

    // What else has this hotkey: an id, or "".
    function otherOwner(id, sequence) {
        if (sequence === "")
            return ""
        for (var action in sequences) {
            if (action !== id && sequences[action] === sequence)
                return action
        }
        for (var i = 0; i < settings.profileShortcuts.length; i++) {
            var owner = profileId(settings.profileShortcuts[i].name)
            if (owner !== id && settings.profileShortcuts[i].sequence === sequence)
                return owner
        }
        return ""
    }

    function _store(id, sequence) {
        if (_profileName(id) !== "") {
            settings.setProfileShortcut(_profileName(id), sequence)
        } else if (id === "toggle") {
            settings.toggleShortcut = sequence
        } else {
            var changed = Object.assign({}, settings.hotkeys)
            if (sequence === _actions[id].key)
                delete changed[id]
            else
                changed[id] = sequence
            settings.hotkeys = changed
        }
    }

    // Gives the hotkey to an action or a profile; whatever else had it is left without one.
    // An empty sequence removes the hotkey.
    function assign(id, sequence) {
        var owner = otherOwner(id, sequence)
        if (owner !== "")
            _store(owner, "")
        _store(id, sequence)
    }

    // Profiles whose hotkey is the default one of an action: resetAll() takes it from them.
    function profilesOnDefaults() {
        var defaults = Object.values(_actions).map((action) => action.key)
        return settings.profileShortcuts.filter((entry) => defaults.indexOf(entry.sequence) !== -1)
                                        .map((entry) => entry.name)
    }

    // All actions back to their default hotkeys. The other profile hotkeys stay.
    function resetAll() {
        profilesOnDefaults().forEach((name) => settings.setProfileShortcut(name, ""))
        settings.toggleShortcut = _actions["toggle"].key
        settings.hotkeys = {}
    }
}
