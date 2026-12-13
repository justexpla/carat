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
import QtQuick.Window
import QtQuick.Controls
import QtQuick.Layouts

// An ApplicationWindow, not a plain Window: only it paints its background from the palette,
// so the dialog follows the light or dark theme like the settings window.
ApplicationWindow {
    id: insertnamedialog
    width: 400
    height: 110
    minimumWidth: 300
    minimumHeight: 110
    modality: Qt.ApplicationModal
    title: qsTr("Save new profile")

    property alias profileName: namefield.text
    signal nameSelected(string name)

    // Centered over the window it was opened from (the window manager would put it in a corner).
    onVisibleChanged: {
        if (!visible)
            return
        if (transientParent) {
            x = transientParent.x + Math.round((transientParent.width - width) / 2)
            y = transientParent.y + Math.round((transientParent.height - height) / 2)
        }
        namefield.forceActiveFocus()
    }

    function accept() {
        var name = namefield.text.trim()
        if (name === "")
            return
        nameSelected(name)
        close()
    }

    Shortcut {
        sequence: "Esc"
        onActivated: insertnamedialog.close()
    }

    ColumnLayout {
        anchors.margins: 10
        anchors.fill: parent
        RowLayout {
            Label {
                text: qsTr("Name")
            }
            TextField {
                id: namefield
                Layout.fillWidth: true
                onAccepted: insertnamedialog.accept()
            }
        }
        RowLayout {
            Layout.alignment: Qt.AlignBottom | Qt.AlignRight
            Button {
                text: qsTr("OK")
                // An empty name cannot be saved: the button is off instead of an error popup.
                enabled: namefield.text.trim() !== ""
                onClicked: insertnamedialog.accept()
            }
            Button {
                text: qsTr("Cancel")
                onClicked: insertnamedialog.close()
            }
        }
    }
}
