import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

import "Components"

// Settings of the features that carat adds on top of cool-retro-term.
SettingsPage {
    // A number typed but not confirmed yet counts when the window closes.
    function commitEdits() {
        scrollbackBox.commit()
    }

    GroupBox {
        Layout.fillWidth: true
        title: qsTr("Window")
        padding: appSettings.defaultMargin

        GridLayout {
            anchors.fill: parent
            columns: 2

            Label {
                text: qsTr("Height")
            }
            RowLayout {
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

            Label {
                text: qsTr("Width")
            }
            RowLayout {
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

            Label {
                text: qsTr("Position")
            }
            ComboBox {
                Layout.fillWidth: true
                model: [qsTr("At the top of the screen"), qsTr("At the bottom of the screen")]
                currentIndex: appSettings.windowVerticalPosition === "bottom" ? 1 : 0
                onActivated: (index) => appSettings.windowVerticalPosition = index === 1 ? "bottom" : "top"
            }

            Label {
                text: qsTr("Alignment")
                enabled: appSettings.windowWidthPercent < 100
            }
            ComboBox {
                readonly property var alignments: ["left", "center", "right"]
                Layout.fillWidth: true
                enabled: appSettings.windowWidthPercent < 100
                model: [qsTr("Left"), qsTr("Center"), qsTr("Right")]
                currentIndex: Math.max(0, alignments.indexOf(appSettings.windowHorizontalAlignment))
                onActivated: (index) => appSettings.windowHorizontalAlignment = alignments[index]
            }

            Label {
                Layout.columnSpan: 2
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                opacity: 0.7
                text: appSettings.windowVerticalPosition === "bottom"
                      ? qsTr("The height can also be changed by dragging the top edge of the terminal.")
                      : qsTr("The height can also be changed by dragging the bottom edge of the terminal.")
            }

            CheckBox {
                Layout.columnSpan: 2
                text: qsTr("Hide the terminal when another application takes the focus")
                checked: appSettings.hideOnFocusLoss
                onToggled: appSettings.hideOnFocusLoss = checked
            }
            CheckBox {
                Layout.columnSpan: 2
                Layout.leftMargin: 24
                enabled: appSettings.hideOnFocusLoss
                text: qsTr("After a moment, and not if the focus comes back at once (switching desktops)")
                checked: appSettings.hideOnFocusLossDelayed
                onToggled: appSettings.hideOnFocusLossDelayed = checked
            }
        }
    }

    GroupBox {
        id: shellGroup
        Layout.fillWidth: true
        title: qsTr("Shell")
        padding: appSettings.defaultMargin

        // [{ name, path }]: the default first, then the installed shells, then a command of one's own.
        // Looked up whenever the settings open, so that a shell installed meanwhile shows up.
        property var choices: []
        function refresh() {
            var list = [{ "name": qsTr("System default: %1 ($SHELL)").arg(shells.name(shells.systemShell)), "path": "" }]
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
            function onVisibleChanged() { if (settings_window.visible) shellGroup.refresh() }
        }

        GridLayout {
            anchors.fill: parent
            columns: 2

            Label {
                text: qsTr("Shell")
            }
            ComboBox {
                id: shellBox
                Layout.fillWidth: true
                textRole: "name"
                model: shellGroup.choices
                currentIndex: {
                    var choices = shellGroup.choices
                    for (var i = 0; i < choices.length; i++) {
                        if (appSettings.useCustomCommand ? choices[i].path === null
                                                         : choices[i].path === appSettings.shellProgram)
                            return i
                    }
                    return 0
                }
                onActivated: (index) => {
                    var path = shellGroup.choices[index].path
                    appSettings.useCustomCommand = path === null
                    if (path !== null)
                        appSettings.shellProgram = path
                }
            }

            Label {
                text: qsTr("Command")
                visible: appSettings.useCustomCommand
            }
            TextField {
                id: customCommandField
                Layout.fillWidth: true
                visible: appSettings.useCustomCommand
                placeholderText: qsTr("e.g. tmux new -A -s main")
                text: appSettings.customCommand
                onTextEdited: appSettings.customCommand = text
            }

            CheckBox {
                Layout.columnSpan: 2
                visible: !appSettings.useCustomCommand
                text: qsTr("Run as a login shell (reads the login profile files, e.g. ~/.profile)")
                checked: appSettings.loginShell
                onToggled: appSettings.loginShell = checked
            }

            CheckBox {
                Layout.columnSpan: 2
                text: qsTr("Ask before pasting text that would run at once (line breaks)")
                checked: appSettings.confirmUnsafePaste
                onToggled: appSettings.confirmUnsafePaste = checked
            }

            Label {
                Layout.columnSpan: 2
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                opacity: 0.7
            }
        }
    }

    GroupBox {
        Layout.fillWidth: true
        title: qsTr("Tabs")
        padding: appSettings.defaultMargin

        GridLayout {
            anchors.fill: parent
            columns: 2

            Label {
                text: qsTr("Tab bar")
            }
            ComboBox {
                Layout.fillWidth: true
                model: [qsTr("Above the terminal"), qsTr("Below the terminal")]
                currentIndex: appSettings.tabBarPosition === "bottom" ? 1 : 0
                onActivated: (index) => appSettings.tabBarPosition = index === 1 ? "bottom" : "top"
            }

            Label {
                text: qsTr("Maximum tab width, characters")
            }
            SpinBox {
                from: 10
                to: 200
                editable: true
                live: true // a typed number counts without Enter
                value: appSettings.tabMaxWidth
                onValueModified: appSettings.tabMaxWidth = value
            }

            Label {
                text: qsTr("Lines per mouse wheel step")
            }
            SpinBox {
                from: 1
                to: 20
                editable: true
                live: true // a typed number counts without Enter
                value: appSettings.scrollLinesPerWheelStep
                onValueModified: appSettings.scrollLinesPerWheelStep = value
            }

            Label {
                text: qsTr("Scrollback lines")
            }
            RowLayout {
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
                Label {
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                    opacity: 0.7
                    text: qsTr("Kept in memory for every tab: a few thousand lines take a few MB.")
                }
            }

            Item { implicitWidth: 1; implicitHeight: 1 }
            CheckBox {
                text: qsTr("Compress the history while the tab is idle (less memory)")
                checked: appSettings.compressHistory
                onToggled: appSettings.compressHistory = checked
            }

            Label {
                text: qsTr("Scroll bar")
            }
            ComboBox {
                readonly property var modes: ["auto", "always", "off"]
                Layout.fillWidth: true
                model: [qsTr("Shown while scrolling or under the pointer"), qsTr("Always shown"), qsTr("Hidden")]
                currentIndex: Math.max(0, modes.indexOf(appSettings.scrollbarMode))
                onActivated: (index) => appSettings.scrollbarMode = modes[index]
            }

            Label {
                text: qsTr("Open new tabs")
            }
            ComboBox {
                Layout.fillWidth: true
                model: [qsTr("At the end"), qsTr("After the current tab")]
                currentIndex: appSettings.newTabPosition === "afterCurrent" ? 1 : 0
                onActivated: (index) => appSettings.newTabPosition = index === 1 ? "afterCurrent" : "end"
            }

            Label {
                text: qsTr("New tab folder")
            }
            ComboBox {
                Layout.fillWidth: true
                model: [qsTr("Same as the current tab"), qsTr("Home folder")]
                currentIndex: appSettings.newTabDirectory === "home" ? 1 : 0
                onActivated: (index) => appSettings.newTabDirectory = index === 1 ? "home" : "current"
            }

            Label {
                text: appSettings.hotkeyList.sequences.find !== ""
                      ? qsTr("Find bar (%1)").arg(appSettings.hotkeyList.sequences.find) : qsTr("Find bar")
            }
            ComboBox {
                Layout.fillWidth: true
                model: appSettings.tabBarPosition === "bottom"
                       ? [qsTr("At the bottom, above the tabs"), qsTr("At the top")]
                       : [qsTr("At the bottom"), qsTr("At the top, under the tabs")]
                currentIndex: appSettings.findBarPosition === "top" ? 1 : 0
                onActivated: (index) => appSettings.findBarPosition = index === 1 ? "top" : "bottom"
            }

            Label {
                text: qsTr("Menu button")
            }
            ComboBox {
                readonly property var positions: ["left", "right", "off"]
                Layout.fillWidth: true
                model: [qsTr("At the left edge of the tab bar"), qsTr("At the right edge of the tab bar"), qsTr("Hidden")]
                currentIndex: Math.max(0, positions.indexOf(appSettings.menuButtonPosition))
                onActivated: (index) => appSettings.menuButtonPosition = positions[index]
            }

            CheckBox {
                Layout.columnSpan: 2
                text: qsTr("Close buttons on tabs (and closing with the middle mouse button)")
                checked: appSettings.showTabCloseButtons
                onToggled: appSettings.showTabCloseButtons = checked
            }

            CheckBox {
                Layout.columnSpan: 2
                text: qsTr("Progress of programs on their tabs")
                checked: appSettings.tabProgress
                onToggled: appSettings.tabProgress = checked
            }

            CheckBox {
                Layout.columnSpan: 2
                text: qsTr("Mark background tabs with new output or a bell")
                checked: appSettings.tabActivity
                onToggled: appSettings.tabActivity = checked
            }

            CheckBox {
                Layout.columnSpan: 2
                text: qsTr("Hide the tab bar when there is only one tab")
                checked: appSettings.hideSingleTabBar
                onToggled: appSettings.hideSingleTabBar = checked
            }
        }
    }

    GroupBox {
        Layout.fillWidth: true
        title: qsTr("Fullscreen")
        padding: appSettings.defaultMargin

        ColumnLayout {
            anchors.fill: parent
            Label {
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                opacity: 0.7
                text: qsTr("In fullscreen the tab bar is hidden. It can slide out over the terminal, without moving it:")
            }
            CheckBox {
                text: appSettings.tabBarPosition === "bottom"
                      ? qsTr("When the pointer rests at the bottom edge of the screen")
                      : qsTr("When the pointer rests at the top edge of the screen")
                checked: appSettings.fullscreenTabsOnHover
                onToggled: appSettings.fullscreenTabsOnHover = checked
            }
            CheckBox {
                text: qsTr("For a moment when the tab or the workspace changes")
                checked: appSettings.fullscreenTabsOnSwitch
                onToggled: appSettings.fullscreenTabsOnSwitch = checked
            }
        }
    }

    GroupBox {
        Layout.fillWidth: true
        title: qsTr("Appearance")
        padding: appSettings.defaultMargin

        ColumnLayout {
            anchors.fill: parent
            CheckBox {
                text: qsTr("Use system theme")
                checked: appSettings.useSystemTheme
                onToggled: appSettings.useSystemTheme = checked
            }
            Label {
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                opacity: 0.7
                text: qsTr("Colors of the tab bar and of these windows. The terminal screen keeps the colors of its profile.")
            }
            CheckBox {
                text: qsTr("Draw box and block characters (joined lines in mc, htop)")
                checked: appSettings.drawBoxCharacters
                onToggled: appSettings.drawBoxCharacters = checked
            }
            Label {
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                opacity: 0.7
                text: qsTr("Off: as the font draws them.")
            }
        }
    }

    GroupBox {
        Layout.fillWidth: true
        title: qsTr("Tray, taskbar and notifications")
        padding: appSettings.defaultMargin

        ColumnLayout {
            anchors.fill: parent
            CheckBox {
                text: qsTr("Show an icon in the system tray")
                checked: appSettings.showTrayIcon
                onToggled: appSettings.showTrayIcon = checked
            }
            Label {
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                opacity: 0.7
                text: appRoot.trayIcon.available
                      ? qsTr("Left click shows or hides the terminal, right click opens a menu.")
                      : qsTr("No system tray was found on this desktop.")
            }
            CheckBox {
                text: qsTr("Show the terminal in the taskbar")
                checked: appSettings.showInTaskbar
                onToggled: appSettings.showInTaskbar = checked
            }
            Label {
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                opacity: 0.7
                text: qsTr("Off: the terminal is not shown in the taskbar, like Guake.")
            }
            CheckBox {
                text: qsTr("Notifications from programs")
                checked: appSettings.desktopNotifications
                onToggled: appSettings.desktopNotifications = checked
            }
            Label {
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                opacity: 0.7
                text: qsTr("For tabs out of sight; a click opens the tab.")
            }
        }
    }

    GroupBox {
        Layout.fillWidth: true
        title: qsTr("Startup")
        padding: appSettings.defaultMargin
        visible: appRoot.autostart.supported

        ColumnLayout {
            anchors.fill: parent
            CheckBox {
                text: qsTr("Start on login")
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
                opacity: 0.7
                text: qsTr("carat starts in the background and shows up with the hotkey, like Guake.")
            }
            Label {
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                visible: appRoot.autostart.errorString !== ""
                color: "#e05050"
                text: appRoot.autostart.errorString
            }
        }
    }

    GroupBox {
        Layout.fillWidth: true
        title: qsTr("Session")
        padding: appSettings.defaultMargin

        ColumnLayout {
            anchors.fill: parent
            CheckBox {
                text: qsTr("Restore tabs on startup")
                checked: appSettings.saveSession
                onToggled: appSettings.saveSession = checked
            }
            Label {
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                opacity: 0.7
                text: qsTr("Tab names, folders and order are restored; programs running in the tabs are not.")
            }
            CheckBox {
                enabled: appSettings.saveSession
                text: qsTr("Also the text in the tabs")
                checked: appSettings.restoreTabContents
                onToggled: appSettings.restoreTabContents = checked
            }
            Label {
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                opacity: 0.7
                text: qsTr("Kept in ~/.local/state/carat, readable only by you.")
            }
        }
    }

    GroupBox {
        Layout.fillWidth: true
        title: qsTr("Settings file")
        padding: appSettings.defaultMargin

        ColumnLayout {
            anchors.fill: parent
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
            Label {
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                opacity: 0.7
                text: qsTr("To take the settings to another computer.")
            }
        }
    }

    SettingsTransfer {
        id: settingsTransfer
    }
}
