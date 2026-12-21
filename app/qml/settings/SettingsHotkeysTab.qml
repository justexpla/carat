import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Carat


// carat: the hotkeys of all actions (see Hotkeys.qml) in a table; those of profiles are on the
// Profiles tab. A click on a row records a new hotkey, a right click offers the default or none.
SettingsPage {
    id: hotkeysPage

    // Lower case; matches the name of an action or its hotkey.
    property string filter: ""
    // { group title: true } for the folded groups.
    property var folded: ({})

    readonly property color textColor: palette.text
    readonly property var sequences: appSettings.hotkeyList.sequences

    function matches(action) {
        var sequence = sequences[action.id] || ""
        return filter === "" || (action.title + "\n" + sequence + "\n" + appRoot.globalShortcut.displayText(sequence))
                                .toLowerCase().indexOf(filter) !== -1
    }

    function toggleGroup(title) {
        var copy = Object.assign({}, folded)
        copy[title] = !copy[title]
        folded = copy
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 8
        TextField {
            Layout.preferredWidth: 220
            placeholderText: qsTr("Filter")
            onTextChanged: hotkeysPage.filter = text.trim().toLowerCase()
        }
        HelpMark {
            help: qsTr("Click a row to change its hotkey. Esc: cancel, Backspace: default, "
                       + "Ctrl+Backspace: none. Right click: default or none. "
                       + "Profile hotkeys are on the Profiles tab.")
        }
        Item { Layout.fillWidth: true }
        Button {
            text: qsTr("Reset all...")
            onClicked: hotkeyDialog.resetAll()
        }
    }

    Frame {
        Layout.fillWidth: true
        padding: 1

        ColumnLayout {
            anchors.left: parent.left
            anchors.right: parent.right
            spacing: 0

            // Header of the table.
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 30
                color: Qt.rgba(hotkeysPage.textColor.r, hotkeysPage.textColor.g, hotkeysPage.textColor.b, 0.08)
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    Label {
                        Layout.fillWidth: true
                        text: qsTr("Action")
                        font.bold: true
                    }
                    Label {
                        Layout.preferredWidth: 180
                        horizontalAlignment: Text.AlignHCenter
                        text: qsTr("Hotkey")
                        font.bold: true
                    }
                }
            }

            Repeater {
                model: appSettings.hotkeyList.groups
                delegate: ColumnLayout {
                    id: group
                    required property var modelData
                    readonly property var shownActions: modelData.actions.filter((action) => hotkeysPage.matches(action))
                    readonly property bool isFolded: hotkeysPage.filter === "" && hotkeysPage.folded[modelData.title] === true

                    Layout.fillWidth: true
                    spacing: 0
                    visible: shownActions.length > 0

                    ItemDelegate {
                        Layout.fillWidth: true
                        focusPolicy: Qt.NoFocus
                        leftPadding: 10
                        topPadding: 6
                        bottomPadding: 6
                        text: (group.isFolded ? "\u25B8  " : "\u25BE  ") + group.modelData.title
                        font.bold: true
                        onClicked: hotkeysPage.toggleGroup(group.modelData.title)
                    }

                    Repeater {
                        model: group.isFolded ? [] : group.shownActions
                        delegate: HotkeyRow { }
                    }
                }
            }
        }
    }

    // One action: its name, then its hotkey.
    component HotkeyRow: Rectangle {
        id: row
        required property var modelData
        required property int index
        readonly property bool isToggle: modelData.id === "toggle"
        // On Wayland the desktop owns the global hotkey (see GlobalShortcut).
        readonly property bool fromPortal: isToggle && ["portal", "none"].includes(appRoot.globalShortcut.backend)

        Layout.fillWidth: true
        implicitHeight: Math.max(32, content.implicitHeight + 4)
        color: Qt.rgba(hotkeysPage.textColor.r, hotkeysPage.textColor.g, hotkeysPage.textColor.b,
                       hover.hovered ? 0.07 : (index % 2 ? 0.03 : 0))

        HoverHandler { id: hover }

        // Under the button: a click anywhere on the row does what a click on the button does.
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: (mouse) => {
                if (row.fromPortal) {
                    if (appRoot.globalShortcut.canConfigure)
                        appRoot.globalShortcut.configure()
                } else if (mouse.button === Qt.RightButton) {
                    shortcutButton.openMenu()
                } else {
                    shortcutButton.startRecording()
                }
            }
        }

        ColumnLayout {
            id: content
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.leftMargin: 30
            anchors.rightMargin: 10
            spacing: 0

            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                Label {
                    Layout.fillWidth: !help.visible
                    elide: Text.ElideRight
                    text: row.modelData.title
                }
                HelpMark {
                    id: help
                    help: !row.isToggle || appRoot.globalShortcut.backend === "none" ? ""
                          : appRoot.globalShortcut.backend === "portal"
                            ? qsTr("Set in the system settings.")
                            : qsTr("Works in any application.")
                }
                Item {
                    visible: help.visible
                    Layout.fillWidth: true
                }
                ShortcutButton {
                    id: shortcutButton
                    Layout.preferredWidth: 180
                    flat: true
                    hotkeyId: row.modelData.id
                    visible: !row.fromPortal
                }
                Button {
                    Layout.preferredWidth: 180
                    flat: true
                    visible: row.fromPortal
                    enabled: appRoot.globalShortcut.canConfigure
                    text: appRoot.globalShortcut.portalTrigger || qsTr("None")
                    onClicked: appRoot.globalShortcut.configure()
                }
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
