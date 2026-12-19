import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

import "Components"

// carat: a scrollable page of the settings window: its children go into a column.
ScrollView {
    default property alias content: column.data
    // Shown at the top of the page, if set.
    property string title
    id: scrollView
    clip: true
    contentWidth: availableWidth
    ScrollBar.horizontal.policy: ScrollBar.AlwaysOff

    // Stop at the edges instead of overshooting and bouncing back.
    Component.onCompleted: {
        contentItem.boundsBehavior = Flickable.StopAtBounds
        contentItem.boundsMovement = Flickable.StopAtBounds
    }

    // The default scroll bar is hardly visible: this one uses the text color of the theme,
    // so it stands out on dark and light themes alike, and it stays visible while needed.
    ScrollBar.vertical: ScrollBar {
        id: verticalBar
        parent: scrollView
        x: scrollView.mirrored ? 0 : scrollView.width - width
        y: scrollView.topPadding
        height: scrollView.availableHeight
        policy: size < 1.0 ? ScrollBar.AlwaysOn : ScrollBar.AlwaysOff
        padding: 2

        contentItem: Rectangle {
            implicitWidth: 8
            radius: width / 2
            color: palette.text
            opacity: verticalBar.pressed ? 0.7 : (verticalBar.hovered ? 0.55 : 0.35)
        }
    }

    ColumnLayout {
        id: column
        // Leave room for the scroll bar, so that it does not cover the groups.
        width: scrollView.availableWidth - (verticalBar.visible ? verticalBar.width + 4 : 0)
        spacing: 8

        Label {
            visible: scrollView.title !== ""
            text: scrollView.title
            font.pixelSize: SettingsMetrics.titleSize
            font.bold: true
            Layout.bottomMargin: 6
        }
    }
}
