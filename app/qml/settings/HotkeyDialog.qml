import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Carat

// carat: asks before a hotkey is taken from another action or profile, and before all are reset.
Dialog {
    id: dialog

    property string text: ""
    property string acceptText: ""
    property var acceptAction: null

    function ask(title, text, acceptText, action) {
        dialog.title = title
        dialog.text = text
        dialog.acceptText = acceptText
        acceptAction = action
        open()
    }

    function assign(id, sequence) {
        var hotkeys = appSettings.hotkeyList
        var owner = hotkeys.otherOwner(id, sequence)
        if (owner === "") {
            hotkeys.assign(id, sequence)
            return
        }
        ask(qsTr("Hotkey already in use"),
            qsTr("%1 is the hotkey of: %2.\n\nUse it for %3 instead? %2 will be left without a hotkey.")
                .arg(appRoot.globalShortcut.displayText(sequence)).arg(hotkeys.title(owner)).arg(hotkeys.title(id)),
            qsTr("Reassign"), () => hotkeys.assign(id, sequence))
    }

    function resetAll() {
        var hotkeys = appSettings.hotkeyList
        var profiles = hotkeys.profilesOnDefaults().map((name) => "“" + name + "”").join(", ")
        ask(qsTr("Reset hotkeys"),
            qsTr("Set all hotkeys on this tab back to the defaults?")
                + (profiles !== "" ? "\n\n" + qsTr("These profiles use some of them and will be left without a hotkey: %1.")
                                              .arg(profiles) : ""),
            qsTr("Reset"), () => hotkeys.resetAll())
    }

    parent: Overlay.overlay
    anchors.centerIn: parent
    modal: true

    onOpened: label.forceActiveFocus()
    onAccepted: acceptAction()

    // A width of its own: else the wrapped text makes a binding loop in the style's Dialog.
    ColumnLayout {
        anchors.fill: parent
        Label {
            id: label
            focus: true
            Layout.preferredWidth: 420
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            textFormat: Text.PlainText
            text: dialog.text
            // Enter confirms, Esc cancels. Not while the keys just recorded are still held.
            Keys.onPressed: (event) => {
                if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && !event.isAutoRepeat
                        && !(event.modifiers & ~Qt.KeypadModifier)) {
                    event.accepted = true
                    dialog.accept()
                }
            }
        }
    }

    footer: DialogButtonBox {
        Button {
            text: dialog.acceptText
            DialogButtonBox.buttonRole: DialogButtonBox.AcceptRole
        }
        Button {
            text: qsTr("Cancel")
            DialogButtonBox.buttonRole: DialogButtonBox.RejectRole
        }
    }
}
