import QtQuick
import QtQuick.Controls
import QtQuick.Controls.impl
import QtQuick.Layouts
import Carat


// carat: the menu button at the very edge of the tab bar. It opens the context menu of the
// terminal, also while a program in the tab takes the right clicks for itself (mc, htop, vim...).
ToolButton {
    id: button

    // The TerminalTabs the button belongs to.
    property var tabs
    // "left" or "right" end of the tab bar: the separating line goes on the other side.
    property string side: "left"
    readonly property alias popupOpened: menu.visible

    focusPolicy: Qt.NoFocus
    Layout.fillHeight: true
    padding: 0
    checked: menu.visible

    contentItem: Item {
        IconImage {
            anchors.centerIn: parent
            source: "qrc:/images/menu.svg"
            sourceSize: Qt.size(16, 16)
            color: button.palette.buttonText
        }
    }

    ToolTip.visible: hovered && !menu.visible
    ToolTip.delay: 600
    ToolTip.text: qsTr("Menu")

    onClicked: menu.visible ? menu.close() : menu.open()

    FullContextMenu {
        id: menu
        // Away from the screen edge the tab bar is at.
        y: appSettings.tabBarPosition === "bottom" ? -height : button.height
        x: button.side === "left" ? 0 : button.width - width
        // A press on the button itself is left to onClicked, which closes the menu.
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutsideParent
        onClosed: button.tabs.focusCurrentTerminal()
    }

    // Separator between the button and the rest of the tab bar.
    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        x: button.side === "left" ? parent.width - 1 : 0
        width: 1
        height: parent.height - 8
        color: button.palette.mid
    }
}
