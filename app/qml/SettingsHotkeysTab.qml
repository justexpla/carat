import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// carat: hotkeys. For now only the show / hide hotkey can be changed; the others are listed as
// they are, and will become editable here (with a check for conflicts, profile hotkeys included).
SettingsPage {
    GroupBox {
        Layout.fillWidth: true
        title: qsTr("General")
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
                Layout.columnSpan: 2
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                opacity: 0.7
                text: toggleShortcutButton.recording
                      ? qsTr("Press the new hotkey. Esc cancels, Backspace removes the hotkey.")
                      : qsTr("Works in any application; while the terminal has focus, it hides it. "
                             + "Hotkeys of profiles are set on the Profiles tab.")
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

    // The fixed hotkeys, for reference.
    Repeater {
        model: [
            { "title": qsTr("Window"), "keys": [
                [qsTr("Fullscreen"), "F11"],
                [qsTr("Settings"), "—"],
                [qsTr("Quit"), "Ctrl+Shift+Q"] ] },
            { "title": qsTr("Tabs"), "keys": [
                [qsTr("New tab"), "Ctrl+Shift+T"],
                [qsTr("Close tab"), "Ctrl+Shift+W"],
                [qsTr("Go to tab 1…9"), "Alt+1…9"] ] },
            { "title": qsTr("Workspaces"), "keys": [
                [qsTr("Previous workspace"), "Ctrl+Alt+PgUp"],
                [qsTr("Next workspace"), "Ctrl+Alt+PgDown"] ] },
            { "title": qsTr("Terminal"), "keys": [
                [qsTr("Copy"), "Ctrl+Shift+C"],
                [qsTr("Paste"), "Ctrl+Shift+V"],
                [qsTr("Find"), "Ctrl+Shift+F"],
                [qsTr("Zoom in / out"), "Ctrl++ / Ctrl+-"] ] }
        ]
        delegate: GroupBox {
            required property var modelData
            Layout.fillWidth: true
            title: modelData.title
            padding: appSettings.defaultMargin

            GridLayout {
                anchors.fill: parent
                columns: 2
                columnSpacing: 24

                Repeater {
                    model: modelData.keys
                    delegate: Label {
                        required property var modelData
                        required property int index
                        text: modelData[0]
                        Layout.row: index
                        Layout.column: 0
                    }
                }
                Repeater {
                    model: modelData.keys
                    delegate: Label {
                        required property var modelData
                        required property int index
                        text: modelData[1]
                        opacity: 0.7
                        Layout.row: index
                        Layout.column: 1
                        Layout.fillWidth: true
                    }
                }
            }
        }
    }

    Label {
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        opacity: 0.7
        text: qsTr("These hotkeys will become editable here later.")
    }
}
