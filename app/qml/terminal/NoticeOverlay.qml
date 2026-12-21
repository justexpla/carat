import QtQuick
import Carat

// carat: a short message over the terminal that fades away, e.g. the profile after a hotkey.
Rectangle {
    id: notice
    // Plain by default: names of profiles are not to be taken for markup.
    property alias textFormat: label.textFormat

    // duration: in ms, for messages that take longer to read.
    function show(text, duration) {
        label.text = text
        timer.interval = duration || 1500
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
        textFormat: Text.PlainText
        font.pixelSize: 16
        lineHeight: lineCount > 1 ? 1.3 : 1
    }

    Timer {
        id: timer
    }
}
