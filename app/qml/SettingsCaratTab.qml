import QtQuick 2.2
import QtQuick.Controls 2.0
import QtQuick.Layouts 1.1

// Settings of the features that carat adds on top of cool-retro-term.
// Scrollable: the settings window has a fixed size and this tab keeps growing.
ScrollView {
    id: scrollView
    clip: true
    contentWidth: availableWidth
    ScrollBar.horizontal.policy: ScrollBar.AlwaysOff

    // Stop at the edges instead of overshooting and bouncing back.
    Component.onCompleted: {
        contentItem.boundsBehavior = Flickable.StopAtBounds
        contentItem.boundsMovement = Flickable.StopAtBounds
    }

    // The default scroll bar is hardly visible: this one uses the text color of the theme,
    // so it stands out on dark and light themes alike, and it stays visible while needed.
    ScrollBar.vertical: ScrollBar {
        id: verticalBar
        parent: scrollView
        x: scrollView.mirrored ? 0 : scrollView.width - width
        y: scrollView.topPadding
        height: scrollView.availableHeight
        policy: size < 1.0 ? ScrollBar.AlwaysOn : ScrollBar.AlwaysOff
        padding: 2

        contentItem: Rectangle {
            implicitWidth: 8
            radius: width / 2
            color: palette.text
            opacity: verticalBar.pressed ? 0.7 : (verticalBar.hovered ? 0.55 : 0.35)
        }
    }

    ColumnLayout {
        // Leave room for the scroll bar, so that it does not cover the groups.
        width: scrollView.availableWidth - (verticalBar.visible ? verticalBar.width + 4 : 0)
        GroupBox {
            Layout.fillWidth: true
            title: qsTr("Hotkey")
            padding: appSettings.defaultMargin

            GridLayout {
                anchors.fill: parent
                columns: 2

                Label {
                    text: qsTr("Show / hide the terminal")
                }
                RowLayout {
                    ShortcutButton {
                        id: toggleShortcutButton
                        sequence: appSettings.toggleShortcut
                        onRecorded: (sequence) => appSettings.toggleShortcut = sequence
                    }
                    Button {
                        text: qsTr("Reset")
                        onClicked: appSettings.toggleShortcut = appSettings.defaultToggleShortcut
                    }
                }

                Label {
                    text: qsTr("Focus profile on / off")
                }
                RowLayout {
                    ShortcutButton {
                        id: focusShortcutButton
                        sequence: appSettings.focusShortcut
                        onRecorded: (sequence) => appSettings.focusShortcut = sequence
                    }
                    Button {
                        text: qsTr("Reset")
                        onClicked: appSettings.focusShortcut = appSettings.defaultFocusShortcut
                    }
                }

                Label {
                    Layout.columnSpan: 2
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                    opacity: 0.7
                    text: toggleShortcutButton.recording || focusShortcutButton.recording
                          ? qsTr("Press the new hotkey. Esc cancels, Backspace removes the hotkey.")
                          : qsTr("Show / hide works in any application; while the terminal has focus, it hides it. "
                                 + "Focus profile on / off works in the terminal window.")
                }
                Label {
                    Layout.columnSpan: 2
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                    visible: appRoot.globalShortcut.errorString !== ""
                    color: "#e05050"
                    text: appRoot.globalShortcut.errorString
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
            title: qsTr("Appearance")
            padding: appSettings.defaultMargin

            ColumnLayout {
                anchors.fill: parent
                RowLayout {
                    Layout.fillWidth: true
                    Label {
                        text: qsTr("Focus profile")
                    }
                    ComboBox {
                        Layout.fillWidth: true
                        model: appSettings.profilesList
                        textRole: "text"
                        currentIndex: appSettings.getProfileIndexByName(appSettings.focusProfileName)
                        onActivated: (index) => appSettings.setFocusProfile(appSettings.profilesList.get(index).text)
                    }
                }
                CheckBox {
                    text: qsTr("Focus profile is on")
                    checked: appSettings.focusMode
                    onToggled: {
                        if (checked !== appSettings.focusMode)
                            appSettings.toggleFocusMode()
                        // A click breaks the binding; keep following the hotkey as well.
                        checked = Qt.binding(() => appSettings.focusMode)
                    }
                }
                Label {
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                    opacity: 0.7
                    text: qsTr("A second profile to switch to with the hotkey, for when you need to focus. "
                               + "\"Plain\" is an ordinary terminal: no CRT effects, standard colors, no "
                               + "transparency. Both profiles keep your changes while you switch back and forth.")
                }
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
}
