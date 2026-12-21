/*******************************************************************************
* Copyright (c) 2013-2021 "Filippo Scognamiglio"
* https://github.com/Swordfish90/cool-retro-term
*
* This file is part of cool-retro-term.
*
* cool-retro-term is free software: you can redistribute it and/or modify
* it under the terms of the GNU General Public License as published by
* the Free Software Foundation, either version 3 of the License, or
* (at your option) any later version.
*
* This program is distributed in the hope that it will be useful,
* but WITHOUT ANY WARRANTY; without even the implied warranty of
* MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
* GNU General Public License for more details.
*
* You should have received a copy of the GNU General Public License
* along with this program.  If not, see <http://www.gnu.org/licenses/>.
*******************************************************************************/

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Window

// carat: what carat is, its versions and license; the others whose work is in it are in Credits.
ApplicationWindow {
    id: dialogwindow
    title: qsTr("About")
    readonly property int preferredWidth: 520
    readonly property int preferredHeight: 460
    width: preferredWidth
    height: preferredHeight
    // carat: over the always-on-top terminal and modal, like the settings (see showDialog).
    // A normal window, not Qt.Dialog: Cinnamon attaches modal dialogs and leaves them without the
    // close button. Modal all the same (Qt blocks the other windows of carat).
    flags: Qt.Window | Qt.WindowStaysOnTopHint
    modality: Qt.ApplicationModal

    // As every window on a Mac; not while a hotkey is being recorded.
    Shortcut {
        sequence: "Meta+W"
        enabled: appSettings.isMacOS && !appRoot.recordingShortcut
        onActivated: dialogwindow.close()
    }

    property bool showLicense: false
    onVisibleChanged: if (!visible) showLicense = false

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 16
        spacing: 12

        // ABOUT //////////////////////////////////////////////////////////////
        ColumnLayout {
            visible: !dialogwindow.showLicense
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 6

            Image {
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: 128
                Layout.preferredHeight: 128
                fillMode: Image.PreserveAspectFit
                source: "qrc:/icons/carat-256.png"
                smooth: true
            }
            Label {
                Layout.alignment: Qt.AlignHCenter
                text: "carat"
                font.bold: true
                font.pixelSize: 22
            }
            Label {
                Layout.alignment: Qt.AlignHCenter
                text: qsTr("Version %1").arg(appVersion)
                opacity: 0.7
            }
            Label {
                Layout.fillWidth: true
                Layout.topMargin: 6
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: qsTr("A fast drop-down terminal with tabs, workspaces and retro CRT effects.")
            }
            Label {
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: 6
                horizontalAlignment: Text.AlignHCenter
                text: qsTr("Terminal engine: libghostty-vt %1").arg(engineVersion) + "\n"
                      + qsTr("Qt %1").arg(qtVersion)
                opacity: 0.7
            }
            Label {
                Layout.alignment: Qt.AlignHCenter
                Layout.fillWidth: true
                Layout.topMargin: 6
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: qsTr("CRT effects from cool-retro-term by Filippo Scognamiglio.")
            }
            Label {
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: 6
                textFormat: Text.RichText
                text: "<a href=\"https://github.com/justexpla/carat\">github.com/justexpla/carat</a>"
                onLinkActivated: (link) => Qt.openUrlExternally(link)
                HoverHandler { cursorShape: Qt.PointingHandCursor }
            }
            Label {
                Layout.alignment: Qt.AlignHCenter
                text: qsTr("License: GPL-3.0-or-later")
                opacity: 0.7
            }
            Item { Layout.fillHeight: true }
        }

        // LICENSE ////////////////////////////////////////////////////////////
        ScrollView {
            visible: dialogwindow.showLicense
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            TextArea {
                readOnly: true
                wrapMode: TextEdit.Wrap
                font.family: appSettings.monospaceFont
                text: dialogwindow.showLicense ? configFiles.readText(":/LICENSE") : ""
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Button {
                text: qsTr("Credits")
                onClicked: appRoot.showDialog(appRoot.creditsWindow)
            }
            Button {
                text: dialogwindow.showLicense ? qsTr("About") : qsTr("License")
                onClicked: dialogwindow.showLicense = !dialogwindow.showLicense
            }
            Item { Layout.fillWidth: true }
            Button {
                text: qsTr("Close")
                onClicked: dialogwindow.close()
            }
        }
    }
}
