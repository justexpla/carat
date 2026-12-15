import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// Settings of the features that carat adds on top of cool-retro-term.
SettingsPage {
    GroupBox {
        Layout.fillWidth: true
        title: qsTr("Tabs")
        padding: appSettings.defaultMargin

        GridLayout {
            anchors.fill: parent
            columns: 2

            Label {
                text: qsTr("Maximum tab width, characters")
            }
            SpinBox {
                from: 10
                to: 200
                editable: true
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
                value: appSettings.scrollLinesPerWheelStep
                onValueModified: appSettings.scrollLinesPerWheelStep = value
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
                text: qsTr("Find bar (Ctrl+Shift+F)")
            }
            ComboBox {
                Layout.fillWidth: true
                model: [qsTr("At the bottom"), qsTr("At the top, under the tabs")]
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
                text: qsTr("When the pointer rests at the top edge of the screen")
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
        }
    }

    GroupBox {
        Layout.fillWidth: true
        title: qsTr("Tray and taskbar")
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
        }
    }
}
