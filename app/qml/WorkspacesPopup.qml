import QtQuick
import QtQuick.Controls
import QtQuick.Controls.impl
import QtQuick.Layouts

// carat: the list of workspaces, opened from the workspaces button of the tab bar (like the
// workspaces of Vivaldi). A click switches, the handle drags, the right button renames or closes.
Popup {
    id: popup

    // The TerminalTabs that owns the workspaces.
    property var tabs

    padding: 6
    width: 300
    focus: true
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutsideParent
    onClosed: if (!workspaceMenu.visible) tabs.focusCurrentTerminal()

    readonly property real rowHeight: 44

    contentItem: ColumnLayout {
        spacing: 6

        ListView {
            id: list
            Layout.fillWidth: true
            // Room for ten workspaces, then it scrolls.
            Layout.preferredHeight: Math.min(contentHeight, 10 * popup.rowHeight)
            clip: true
            interactive: contentHeight > height
            boundsBehavior: Flickable.StopAtBounds
            model: popup.tabs.workspacesModel

            moveDisplaced: Transition {
                NumberAnimation { property: "y"; duration: 150; easing.type: Easing.OutCubic }
            }

            delegate: ItemDelegate {
                id: row
                required property int index
                required property int uid
                required property string name
                readonly property bool isCurrent: uid === popup.tabs.currentWorkspace

                width: ListView.view.width
                height: popup.rowHeight
                highlighted: dragArea.pressed

                onClicked: {
                    popup.tabs.switchWorkspace(uid)
                    popup.close()
                }

                TapHandler {
                    acceptedButtons: Qt.RightButton
                    onTapped: {
                        workspaceMenu.uid = row.uid
                        workspaceMenu.popup()
                    }
                }

                contentItem: RowLayout {
                    spacing: 10

                    IconImage {
                        source: "images/workspaces.svg"
                        sourceSize: Qt.size(18, 18)
                        color: row.palette.text
                        Layout.alignment: Qt.AlignVCenter
                    }

                    ColumnLayout {
                        spacing: 0
                        Layout.fillWidth: true
                        Label {
                            text: row.name
                            elide: Text.ElideRight
                            font.bold: row.isCurrent
                            Layout.fillWidth: true
                        }
                        Label {
                            text: popup.tabs.tabCountText(popup.tabs.tabCount(row.uid, popup.tabs.tabsRevision))
                            opacity: 0.6
                            font.pixelSize: Math.round(row.font.pixelSize * 0.85)
                            Layout.fillWidth: true
                        }
                    }

                    Label {
                        text: "✓"
                        visible: row.isCurrent
                        color: row.palette.highlight
                        font.bold: true
                    }

                    // Drag handle: the row moves once the pointer is over another row.
                    Label {
                        text: "≡"
                        opacity: dragArea.containsMouse || dragArea.pressed ? 0.9 : 0.4
                        font.pixelSize: Math.round(row.font.pixelSize * 1.3)
                        Layout.preferredWidth: 20
                        horizontalAlignment: Text.AlignHCenter

                        MouseArea {
                            id: dragArea
                            anchors.fill: parent
                            anchors.margins: -6
                            hoverEnabled: true
                            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                            preventStealing: true
                            onPositionChanged: (mouse) => {
                                if (!pressed)
                                    return
                                var y = mapToItem(list.contentItem, mouse.x, mouse.y).y
                                var target = list.indexAt(10, y)
                                if (target >= 0 && target !== row.index)
                                    popup.tabs.moveWorkspace(row.index, target)
                            }
                        }
                    }
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: popup.palette.mid
        }

        Button {
            text: qsTr("New workspace")
            Layout.alignment: Qt.AlignLeft
            onClicked: {
                popup.close()
                popup.tabs.createWorkspace()
            }
        }
    }

    Menu {
        id: workspaceMenu
        property int uid: -1

        MenuItem {
            text: qsTr("Rename...")
            onTriggered: {
                popup.close()
                popup.tabs.renameWorkspace(workspaceMenu.uid)
            }
        }
        MenuItem {
            text: qsTr("Close workspace...")
            enabled: popup.tabs.workspacesModel.count > 1
            onTriggered: {
                popup.close()
                popup.tabs.askCloseWorkspace(workspaceMenu.uid)
            }
        }
        onClosed: if (!popup.visible) popup.tabs.focusCurrentTerminal()
    }
}
