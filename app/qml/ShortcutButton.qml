import QtQuick 2.2
import QtQuick.Controls 2.0
import QtQuick.Layouts 1.1

// Shows a key sequence; click it and press keys to record a new one.
// Esc cancels, Backspace clears. While recording, the global hotkey is suspended,
// so that it can be pressed here as well.
Button {
    id: shortcutButton

    property string sequence: ""
    property bool recording: false
    signal recorded(string sequence)

    Layout.minimumWidth: 180
    text: recording ? qsTr("Press a key...") : (sequence !== "" ? sequence : qsTr("None"))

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
                recording = false
                recorded("")
                return
            }
        }

        var newSequence = appRoot.globalShortcut.sequenceFromKeyEvent(event.key, event.modifiers)
        if (newSequence === "")
            return // only modifiers so far: wait for the key itself
        recording = false
        recorded(newSequence)
    }
}
