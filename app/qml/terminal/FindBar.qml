import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Carat

// Search box over the terminal (Ctrl+Shift+F), like Guake's: close, text field, previous, next.
// Typing searches as you go; Enter goes up (older output), Shift+Enter down, Esc closes.
Rectangle {
    id: findBar

    // Set by the terminal after each search; paints the text red when there is no match.
    property bool notFound: false
    // "2/10": the current match counted from the bottom, and all matches; empty before a search.
    property string counterText: ""

    function setResult(found, index, total) {
        notFound = !found
        counterText = found ? index + "/" + total : "0/0"
    }

    // direction: -1 up (older output), 1 down, 0 the text changed (refine the current match).
    signal search(string text, int direction)
    signal closed()

    readonly property string text: field.text

    function open() {
        visible = true
        field.selectAll()
        field.forceActiveFocus()
        if (field.text !== "")
            search(field.text, 0)
    }

    function close() {
        if (!visible)
            return
        visible = false
        notFound = false
        counterText = ""
        closed()
    }

    function focusField() {
        field.forceActiveFocus()
    }

    visible: false
    width: row.implicitWidth + 8
    height: row.implicitHeight + 8
    radius: 3
    color: palette.window
    border.color: palette.mid

    // Clicks on the bar must not reach the terminal under it.
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
    }

    // Do not search the whole history on every key stroke of a fast typist.
    Timer {
        id: typingTimer
        interval: 150
        onTriggered: findBar.search(field.text, 0)
    }

    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: 2

        FindBarButton {
            text: "✕"
            onClicked: findBar.close()
            ToolTip.text: qsTr("Close (Esc)")
        }

        TextField {
            id: field
            Layout.preferredWidth: 220
            placeholderText: qsTr("Find")
            color: findBar.notFound && text !== "" ? "#e05050" : palette.text
            selectByMouse: true

            onTextEdited: {
                if (text === "") {
                    typingTimer.stop()
                    findBar.notFound = false
                    findBar.counterText = ""
                    findBar.search("", 0)
                } else {
                    typingTimer.restart()
                }
            }

            Keys.onPressed: (event) => {
                if (event.key === Qt.Key_Escape) {
                    findBar.close()
                    event.accepted = true
                } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_F3) {
                    typingTimer.stop()
                    findBar.search(text, (event.modifiers & Qt.ShiftModifier) ? 1 : -1)
                    event.accepted = true
                }
            }
        }

        Label {
            // Wide enough for "999/999" so that the bar does not jump while counting.
            Layout.preferredWidth: Math.max(implicitWidth, counterMetrics.advanceWidth)
            horizontalAlignment: Text.AlignHCenter
            text: findBar.counterText
            color: findBar.notFound ? "#e05050" : palette.text
            opacity: findBar.notFound ? 1 : 0.7

            TextMetrics {
                id: counterMetrics
                text: "999/999"
            }
        }

        FindBarButton {
            text: "▲"
            onClicked: findBar.search(field.text, -1)
            ToolTip.text: qsTr("Previous match, up (Enter)")
        }
        FindBarButton {
            text: "▼"
            onClicked: findBar.search(field.text, 1)
            ToolTip.text: qsTr("Next match, down (Shift+Enter)")
        }

        // Advanced search: its options, shown next to the field.
        FindBarButton {
            visible: appSettings.findAdvanced
            text: "Aa"
            checkable: true
            checked: appSettings.findMatchCase
            onToggled: { appSettings.findMatchCase = checked; findBar.optionsChanged() }
            ToolTip.text: qsTr("Match case")
        }
        FindBarButton {
            visible: appSettings.findAdvanced
            text: ".*"
            checkable: true
            checked: appSettings.findRegex
            onToggled: { appSettings.findRegex = checked; findBar.optionsChanged() }
            ToolTip.text: qsTr("Regular expression")
        }
        FindBarButton {
            visible: appSettings.findAdvanced
            text: "W"
            font.underline: true
            checkable: true
            checked: appSettings.findWholeWords
            onToggled: { appSettings.findWholeWords = checked; findBar.optionsChanged() }
            ToolTip.text: qsTr("Whole words")
        }
        FindBarButton {
            text: appSettings.findAdvanced ? "‹" : "›"
            onClicked: { appSettings.findAdvanced = !appSettings.findAdvanced; findBar.optionsChanged() }
            ToolTip.text: appSettings.findAdvanced ? qsTr("Simple search") : qsTr("Advanced search: case, regular expressions, whole words")
        }
    }

    function optionsChanged() {
        if (field.text !== "")
            search(field.text, 0)
        focusField()
    }

    // Buttons never take the keyboard focus away from the text field.
    component FindBarButton: ToolButton {
        focusPolicy: Qt.NoFocus
        implicitWidth: 28
        implicitHeight: 28
        font.pixelSize: 12
        ToolTip.visible: hovered
        ToolTip.delay: 600
    }
}
