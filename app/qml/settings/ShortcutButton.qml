import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Carat

// Shows the hotkey of an action or a profile (see Hotkeys.qml); click it and press keys to change it.
// Esc cancels, Backspace sets the default hotkey back, Ctrl+Backspace removes the hotkey; a right
// click offers the same. While recording, the global hotkey is suspended,
// so that it can be pressed here as well.
Button {
    id: shortcutButton

    property string hotkeyId
    // The window that asks when the hotkey is taken: it has assignHotkey(id, sequence).
    property var dialogOwner: settingsWindow
    readonly property string sequence: appSettings.hotkeyList.sequenceOf(hotkeyId)
    readonly property string defaultSequence: appSettings.hotkeyList.defaultOf(hotkeyId)
    // Profiles have no default hotkey: for them Backspace removes it.
    readonly property bool hasDefault: !hotkeyId.startsWith("profile:")
    // Shown instead of the hotkey, if set.
    property string caption: ""
    property bool recording: false
    // The last key pressed cannot be a hotkey without Ctrl, Alt or Super.
    property bool typingKeyPressed: false

    Layout.minimumWidth: 180
    text: recording ? qsTr("Press a key...") : caption !== "" ? caption : (sequence !== "" ? appRoot.globalShortcut.displayText(sequence) : qsTr("None"))

    function startRecording() {
        typingKeyPressed = false
        recording = true
        forceActiveFocus()
    }

    function openMenu() {
        recording = false
        contextMenu.popup()
    }

    onClicked: startRecording()
    onRecordingChanged: appRoot.recordingShortcut = recording
    onActiveFocusChanged: if (!activeFocus) recording = false
    onHotkeyIdChanged: recording = false
    Component.onDestruction: if (recording) appRoot.recordingShortcut = false

    ToolTip {
        visible: shortcutButton.recording
        // Esc is for the button, not for the tool tip.
        closePolicy: Popup.NoAutoClose
        text: shortcutButton.typingKeyPressed
              ? (appSettings.isMacOS ? qsTr("This key is needed for typing: add Control, Option or Command to it.")
                                     : qsTr("This key is needed for typing: add Ctrl, Alt or Super to it."))
              : (shortcutButton.hasDefault
                 ? qsTr("Press the new hotkey.\nEsc: cancel. Backspace: default hotkey. Ctrl+Backspace: no hotkey.")
                 : qsTr("Press the new hotkey.\nEsc: cancel. Backspace: no hotkey."))
    }

    TapHandler {
        acceptedButtons: Qt.RightButton
        onTapped: shortcutButton.openMenu()
    }

    Menu {
        id: contextMenu
        MenuItem {
            text: qsTr("Default hotkey (%1)").arg(appRoot.globalShortcut.displayText(shortcutButton.defaultSequence) || qsTr("none"))
            visible: shortcutButton.hasDefault
            height: visible ? implicitHeight : 0
            enabled: shortcutButton.sequence !== shortcutButton.defaultSequence
            onTriggered: dialogOwner.assignHotkey(shortcutButton.hotkeyId, shortcutButton.defaultSequence)
        }
        MenuItem {
            text: qsTr("No hotkey")
            enabled: shortcutButton.sequence !== ""
            onTriggered: dialogOwner.assignHotkey(shortcutButton.hotkeyId, "")
        }
    }

    Keys.onPressed: (event) => {
        if (!recording)
            return
        event.accepted = true

        if (event.key === Qt.Key_Escape && event.modifiers === Qt.NoModifier) {
            recording = false
            return
        }
        if (event.key === Qt.Key_Backspace
                && (event.modifiers === Qt.NoModifier || event.modifiers === Qt.ControlModifier)) {
            recording = false
            dialogOwner.assignHotkey(hotkeyId, event.modifiers === Qt.NoModifier ? defaultSequence : "")
            return
        }

        var newSequence = appRoot.globalShortcut.sequenceFromKeyEvent(event.key, event.modifiers,
                                                                      event.nativeScanCode)
        if (newSequence === "")
            return // only modifiers so far: wait for the key itself
        typingKeyPressed = appRoot.globalShortcut.isTypingKey(event.key, event.modifiers)
        if (typingKeyPressed)
            return
        recording = false
        dialogOwner.assignHotkey(hotkeyId, newSequence)
    }
}
