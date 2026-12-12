import QtQuick 2.2
import QtQuick.Controls 2.0
import QtQuick.Layouts 1.1

// Settings of the features that carat adds on top of cool-retro-term.
ColumnLayout {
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

            CheckBox {
                Layout.columnSpan: 2
                text: qsTr("Hide the tab bar when there is only one tab")
                checked: appSettings.hideSingleTabBar
                onToggled: appSettings.hideSingleTabBar = checked
            }
        }
    }

    Item {
        Layout.fillHeight: true
    }
}
