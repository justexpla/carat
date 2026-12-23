import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Carat


// carat: the application settings. On the left the sections, on the right the settings of the
// chosen one.
RowLayout {
    id: generalTab
    spacing: 12

    // A number typed but not confirmed yet counts when the window closes.
    function commitEdits() {
        scrollbackBox.commit()
    }

    // To start the version just installed.
    signal restartRequested()
    readonly property Updater updater: Updater { }

    // The terminal window: it knows the workspaces.
    readonly property var terminalWindow: appRoot.window
    readonly property int workspaceCount: terminalWindow ? terminalWindow.workspaceCount : 1

    readonly property var sections: [
        qsTr("General"), qsTr("Window"), qsTr("Tabs"), qsTr("Workspaces"), qsTr("Notifications"),
        qsTr("Shell"), qsTr("Terminal"), qsTr("Startup"), qsTr("Import & Export"),
        qsTr("About")
    ]

    Frame {
        Layout.preferredWidth: SettingsMetrics.listWidth
        Layout.maximumWidth: SettingsMetrics.listWidth
        Layout.fillHeight: true
        padding: 1

        ListView {
            id: sectionList
            anchors.fill: parent
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: generalTab.sections
            delegate: ItemDelegate {
                required property string modelData
                required property int index
                width: ListView.view.width
                focusPolicy: Qt.NoFocus
                text: modelData.replace("&", "&&") // a single & would underline the next letter
                highlighted: ListView.isCurrentItem
                font.bold: ListView.isCurrentItem
                onClicked: sectionList.currentIndex = index
            }
        }
    }

    StackLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        currentIndex: sectionList.currentIndex

        // GENERAL ////////////////////////////////////////////////////////////
        SettingsPage {
            title: qsTr("General")

            SettingRow {
                label: qsTr("Language")
                SettingsComboBox {
                    // "system" first, then each language by its own name.
                    readonly property var choices: [{ "code": "system",
                            "name": qsTr("System (%1)").arg(translator.nativeName(translator.systemLanguage)) }]
                        .concat(translator.available.map((code) => ({ "code": code, "name": translator.nativeName(code) })))
                    Layout.fillWidth: true
                    textRole: "name"
                    model: choices
                    selected: Math.max(0, choices.findIndex((choice) => choice.code === appSettings.language))
                    onActivated: (index) => appSettings.language = choices[index].code
                }
            }
            SettingCheck {
                text: qsTr("System theme")
                help: qsTr("Colors of the tab bar and dialogs from the desktop theme. "
                           + "The terminal keeps the colors of its profile.")
                checked: appSettings.useSystemTheme
                onToggled: appSettings.useSystemTheme = checked
            }
        }

        // WINDOW /////////////////////////////////////////////////////////////
        SettingsPage {
            title: qsTr("Window")

            SettingRow {
                label: qsTr("Height")
                help: qsTr("Also by dragging the edge of the terminal.")
                Slider {
                    id: heightSlider
                    Layout.fillWidth: true
                    from: 10
                    to: 100
                    stepSize: 1
                    value: appSettings.windowHeightPercent
                    onMoved: appSettings.windowHeightPercent = value
                }
                SizedLabel { text: Math.round(heightSlider.value) + "%" }
            }
            SettingRow {
                label: qsTr("Width")
                Slider {
                    id: widthSlider
                    Layout.fillWidth: true
                    from: 20
                    to: 100
                    stepSize: 1
                    value: appSettings.windowWidthPercent
                    onMoved: appSettings.windowWidthPercent = value
                }
                SizedLabel { text: Math.round(widthSlider.value) + "%" }
            }
            SettingRow {
                label: qsTr("Position")
                SettingsComboBox {
                    Layout.fillWidth: true
                    model: [qsTr("Top"), qsTr("Bottom")]
                    selected: appSettings.windowVerticalPosition === "bottom" ? 1 : 0
                    onActivated: (index) => appSettings.windowVerticalPosition = index === 1 ? "bottom" : "top"
                }
            }
            SettingRow {
                label: qsTr("Alignment")
                enabled: appSettings.windowWidthPercent < 100
                SettingsComboBox {
                    readonly property var alignments: ["left", "center", "right"]
                    Layout.fillWidth: true
                    model: [qsTr("Left"), qsTr("Center"), qsTr("Right")]
                    selected: Math.max(0, alignments.indexOf(appSettings.windowHorizontalAlignment))
                    onActivated: (index) => appSettings.windowHorizontalAlignment = alignments[index]
                }
            }

            SettingsHeading { text: qsTr("Behavior") }
            SettingCheck {
                text: qsTr("Hide on focus loss")
                help: qsTr("When another window takes the focus.")
                checked: appSettings.hideOnFocusLoss
                onToggled: appSettings.hideOnFocusLoss = checked
            }
            SettingCheck {
                indented: true
                enabled: appSettings.hideOnFocusLoss
                text: qsTr("Delay hiding")
                help: qsTr("Don't hide if the focus comes back at once, e.g. when switching desktops.")
                checked: appSettings.hideOnFocusLossDelayed
                onToggled: appSettings.hideOnFocusLossDelayed = checked
            }
            SettingCheck {
                text: appSettings.isMacOS ? qsTr("Show in the Dock") : qsTr("Show in taskbar")
                help: appSettings.isMacOS ? qsTr("The terminal then does not show over fullscreen applications.") : ""
                checked: appSettings.showInTaskbar
                onToggled: appSettings.showInTaskbar = checked
            }
            SettingCheck {
                text: appSettings.isMacOS ? qsTr("Menu bar icon") : qsTr("Tray icon")
                help: appSettings.isMacOS ? "" : appRoot.trayIcon.available
                      ? qsTr("Left click shows or hides the terminal, right click opens the menu.")
                      : qsTr("No system tray found on this desktop.")
                checked: appSettings.showTrayIcon
                onToggled: appSettings.showTrayIcon = checked
            }
        }

        // TABS ///////////////////////////////////////////////////////////////
        SettingsPage {
            title: qsTr("Tabs")

            SettingRow {
                label: qsTr("Tab bar")
                SettingsComboBox {
                    Layout.fillWidth: true
                    model: [qsTr("Top"), qsTr("Bottom")]
                    selected: appSettings.tabBarPosition === "bottom" ? 1 : 0
                    onActivated: (index) => appSettings.tabBarPosition = index === 1 ? "bottom" : "top"
                }
            }
            SettingRow {
                label: qsTr("Max tab width")
                SpinBox {
                    from: 10
                    to: 200
                    editable: true
                    live: true // a typed number counts without Enter
                    value: appSettings.tabMaxWidth
                    onValueModified: appSettings.tabMaxWidth = value
                }
                Label { text: qsTr("characters"); opacity: 0.7 }
                Item { Layout.fillWidth: true }
            }
            SettingRow {
                label: qsTr("New tabs")
                SettingsComboBox {
                    Layout.fillWidth: true
                    model: [qsTr("At the end"), qsTr("After the current tab")]
                    selected: appSettings.newTabPosition === "afterCurrent" ? 1 : 0
                    onActivated: (index) => appSettings.newTabPosition = index === 1 ? "afterCurrent" : "end"
                }
            }
            SettingRow {
                label: qsTr("New tab folder")
                SettingsComboBox {
                    Layout.fillWidth: true
                    model: [qsTr("Of the current tab"), qsTr("Home")]
                    selected: appSettings.newTabDirectory === "home" ? 1 : 0
                    onActivated: (index) => appSettings.newTabDirectory = index === 1 ? "home" : "current"
                }
            }
            SettingRow {
                label: qsTr("Menu button")
                SettingsComboBox {
                    readonly property var positions: ["left", "right", "off"]
                    Layout.fillWidth: true
                    model: [qsTr("Left"), qsTr("Right"), qsTr("Hidden")]
                    selected: Math.max(0, positions.indexOf(appSettings.menuButtonPosition))
                    onActivated: (index) => appSettings.menuButtonPosition = positions[index]
                }
            }
            SettingCheck {
                text: qsTr("Close buttons")
                help: qsTr("Middle click closes a tab too.")
                checked: appSettings.showTabCloseButtons
                onToggled: appSettings.showTabCloseButtons = checked
            }
            SettingCheck {
                text: qsTr("Hide tab bar with one tab")
                checked: appSettings.hideSingleTabBar
                onToggled: appSettings.hideSingleTabBar = checked
            }

            SettingsHeading {
                visible: !appSettings.isMacOS
                text: qsTr("Fullscreen")
            }
            SettingCheck {
                visible: !appSettings.isMacOS
                text: qsTr("Show tab bar on hover")
                help: appSettings.tabBarPosition === "bottom"
                      ? qsTr("When the pointer rests at the bottom edge of the screen.")
                      : qsTr("When the pointer rests at the top edge of the screen.")
                checked: appSettings.fullscreenTabsOnHover
                onToggled: appSettings.fullscreenTabsOnHover = checked
            }
            SettingCheck {
                visible: !appSettings.isMacOS
                text: qsTr("Show tab bar on switch")
                help: qsTr("For a moment, when the tab or the workspace changes.")
                checked: appSettings.fullscreenTabsOnSwitch
                onToggled: appSettings.fullscreenTabsOnSwitch = checked
            }
        }

        // WORKSPACES /////////////////////////////////////////////////////////
        SettingsPage {
            title: qsTr("Workspaces")

            SettingCheck {
                text: qsTr("Workspaces")
                help: qsTr("Separate sets of tabs, e.g. one per project, switched with the button "
                           + "on the tab bar. Right click on a workspace in its list renames or closes it.")
                checked: appSettings.workspacesEnabled
                onToggled: {
                    // Turning off with several workspaces closes all but the current one: ask.
                    if (!checked && generalTab.workspaceCount > 1 && generalTab.terminalWindow) {
                        checked = Qt.binding(() => appSettings.workspacesEnabled)
                        turnOffDialog.tabs = generalTab.terminalWindow.otherWorkspacesTabCount()
                        turnOffDialog.workspaces = generalTab.workspaceCount - 1
                        turnOffDialog.open()
                        return
                    }
                    appSettings.workspacesEnabled = checked
                }
            }
            SettingRow {
                label: qsTr("Button position")
                enabled: appSettings.workspacesEnabled
                SettingsComboBox {
                    Layout.fillWidth: true
                    model: [qsTr("Left of the tabs"), qsTr("Right of the tabs")]
                    selected: appSettings.workspacesButtonPosition === "right" ? 1 : 0
                    onActivated: (index) => appSettings.workspacesButtonPosition = index === 1 ? "right" : "left"
                }
            }
            SettingRow {
                label: qsTr("Button shows")
                enabled: appSettings.workspacesEnabled
                SettingsComboBox {
                    Layout.fillWidth: true
                    model: [qsTr("Icon and name"), qsTr("Icon")]
                    selected: appSettings.workspacesButtonStyle === "icon" ? 1 : 0
                    onActivated: (index) => appSettings.workspacesButtonStyle = index === 1 ? "icon" : "iconName"
                }
            }
        }

        // NOTIFICATIONS //////////////////////////////////////////////////////
        SettingsPage {
            title: qsTr("Notifications")

            SettingCheck {
                text: qsTr("Activity marks")
                help: qsTr("Marks background tabs with new output or a bell.")
                checked: appSettings.tabActivity
                onToggled: appSettings.tabActivity = checked
            }
            SettingCheck {
                text: qsTr("Progress on tabs")
                help: qsTr("Progress reported by programs, e.g. by package managers.")
                checked: appSettings.tabProgress
                onToggled: appSettings.tabProgress = checked
            }
            SettingCheck {
                text: qsTr("Desktop notifications")
                help: qsTr("From programs in tabs out of sight. A click opens the tab.")
                checked: appSettings.desktopNotifications
                onToggled: appSettings.desktopNotifications = checked
            }
            Button {
                enabled: appSettings.desktopNotifications
                text: qsTr("Test notification")
                onClicked: Notifications.show(null, "carat", qsTr("Notifications work"))
            }
        }

        // SHELL //////////////////////////////////////////////////////////////
        SettingsPage {
            id: shellPage
            title: qsTr("Shell")

            // [{ name, path }]: the default first, then the installed shells, then a command of one's own.
            // Looked up whenever the settings open, so that a shell installed meanwhile shows up.
            property var choices: []
            function refresh() {
                var list = [{ "name": qsTr("System default: %1").arg(shells.name(shells.systemShell)), "path": "" }]
                var found = shells.available()
                for (var i = 0; i < found.length; i++)
                    list.push({ "name": found[i].name + "  —  " + found[i].path, "path": found[i].path })
                // A chosen shell that is not found any more stays in the list, marked.
                if (appSettings.shellProgram !== "" && !list.some((c) => c.path === appSettings.shellProgram))
                    list.push({ "name": qsTr("%1 (not found)").arg(appSettings.shellProgram), "path": appSettings.shellProgram })
                list.push({ "name": qsTr("Custom command..."), "path": null })
                choices = list
            }
            Component.onCompleted: refresh()
            Connections {
                target: settings_window
                function onVisibleChanged() { if (settings_window.visible) shellPage.refresh() }
            }
            Connections {
                target: translator
                function onLanguageChanged() { shellPage.refresh() }
            }

            SettingRow {
                label: qsTr("Shell")
                SettingsComboBox {
                    Layout.fillWidth: true
                    textRole: "name"
                    model: shellPage.choices
                    selected: {
                        var choices = shellPage.choices
                        for (var i = 0; i < choices.length; i++) {
                            if (appSettings.useCustomCommand ? choices[i].path === null
                                                             : choices[i].path === appSettings.shellProgram)
                                return i
                        }
                        return 0
                    }
                    onActivated: (index) => {
                        var path = shellPage.choices[index].path
                        appSettings.useCustomCommand = path === null
                        if (path !== null)
                            appSettings.shellProgram = path
                    }
                }
            }
            SettingRow {
                label: qsTr("Command")
                visible: appSettings.useCustomCommand
                TextField {
                    Layout.fillWidth: true
                    placeholderText: qsTr("e.g. tmux new -A -s main")
                    text: appSettings.customCommand
                    onTextEdited: appSettings.customCommand = text
                }
            }
            SettingCheck {
                visible: !appSettings.useCustomCommand && !appSettings.isMacOS // there it always is one
                text: qsTr("Login shell")
                help: qsTr("Reads ~/.profile and the other login files.")
                checked: appSettings.loginShell
                onToggled: appSettings.loginShell = checked
            }
        }

        // TERMINAL ///////////////////////////////////////////////////////////
        SettingsPage {
            title: qsTr("Terminal")

            SettingRow {
                label: qsTr("Scrollback")
                help: qsTr("Kept in memory for every tab. A few thousand lines take a few MB.")
                SpinBox {
                    id: scrollbackBox
                    from: 100
                    to: 100000
                    stepSize: 1000
                    editable: true
                    value: appSettings.scrollbackLines
                    onValueModified: appSettings.scrollbackLines = value
                    // Not live: while "1500" is typed, "150" would cut the history of every tab.
                    // A typed number counts on Enter, on leaving the field and on closing the window.
                    function commit() {
                        var typed = valueFromText(contentItem.text, locale)
                        if (!isNaN(typed) && typed >= from && typed <= to)
                            appSettings.scrollbackLines = typed
                    }
                    Connections {
                        target: scrollbackBox.contentItem
                        function onActiveFocusChanged() {
                            if (!scrollbackBox.contentItem.activeFocus)
                                scrollbackBox.commit()
                        }
                    }
                }
                Label { text: qsTr("lines"); opacity: 0.7 }
                Item { Layout.fillWidth: true }
            }
            SettingRow {
                label: qsTr("Scroll speed")
                help: qsTr("Lines per mouse wheel step.")
                SpinBox {
                    from: 1
                    to: 20
                    editable: true
                    live: true // a typed number counts without Enter
                    value: appSettings.scrollLinesPerWheelStep
                    onValueModified: appSettings.scrollLinesPerWheelStep = value
                }
                Label { text: qsTr("lines"); opacity: 0.7 }
                Item { Layout.fillWidth: true }
            }
            SettingRow {
                label: qsTr("Scroll bar")
                help: qsTr("Auto: while scrolling or under the pointer.")
                SettingsComboBox {
                    readonly property var modes: ["auto", "always", "off"]
                    Layout.fillWidth: true
                    model: [qsTr("Auto"), qsTr("Always"), qsTr("Hidden")]
                    selected: Math.max(0, modes.indexOf(appSettings.scrollbarMode))
                    onActivated: (index) => appSettings.scrollbarMode = modes[index]
                }
            }
            SettingRow {
                label: qsTr("Find bar")
                SettingsComboBox {
                    Layout.fillWidth: true
                    model: [qsTr("Bottom"), qsTr("Top")]
                    selected: appSettings.findBarPosition === "top" ? 1 : 0
                    onActivated: (index) => appSettings.findBarPosition = index === 1 ? "top" : "bottom"
                }
            }
            SettingCheck {
                visible: appSettings.isMacOS
                text: qsTr("Option as Alt")
                help: qsTr("For keys such as Alt+B. Off: Option types special characters.")
                checked: appSettings.optionAsAlt
                onToggled: appSettings.optionAsAlt = checked
            }
            SettingCheck {
                text: qsTr("Compress idle history")
                help: qsTr("Compresses the history of idle tabs to save memory.")
                checked: appSettings.compressHistory
                onToggled: appSettings.compressHistory = checked
            }
            SettingCheck {
                text: qsTr("Built-in box drawing")
                help: qsTr("Draws lines and blocks (mc, htop) without gaps. Off: as the font draws them.")
                checked: appSettings.drawBoxCharacters
                onToggled: appSettings.drawBoxCharacters = checked
            }
            SettingCheck {
                text: qsTr("Confirm multi-line paste")
                help: qsTr("Text with line breaks would run at once.")
                checked: appSettings.confirmUnsafePaste
                onToggled: appSettings.confirmUnsafePaste = checked
            }
        }

        // STARTUP ////////////////////////////////////////////////////////////
        SettingsPage {
            title: qsTr("Startup")

            SettingCheck {
                visible: appRoot.autostart.supported
                text: qsTr("Start on login")
                help: qsTr("Starts hidden; the hotkey shows it.")
                checked: appRoot.autostart.enabled
                onToggled: {
                    appRoot.autostart.enabled = checked
                    // Show what really happened, e.g. if the file could not be written.
                    checked = Qt.binding(() => appRoot.autostart.enabled)
                }
            }
            Label {
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                visible: appRoot.autostart.errorString !== ""
                color: "#e05050"
                text: appRoot.autostart.errorString
            }
            SettingCheck {
                text: qsTr("Restore tabs")
                help: qsTr("Names, folders and order. Programs in the tabs are not restarted.")
                checked: appSettings.saveSession
                onToggled: appSettings.saveSession = checked
            }
            SettingCheck {
                indented: true
                enabled: appSettings.saveSession
                text: qsTr("Keep history")
                help: qsTr("The text of the tabs too. Kept in ~/.local/state/carat, readable only by you.")
                checked: appSettings.restoreTabContents
                onToggled: appSettings.restoreTabContents = checked
            }
        }

        // IMPORT & EXPORT ////////////////////////////////////////////////////
        SettingsPage {
            title: qsTr("Import & Export")

            Label {
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                text: qsTr("Settings, hotkeys, profiles and workspaces in one file.")
            }
            RowLayout {
                Button {
                    text: qsTr("Export...")
                    onClicked: settingsTransfer.openExport()
                }
                Button {
                    text: qsTr("Import...")
                    onClicked: settingsTransfer.openImport()
                }
            }
        }

        // ABOUT //////////////////////////////////////////////////////////////
        SettingsPage {
            title: qsTr("About")

            Label { text: qsTr("Version %1").arg(appVersion) }
            Button {
                visible: updater.state <= Updater.UpToDate
                enabled: updater.state !== Updater.Checking
                text: updater.state === Updater.Checking ? qsTr("Checking...") : qsTr("Check for updates")
                onClicked: updater.check()
            }
            Label {
                visible: text !== ""
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                text: {
                    switch (updater.state) {
                    case Updater.UpToDate: return qsTr("No updates")
                    case Updater.Available: return qsTr("Version %1 is available").arg(updater.latestVersion)
                    case Updater.Downloading: return qsTr("Downloading %1...").arg(updater.latestVersion)
                    case Updater.Installing: return qsTr("Installing %1...").arg(updater.latestVersion)
                    case Updater.Installed: return qsTr("Version %1 is installed").arg(updater.latestVersion)
                    }
                    return ""
                }
            }
            Button {
                visible: updater.state === Updater.Available
                text: updater.canInstall ? qsTr("Update") : qsTr("Download")
                onClicked: {
                    if (updater.canInstall)
                        updater.install()
                    else
                        Qt.openUrlExternally(updater.releasePage)
                }
            }
            RowLayout {
                visible: updater.state === Updater.Downloading
                spacing: 8
                ProgressBar {
                    Layout.preferredWidth: 240
                    value: updater.progress
                }
                SizedLabel { text: Math.round(updater.progress * 100) + "%" }
                Button {
                    text: qsTr("Cancel")
                    onClicked: updater.cancelDownload()
                }
            }
            RowLayout {
                visible: updater.state === Updater.Installed
                spacing: 8
                Button {
                    text: qsTr("Restart")
                    onClicked: generalTab.restartRequested()
                }
                HelpMark { help: qsTr("Programs running in the tabs will be closed.") }
            }
            Label {
                visible: text !== ""
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                text: updater.errorString
            }
        }
    }

    SettingsTransfer {
        id: settingsTransfer
    }

    Dialog {
        id: turnOffDialog
        property int tabs: 0
        property int workspaces: 0

        parent: Overlay.overlay
        anchors.centerIn: parent
        modal: true
        title: qsTr("Turn off workspaces")
        standardButtons: Dialog.Ok | Dialog.Cancel
        // Laid out like the rename dialog: with a width of its own, the text does not make the
        // dialog's width depend on itself (a binding loop in the style's Dialog).
        ColumnLayout {
            anchors.fill: parent
            Label {
                Layout.preferredWidth: 420
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                // %1: "3 tabs", %2: "in 2 other workspaces".
                text: qsTr("Only the current workspace stays. %1 %2 will be closed. Continue?")
                      .arg(qsTr("%n tab(s)", "", turnOffDialog.tabs))
                      .arg(qsTr("in %n other workspace(s)", "", turnOffDialog.workspaces))
            }
        }

        onAccepted: {
            if (generalTab.terminalWindow)
                generalTab.terminalWindow.closeOtherWorkspaces()
            appSettings.workspacesEnabled = false
        }
    }
}
