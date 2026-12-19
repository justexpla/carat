import QtQuick
import QtQuick.Controls
import Carat

// carat: "?" next to a setting; its explanation shows on hover.
Rectangle {
    id: mark
    property string help

    visible: help !== ""
    implicitWidth: 16
    implicitHeight: 16
    radius: width / 2
    color: "transparent"
    border.width: 1
    border.color: questionMark.color
    opacity: hover.hovered ? 1.0 : 0.5

    Label {
        id: questionMark
        anchors.centerIn: parent
        text: "?"
        font.bold: true
        font.pixelSize: 11
    }

    HoverHandler {
        id: hover
        cursorShape: Qt.WhatsThisCursor
    }

    ToolTip {
        visible: hover.hovered
        delay: 150
        text: mark.help
        // Long explanations wrap instead of running across the screen.
        width: Math.min(implicitWidth, 360)
    }
}
