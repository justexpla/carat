import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// carat: the hotkeys of all actions (see Hotkeys.qml); those of profiles are on the Profiles tab.
SettingsPage {
    RowLayout {
        Layout.fillWidth: true
        Label {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            opacity: 0.7
            text: qsTr("Click a hotkey to change it, right click for the default or none. "
                       + "Hotkeys of profiles are set on the Profiles tab.")
        }
        Button {
            text: qsTr("Reset all...")
            onClicked: hotkeyDialog.resetAll()
        }
    }

    Repeater {
        model: appSettings.hotkeyList.groups
        delegate: GroupBox {
            id: group
            required property var modelData
            Layout.fillWidth: true
            title: modelData.title
            padding: appSettings.defaultMargin

            ColumnLayout {
                anchors.fill: parent

                Repeater {
                    model: group.modelData.actions
                    delegate: ColumnLayout {
                        id: row
                        required property var modelData
                        readonly property bool isToggle: modelData.id === "toggle"
                        Layout.fillWidth: true

                        RowLayout {
                            Layout.fillWidth: true
                            Label {
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                text: row.modelData.title
                            }
                            ShortcutButton {
                                hotkeyId: row.modelData.id
                            }
                        }
                        Label {
                            Layout.fillWidth: true
                            wrapMode: Text.WordWrap
                            visible: row.isToggle
                            opacity: 0.7
                            text: qsTr("Works in any application; while the terminal has focus, it hides it.")
                        }
                        Label {
                            Layout.fillWidth: true
                            wrapMode: Text.WordWrap
                            visible: row.isToggle && appRoot.globalShortcut.errorString !== ""
                            color: "#e05050"
                            text: appRoot.globalShortcut.errorString
                        }
                    }
                }
            }
        }
    }
}
