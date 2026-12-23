import QtQuick
import Carat

// carat: a short message over the terminal that fades away, e.g. the profile after a hotkey.
Rectangle {
    id: notice

    function show(text) {
        label.text = text
        timer.restart()
    }

    width: label.implicitWidth + 32
    height: label.implicitHeight + 16
    radius: 5
    color: "black"
    opacity: timer.running ? 0.7 : 0.0
    visible: opacity > 0

    Behavior on opacity {
        NumberAnimation { duration: 200 }
    }

    Text {
        id: label
        anchors.centerIn: parent
        color: "white"
        // Names of profiles are not to be taken for markup.
        textFormat: Text.PlainText
        font.pixelSize: 16
    }

    Timer {
        id: timer
        interval: 1500
    }
}
