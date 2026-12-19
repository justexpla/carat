import QtQuick
import QtQuick.Controls
import QtQuick.Window
import Carat

// carat: the profiles in the same groups and order as on the Profiles tab, one list with the
// group titles in it; the active profile is checked. Past about ten profiles it scrolls, with
// arrows at the top and bottom while there is more that way (only a sign, clicks go through).
Menu {
    id: profilesMenu
    title: qsTr("Profiles")

    // Group titles and profiles: [{ header: true, title } | { name }].
    readonly property var entries: {
        var list = []
        var group = ""
        var profiles = appSettings.orderedProfiles
        for (var i = 0; i < profiles.length; i++) {
            if (profiles[i].group !== group) {
                group = profiles[i].group
                list.push({ "header": true, "title": appSettings.profileGroupTitle(group) })
            }
            list.push({ "name": profiles[i].name })
        }
        return list
    }

    // Room for about ten profiles and their titles; the half row shows there is more.
    readonly property MenuItem _sampleItem: MenuItem { text: "M" }
    height: Math.min(implicitHeight, topPadding + bottomPadding + 12.5 * _sampleItem.implicitHeight)

    // The style's list (as in Fusion's Menu.qml) with the scroll arrows over it.
    contentItem: ListView {
        id: menuList
        implicitHeight: contentHeight
        model: profilesMenu.contentModel
        interactive: Window.window
                     ? contentHeight + profilesMenu.topPadding + profilesMenu.bottomPadding > profilesMenu.height
                     : false
        clip: true
        currentIndex: profilesMenu.currentIndex
        boundsBehavior: Flickable.StopAtBounds

        // The wheel scrolls with a slowing tail: the arrows go as soon as less than half a row
        // is left, not when the tail ends.
        readonly property real arrowMargin: profilesMenu._sampleItem.implicitHeight / 2
        readonly property bool moreAbove: contentY - originY > arrowMargin
        readonly property bool moreBelow: originY + contentHeight - (contentY + height) > arrowMargin

        ScrollArrow {
            parent: menuList
            color: profilesMenu.background && profilesMenu.background.color !== undefined
                   ? profilesMenu.background.color : palette.window
            anchors.top: parent.top
            up: true
            visible: menuList.interactive && menuList.moreAbove
        }
        ScrollArrow {
            parent: menuList
            color: profilesMenu.background && profilesMenu.background.color !== undefined
                   ? profilesMenu.background.color : palette.window
            anchors.bottom: parent.bottom
            up: false
            visible: menuList.interactive && menuList.moreBelow
        }
    }

    // A sign that the list goes on; clicks go through to the item under it.
    component ScrollArrow: Rectangle {
        id: arrow
        property bool up

        anchors.left: parent.left
        anchors.right: parent.right
        height: 14
        z: 2

        Label {
            anchors.centerIn: parent
            text: arrow.up ? "\u25B2" : "\u25BC"
            font.pixelSize: 8
            opacity: 0.6
        }
    }

    Instantiator {
        model: profilesMenu.entries
        delegate: MenuItem {
            required property var modelData
            readonly property bool header: modelData.header === true

            text: header ? modelData.title : modelData.name
            enabled: !header
            font.bold: header
            checkable: !header
            checked: !header && modelData.name === appSettings.activeProfileName
            onTriggered: {
                appSettings.activateProfile(modelData.name)
                // A click toggles the check: follow the active profile again.
                checked = Qt.binding(() => !header && modelData.name === appSettings.activeProfileName)
            }
        }
        onObjectAdded: function(index, object) { profilesMenu.insertItem(index, object) }
        onObjectRemoved: function(index, object) { profilesMenu.removeItem(object) }
    }
}
