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
import QtQuick.Dialogs
import Carat

// carat: a color of the profile: a swatch with its code; a click opens the color dialog.
Button {
    id: rootItem

    signal colorSelected(color color)
    property color color
    // Title of the color dialog.
    property string name

    implicitWidth: 160
    leftPadding: 8
    rightPadding: 8

    contentItem: Row {
        spacing: 8
        Rectangle {
            width: 28
            height: 16
            radius: 3
            color: rootItem.color
            border.width: 1
            border.color: Qt.rgba(0.5, 0.5, 0.5, 0.8)
            anchors.verticalCenter: parent.verticalCenter
        }
        Label {
            text: rootItem.color.toString().toUpperCase()
            font.family: appSettings.monospaceFont
            anchors.verticalCenter: parent.verticalCenter
        }
    }

    onClicked: colorDialog.open()

    ColorDialog {
        id: colorDialog
        title: rootItem.name
        modality: Qt.ApplicationModal
        selectedColor: rootItem.color

        onSelectedColorChanged: {
            if (!appSettings.isMacOS && visible)
                colorSelected(selectedColor)
        }
        onAccepted: colorSelected(selectedColor)
    }
}
