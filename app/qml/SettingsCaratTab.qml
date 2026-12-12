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
                    Button {
                        id: shortcutButton
                        property bool recording: false

                        Layout.minimumWidth: 180
                        text: recording ? qsTr("Press a key...")
                                        : (appSettings.toggleShortcut !== "" ? appSettings.toggleShortcut : qsTr("None"))
                        onClicked: {
                            recording = true
                            forceActiveFocus()
                        }
                        onRecordingChanged: appRoot.recordingShortcut = recording
                        onActiveFocusChanged: if (!activeFocus) recording = false
                        Component.onDestruction: if (recording) appRoot.recordingShortcut = false

                        Keys.onPressed: (event) => {
                            if (!recording)
                                return
                            event.accepted = true

                            if (event.modifiers === Qt.NoModifier) {
                                if (event.key === Qt.Key_Escape) {
                                    recording = false
                                    return
                                }
                                if (event.key === Qt.Key_Backspace) {
                                    appSettings.toggleShortcut = ""
                                    recording = false
                                    return
                                }
                            }

                            var sequence = appRoot.globalShortcut.sequenceFromKeyEvent(event.key, event.modifiers)
                            if (sequence === "")
                                return // only modifiers so far: wait for the key itself
                            appSettings.toggleShortcut = sequence
                            recording = false
                        }
                    }
                    Button {
                        text: qsTr("Reset")
                        onClicked: appSettings.toggleShortcut = appSettings.defaultToggleShortcut
                    }
                }

                Label {
                    Layout.columnSpan: 2
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                    opacity: 0.7
                    text: shortcutButton.recording
                          ? qsTr("Press the new hotkey. Esc cancels, Backspace removes the hotkey.")
                          : qsTr("Works in any application. While the terminal has focus, the hotkey hides it.")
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
