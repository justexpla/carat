import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// carat: workspaces, named sets of tabs (like in Vivaldi). Here only whether they are on and how
// the button looks; the workspaces themselves are made, renamed, sorted and closed from the
// button in the tab bar.
SettingsPage {
    // The terminal window: it knows the workspaces.
    readonly property var terminalWindow: appRoot.windowsModel.count > 0 ? appRoot.windowsModel.get(0).window : null
    readonly property int workspaceCount: terminalWindow ? terminalWindow.workspaceCount : 1

    GroupBox {
        Layout.fillWidth: true
        title: qsTr("Workspaces")
        padding: appSettings.defaultMargin

        GridLayout {
            anchors.fill: parent
            columns: 2

            CheckBox {
                id: enableBox
                Layout.columnSpan: 2
                text: qsTr("Enable workspaces")
                checked: appSettings.workspacesEnabled
                onToggled: {
                    // Turning off with several workspaces closes all but the current one: ask.
                    if (!checked && workspaceCount > 1 && terminalWindow) {
                        checked = Qt.binding(() => appSettings.workspacesEnabled)
                        turnOffDialog.tabs = terminalWindow.otherWorkspacesTabCount()
                        turnOffDialog.workspaces = workspaceCount - 1
                        turnOffDialog.open()
                        return
                    }
                    appSettings.workspacesEnabled = checked
                }
            }
            Label {
                Layout.columnSpan: 2
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                opacity: 0.7
                text: qsTr("Named sets of tabs, switched from a button in the tab bar: one for work, one for a "
                      + "pet project... Tabs of all workspaces keep running in the background.")
            }

            Label {
                text: qsTr("Button position")
                enabled: appSettings.workspacesEnabled
            }
            ComboBox {
                Layout.fillWidth: true
                enabled: appSettings.workspacesEnabled
                model: [qsTr("Left of the tabs"), qsTr("Right of the tabs")]
                currentIndex: appSettings.workspacesButtonPosition === "right" ? 1 : 0
                onActivated: (index) => appSettings.workspacesButtonPosition = index === 1 ? "right" : "left"
            }

            Label {
                text: qsTr("Button shows")
                enabled: appSettings.workspacesEnabled
            }
            ComboBox {
                Layout.fillWidth: true
                enabled: appSettings.workspacesEnabled
                model: [qsTr("Icon and name of the workspace"), qsTr("Icon only")]
                currentIndex: appSettings.workspacesButtonStyle === "icon" ? 1 : 0
                onActivated: (index) => appSettings.workspacesButtonStyle = index === 1 ? "icon" : "iconName"
            }

            Label {
                Layout.columnSpan: 2
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                opacity: 0.7
                enabled: appSettings.workspacesEnabled
                text: qsTr("In the list of workspaces: a click switches, the handle on the right drags, "
                           + "the right mouse button renames or closes a workspace.")
            }
        }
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
                text: qsTr("Only the current workspace stays. %1 in %2 will be closed. Continue?")
                      .arg(turnOffDialog.tabs === 1 ? qsTr("1 tab") : qsTr("%1 tabs").arg(turnOffDialog.tabs))
                      .arg(turnOffDialog.workspaces === 1 ? qsTr("1 other workspace")
                                                          : qsTr("%1 other workspaces").arg(turnOffDialog.workspaces))
            }
        }

        onAccepted: {
            if (terminalWindow)
                terminalWindow.closeOtherWorkspaces()
            appSettings.workspacesEnabled = false
        }
    }
}
