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

ApplicationWindow {
    id: dialogwindow
    title: qsTr("About")
    width: 600
    height: 400
    // carat: over the always-on-top terminal and modal, like the settings (see showDialog).
    // A normal window, not Qt.Dialog: Cinnamon attaches modal dialogs and leaves them without the
    // close button. Modal all the same (Qt blocks the other windows of carat).
    flags: Qt.Window | Qt.WindowStaysOnTopHint
    modality: Qt.ApplicationModal

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 15
        spacing: 15
        Text {
            Layout.alignment: Qt.AlignHCenter
            text: "carat"
            color: palette.text
            font {
                bold: true
                pointSize: 18
            }
        }
        Loader {
            id: mainContent
            property bool showLicense: false
            Layout.fillHeight: true
            Layout.fillWidth: true
            sourceComponent: showLicense ? licenseComponent : defaultComponent
        }
        Item {
            Layout.fillWidth: true
            height: childrenRect.height
            Button {
                anchors.left: parent.left
                text: qsTr("License")
                onClicked: mainContent.showLicense = !mainContent.showLicense
            }
            Button {
                anchors.right: parent.right
                text: qsTr("Close")
                onClicked: dialogwindow.close()
            }
        }
    }
    // MAIN COMPONENTS ////////////////////////////////////////////////////////
    Component {
        id: defaultComponent
        ColumnLayout {
            anchors.fill: parent
            spacing: 10
            Image {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.alignment: Qt.AlignHCenter
                fillMode: Image.PreserveAspectFit
                source: "qrc:/icons/carat-256.png"
                smooth: true
            }
            Text {
                Layout.alignment: Qt.AlignCenter
                horizontalAlignment: Text.AlignHCenter
                color: palette.text
                text: appSettings.version + "\n" + qsTr(
                          "Source: ") + "https://github.com/justexpla/carat\n\n" + qsTr(
                          "Based on cool-retro-term by ") + "Filippo Scognamiglio\n"
                          + "https://github.com/Swordfish90/cool-retro-term\n"
            }
        }
    }
    Component {
        id: licenseComponent
        ScrollView {
            anchors.fill: parent
            clip: true
            TextArea {
                readOnly: true
                wrapMode: TextEdit.Wrap
                color: palette.text
                text: "carat is a fork of cool-retro-term.\n\n"
                      + "Copyright (c) 2013-2025 Filippo Scognamiglio <flscogna@gmail.com>\n\n"
                      + "https://github.com/Swordfish90/cool-retro-term\n\n" +
                      "cool-retro-term is free software: you can redistribute it and/or modify "
                      + "it under the terms of the GNU General Public License as published by "
                      + "the Free Software Foundation, either version 3 of the License, or "
                      + "(at your option) any later version.\n\n" +
                      "This program is distributed in the hope that it will be useful, "
                      + "but WITHOUT ANY WARRANTY; without even the implied warranty of "
                      + "MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the "
                      + "GNU General Public License for more details.\n\n" +
                      "You should have received a copy of the GNU General Public License "
                      + "along with this program.  If not, see <http://www.gnu.org/licenses/>."
            }
        }
    }
}
