import QtQuick
import QtQuick.Controls
import QtQuick.Controls.impl
import QtQuick.Layouts
import Carat

// carat: the workspaces button of the tab bar: icon, name of the current workspace, arrow.
// A line separates it from the tabs, on the side they are on.
ToolButton {
    id: button

    // The TerminalTabs that owns the workspaces.
    property var tabs
    // "left" or "right" of the tabs: the separating line goes on the other side.
    property string side: "left"
    readonly property bool iconOnly: appSettings.workspacesButtonStyle === "icon"

    focusPolicy: Qt.NoFocus
    Layout.fillHeight: true
    leftPadding: 10
    rightPadding: 10
    checked: popup.visible

    contentItem: RowLayout {
        spacing: 6

        IconImage {
            source: "qrc:/images/workspaces.svg"
            sourceSize: Qt.size(16, 16)
            color: button.palette.buttonText
            Layout.alignment: Qt.AlignVCenter
        }
        Label {
            visible: !button.iconOnly
            text: button.tabs.currentWorkspaceName
            elide: Text.ElideRight
            Layout.maximumWidth: 160
            Layout.alignment: Qt.AlignVCenter
        }
        Label {
            text: "▾"
            opacity: 0.7
            Layout.alignment: Qt.AlignVCenter
        }
    }

    ToolTip.visible: iconOnly && hovered && !popup.visible
    ToolTip.delay: 600
    ToolTip.text: tabs.currentWorkspaceName

    onClicked: popup.visible ? popup.close() : popup.open()

    WorkspacesPopup {
        id: popup
        tabs: button.tabs
        // Away from the screen edge the tab bar is at.
        y: appSettings.tabBarPosition === "bottom" ? -height : button.height
        x: button.side === "left" ? 0 : button.width - width
    }

    // Separator between the button and the tabs.
    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        x: button.side === "left" ? parent.width - 1 : 0
        width: 1
        height: parent.height - 8
        color: button.palette.mid
    }

    readonly property alias popupOpened: popup.visible

    // For a tab dragged onto the button (see TerminalTabs.tabDragMoved()).
    function openPopup() { popup.open() }
    function closePopup() { popup.close() }
    function dropIndexAt(item, point) { return popup.rowAt(item, point) }
    function overPopup(item, point) { return popup.containsPoint(item, point) }
    function setDropIndex(index) { popup.dropIndex = index }
}
