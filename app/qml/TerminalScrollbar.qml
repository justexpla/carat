import QtQuick
import QtQuick.Controls

// carat: the scroll bar of a terminal, over the screen and outside the CRT effects, so that it stays
// sharp and can be dragged (the one of cool-retro-term was drawn into the screen, thin and blurred,
// and could not be). The handle has a minimum height, like in Guake, so that a long history does
// not shrink it to a line. Shown always, only while scrolling (or with the pointer at the edge), or
// never: see the Carat settings.
Item {
    id: bar

    // The QMLTermWidget whose history this bar scrolls.
    property var terminal

    // In lines: the first line shown goes from minimum (top of the history) to maximum (bottom).
    readonly property int value: terminal.scrollbarCurrentValue
    readonly property int minimum: terminal.scrollbarMinimum
    readonly property int maximum: terminal.scrollbarMaximum
    readonly property int range: maximum - minimum
    readonly property int visibleLines: terminal.lines

    readonly property string mode: appSettings.scrollbarMode
    readonly property bool active: mode !== "off" && range > 0
    readonly property bool engaged: hoverArea.containsMouse || hoverArea.pressed
    readonly property bool shown: active && (mode === "always" || engaged || hideTimer.running)

    readonly property real minimumHandleHeight: 32
    readonly property real handleHeight: Math.max(minimumHandleHeight,
                                                  height * visibleLines / (visibleLines + range))
    readonly property real handleY: range > 0 ? (height - handleHeight) * (value - minimum) / range : 0

    // The text color of the profile: it always stands out from the terminal background.
    readonly property color color: appSettings.fontColor

    width: 14
    visible: active

    // Scrolls to a line, the way the mouse wheel does (the terminal has no other way in).
    function scrollTo(target) {
        target = Math.round(Math.max(minimum, Math.min(maximum, target)))
        var delta = target - value
        if (delta !== 0)
            terminal.simulateWheel(terminal.width / 2, terminal.height / 2, Qt.NoButton, Qt.NoModifier,
                                   Qt.point(0, -120 * delta))
    }

    onValueChanged: if (mode === "auto") hideTimer.restart()

    Timer {
        id: hideTimer
        interval: 1200
    }

    // The track: faint, and only while the bar is used or always shown.
    Rectangle {
        anchors.fill: parent
        anchors.margins: 2
        radius: width / 2
        color: bar.color
        opacity: bar.shown && (bar.engaged || bar.mode === "always") ? 0.12 : 0
        Behavior on opacity { NumberAnimation { duration: 200 } }
    }

    Rectangle {
        id: handle
        x: parent.width - width - 2
        y: bar.handleY
        width: bar.engaged ? parent.width - 4 : 6
        height: bar.handleHeight
        radius: width / 2
        color: bar.color
        opacity: !bar.shown ? 0 : (hoverArea.pressed ? 0.8 : (bar.engaged ? 0.6 : 0.4))
        Behavior on opacity { NumberAnimation { duration: 200 } }
        Behavior on width { NumberAnimation { duration: 120 } }
    }

    MouseArea {
        id: hoverArea
        anchors.fill: parent
        hoverEnabled: true
        // Programs that take the mouse (e.g. with their own scrolling) get no scrollback here.
        enabled: !bar.terminal.terminalUsesMouse

        // Where the handle was grabbed, from its top.
        property real grabOffset: 0

        function scrollToHandleAt(handleTop) {
            var free = bar.height - bar.handleHeight
            bar.scrollTo(bar.minimum + (free > 0 ? handleTop / free : 0) * bar.range)
        }

        onPressed: (mouse) => {
            // On the handle: dragged from where it was grabbed. On the track: the handle jumps there.
            if (mouse.y >= bar.handleY && mouse.y <= bar.handleY + bar.handleHeight)
                grabOffset = mouse.y - bar.handleY
            else
                grabOffset = bar.handleHeight / 2
            scrollToHandleAt(mouse.y - grabOffset)
        }
        onPositionChanged: (mouse) => {
            if (pressed)
                scrollToHandleAt(mouse.y - grabOffset)
        }
        onReleased: if (bar.mode === "auto") hideTimer.restart()
        // The wheel scrolls as over the terminal.
        onWheel: (wheel) => {
            var lines = Math.round(wheel.angleDelta.y / 120 * appSettings.scrollLinesPerWheelStep)
            bar.scrollTo(bar.value - lines)
        }
    }
}
