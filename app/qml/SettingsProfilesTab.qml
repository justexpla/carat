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
import QtQuick.Dialogs

import "Components"

// carat: profiles in one place. On the left the list (custom profiles, carat's built-in ones,
// cool-retro-term's built-in ones, folded by default); a click makes a profile active. On the
// right everything a profile holds. Changes show at once but are saved only with Save; the tab
// asks about unsaved changes before switching profiles and before the window closes. Built-in
// profiles can be tried out but only saved as a copy.
RowLayout {
    id: profilesTab
    spacing: 12

    readonly property bool builtin: appSettings.activeProfileBuiltin
    readonly property bool modified: appSettings.activeProfileModified
    property string errorText: ""

    // Runs action now, or after the user saved or discarded the unsaved changes (not on Cancel).
    function whenSaved(action) {
        if (!modified) {
            action()
            return
        }
        unsavedDialog.pendingAction = action
        unsavedDialog.open()
    }

    function selectProfile(name) {
        if (name === appSettings.activeProfileName)
            return
        errorText = ""
        renameField.visible = false
        whenSaved(function() { appSettings.activateProfile(name) })
    }

    // LIST ///////////////////////////////////////////////////////////////////
    // appSettings.orderedProfiles as a ListModel, for the sections of the ListView.
    ListModel { id: sortedProfiles }

    function refreshList() {
        sortedProfiles.clear()
        var list = appSettings.orderedProfiles
        for (var i = 0; i < list.length; i++)
            sortedProfiles.append({ "name": list[i].name, "group": list[i].group })
    }

    Connections {
        target: appSettings
        function onOrderedProfilesChanged() { profilesTab.refreshList() }
    }
    Component.onCompleted: refreshList()

    // Groups shown folded; cool-retro-term's profiles are folded by default.
    property var foldedGroups: ({ "cool-retro-term": true })

    function toggleGroup(group) {
        var folded = {}
        for (var key in foldedGroups)
            folded[key] = foldedGroups[key]
        folded[group] = !folded[group]
        foldedGroups = folded
    }

    function groupTitle(group) {
        return appSettings.profileGroupTitle(group)
    }

    ColumnLayout {
        Layout.preferredWidth: 220
        Layout.maximumWidth: 220
        Layout.fillHeight: true

        Frame {
            Layout.fillWidth: true
            Layout.fillHeight: true
            padding: 1

            ListView {
                id: profileList
                anchors.fill: parent
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: sortedProfiles
                ScrollBar.vertical: ScrollBar { }

                section.property: "group"
                section.delegate: ItemDelegate {
                    required property string section
                    readonly property bool folded: profilesTab.foldedGroups[section] === true
                    width: ListView.view.width
                    focusPolicy: Qt.NoFocus
                    topPadding: 6
                    bottomPadding: 2
                    contentItem: Label {
                        text: (parent.folded ? "\u25B8 " : "\u25BE ") + profilesTab.groupTitle(parent.section)
                        font.bold: true
                        opacity: 0.6
                    }
                    onClicked: profilesTab.toggleGroup(section)
                }

                delegate: ItemDelegate {
                    required property string name
                    required property string group
                    readonly property bool active: name === appSettings.activeProfileName
                    readonly property bool folded: profilesTab.foldedGroups[group] === true

                    width: ListView.view.width
                    visible: !folded
                    height: folded ? 0 : implicitHeight
                    highlighted: active
                    focusPolicy: Qt.NoFocus
                    onClicked: profilesTab.selectProfile(name)

                    contentItem: RowLayout {
                        Label {
                            text: name + (active && profilesTab.modified ? " \u2022" : "")
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                            font.bold: active
                        }
                        Label {
                            text: appSettings.profileShortcut(name)
                            visible: text !== ""
                            opacity: 0.6
                        }
                    }
                }
            }
        }

        Button {
            Layout.fillWidth: true
            text: qsTr("Import...")
            onClicked: importDialog.open()
        }
        Button {
            Layout.fillWidth: true
            text: qsTr("Open profiles folder")
            onClicked: {
                var dir = configFiles.exists(appSettings.storage.profilesDir)
                        ? appSettings.storage.profilesDir : appSettings.storage.configDir
                Qt.openUrlExternally("file://" + dir)
            }
        }
    }

    // ACTIVE PROFILE /////////////////////////////////////////////////////////
    ScrollView {
        id: editorScroll
        Layout.fillWidth: true
        Layout.fillHeight: true
        contentWidth: availableWidth
        clip: true
        ScrollBar.horizontal.policy: ScrollBar.AlwaysOff

        Flickable {
            boundsBehavior: Flickable.StopAtBounds
            contentHeight: editorColumn.implicitHeight

            ColumnLayout {
                id: editorColumn
                width: editorScroll.availableWidth - 12
                spacing: 10

                // Name and actions: Save / Save as copy / Revert while there are unsaved changes.
                RowLayout {
                    Layout.fillWidth: true
                    Label {
                        visible: !renameField.visible
                        text: appSettings.activeProfileName
                        font.pixelSize: 18
                        font.bold: true
                        elide: Text.ElideRight
                    }
                    Label {
                        visible: profilesTab.modified && !renameField.visible
                        text: qsTr("modified")
                        opacity: 0.6
                        Layout.alignment: Qt.AlignBottom
                    }
                    Item {
                        visible: !renameField.visible
                        Layout.fillWidth: true
                    }
                    TextField {
                        id: renameField
                        visible: false
                        Layout.fillWidth: true
                        onAccepted: {
                            profilesTab.errorText = appSettings.renameProfile(appSettings.activeProfileName, text)
                            if (profilesTab.errorText === "")
                                visible = false
                        }
                        Keys.onEscapePressed: {
                            visible = false
                            profilesTab.errorText = ""
                        }
                    }

                    Button {
                        text: qsTr("Save")
                        highlighted: true
                        visible: profilesTab.modified && !profilesTab.builtin
                        onClicked: appSettings.saveActiveProfile()
                    }
                    Button {
                        text: qsTr("Save as copy")
                        highlighted: profilesTab.builtin
                        visible: profilesTab.modified
                        onClicked: appSettings.saveActiveProfileAsCopy()
                    }
                    Button {
                        text: qsTr("Revert")
                        visible: profilesTab.modified
                        onClicked: appSettings.revertActiveProfile()
                    }

                    Button {
                        text: qsTr("Rename")
                        visible: !profilesTab.modified && !profilesTab.builtin && !renameField.visible
                        onClicked: {
                            renameField.text = appSettings.activeProfileName
                            renameField.visible = true
                            renameField.selectAll()
                            renameField.forceActiveFocus()
                        }
                    }
                    Button {
                        text: profilesTab.builtin ? qsTr("Make a copy") : qsTr("Copy")
                        visible: !profilesTab.modified
                        onClicked: appSettings.saveActiveProfileAsCopy()
                    }
                    Button {
                        text: qsTr("Delete")
                        visible: !profilesTab.modified && !profilesTab.builtin
                        onClicked: deleteDialog.open()
                    }
                }

                // Hotkey of the profile, in the terminal window.
                RowLayout {
                    Layout.fillWidth: true
                    Label {
                        text: qsTr("Hotkey")
                        Layout.preferredWidth: 150
                    }
                    ShortcutButton {
                        id: profileShortcutButton
                        sequence: appSettings.profileShortcut(appSettings.activeProfileName)
                        onRecorded: (sequence) => {
                            profilesTab.errorText = ""
                            appSettings.setProfileShortcut(appSettings.activeProfileName, sequence)
                        }
                    }
                    Label {
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                        opacity: 0.6
                        text: profileShortcutButton.recording
                              ? qsTr("Press the new hotkey. Esc cancels, Backspace removes the hotkey.")
                              : qsTr("Switches to this profile in the terminal; pressed again, back to the previous one.")
                    }
                }

                Label {
                    visible: profilesTab.errorText !== ""
                    text: profilesTab.errorText
                    color: "#e05050"
                    wrapMode: Text.Wrap
                    Layout.fillWidth: true
                }

                ColumnLayout {
                    id: editor
                    Layout.fillWidth: true
                    spacing: 2

                    SettingsSection {
                        title: qsTr("Colors")
                        Layout.fillWidth: true
                        ColumnLayout {
                            Layout.fillWidth: true
                            RowLayout {
                                Layout.fillWidth: true
                                ColorButton {
                                    name: qsTr("Font")
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 40
                                    onColorSelected: (color) => appSettings._fontColor = color
                                    color: appSettings._fontColor
                                }
                                ColorButton {
                                    name: qsTr("Background")
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 40
                                    onColorSelected: (color) => appSettings._backgroundColor = color
                                    color: appSettings._backgroundColor
                                }
                            }
                            RowLayout {
                                Layout.fillWidth: true
                                Label {
                                    text: qsTr("Palette")
                                    Layout.preferredWidth: 160
                                }
                                ComboBox {
                                    Layout.fillWidth: true
                                    model: appSettings.availableColorSchemes
                                    currentIndex: appSettings.availableColorSchemes.indexOf(appSettings.colorScheme)
                                    onActivated: (index) => appSettings.colorScheme = appSettings.availableColorSchemes[index]
                                }
                            }
                            CheckableSlider {
                                name: qsTr("Chroma Color")
                                onNewValue: function(newValue) { appSettings.chromaColor = newValue }
                                value: appSettings.chromaColor
                            }
                            CheckableSlider {
                                name: qsTr("Saturation Color")
                                onNewValue: function(newValue) { appSettings.saturationColor = newValue }
                                value: appSettings.saturationColor
                                enabled: appSettings.chromaColor !== 0
                            }
                        }
                    }

                    SettingsSection {
                        title: qsTr("Font")
                        Layout.fillWidth: true
                        GridLayout {
                            Layout.fillWidth: true
                            columns: 2
                            columnSpacing: 10

                            Label {
                                text: qsTr("Source")
                                Layout.preferredWidth: 150
                            }
                            RowLayout {
                                RadioButton {
                                    text: qsTr("Bundled")
                                    checked: appSettings.fontSource === appSettings.bundled_fonts
                                    onClicked: appSettings.fontSource = appSettings.bundled_fonts
                                }
                                RadioButton {
                                    text: qsTr("System")
                                    checked: appSettings.fontSource === appSettings.system_fonts
                                    onClicked: appSettings.fontSource = appSettings.system_fonts
                                }
                            }

                            Label { text: qsTr("Name") }
                            ComboBox {
                                id: fontChanger
                                Layout.fillWidth: true
                                model: appSettings.filteredFontList
                                textRole: "text"
                                onActivated: {
                                    var font = appSettings.filteredFontList.get(currentIndex)
                                    // A high-resolution font needs the Modern rendering, a pixel one the others.
                                    if (!font.lowResolutionFont && appSettings.rasterization !== appSettings.modern_rasterization)
                                        appSettings.rasterization = appSettings.modern_rasterization
                                    if (font.lowResolutionFont && appSettings.rasterization === appSettings.modern_rasterization)
                                        appSettings.rasterization = appSettings.no_rasterization
                                    appSettings.fontName = font.name
                                }
                                function updateIndex() {
                                    for (var i = 0; i < appSettings.filteredFontList.count; i++) {
                                        if (appSettings.filteredFontList.get(i).name === appSettings.fontName) {
                                            currentIndex = i
                                            return
                                        }
                                    }
                                    currentIndex = 0
                                }
                                Connections {
                                    target: appSettings.fontManager
                                    function onTerminalFontChanged() { fontChanger.updateIndex() }
                                    function onFilteredFontListChanged() { fontChanger.updateIndex() }
                                }
                                Component.onCompleted: updateIndex()
                            }

                            Label {
                                text: qsTr("Rendering")
                                enabled: appSettings.fontSource === appSettings.bundled_fonts
                            }
                            ComboBox {
                                Layout.fillWidth: true
                                model: [qsTr("Default"), qsTr("Scanlines"), qsTr("Pixels"), qsTr("Sub-Pixels"), qsTr("Modern")]
                                currentIndex: appSettings.rasterization
                                onActivated: (index) => appSettings.rasterization = index
                                enabled: appSettings.fontSource === appSettings.bundled_fonts
                            }

                            Label { text: qsTr("Size") }
                            RowLayout {
                                Layout.fillWidth: true
                                Slider {
                                    id: fontScalingSlider
                                    Layout.fillWidth: true
                                    from: appSettings.minimumFontScaling
                                    to: appSettings.maximumFontScaling
                                    stepSize: 0.05
                                    value: appSettings.fontScaling
                                    onMoved: appSettings.fontScaling = value
                                }
                                SizedLabel { text: Math.round(fontScalingSlider.value * 100) + "%" }
                            }

                            Label { text: qsTr("Width") }
                            RowLayout {
                                Layout.fillWidth: true
                                Slider {
                                    id: fontWidthSlider
                                    Layout.fillWidth: true
                                    from: 0.5
                                    to: 1.5
                                    stepSize: 0.05
                                    value: appSettings.fontWidth
                                    onMoved: appSettings.fontWidth = value
                                }
                                SizedLabel { text: Math.round(fontWidthSlider.value * 100) + "%" }
                            }

                            Label { text: qsTr("Line spacing") }
                            RowLayout {
                                Layout.fillWidth: true
                                Slider {
                                    id: lineSpacingSlider
                                    Layout.fillWidth: true
                                    from: 0
                                    to: 1
                                    stepSize: 0.01
                                    value: appSettings.lineSpacing
                                    onMoved: appSettings.lineSpacing = value
                                }
                                SizedLabel { text: Math.round(lineSpacingSlider.value * 100) + "%" }
                            }

                            Label { text: qsTr("Cursor") }
                            CheckBox {
                                text: qsTr("Blinking")
                                checked: appSettings.blinkingCursor
                                onToggled: appSettings.blinkingCursor = checked
                            }
                        }
                    }

                    SettingsSection {
                        title: qsTr("Screen")
                        Layout.fillWidth: true
                        GridLayout {
                            Layout.fillWidth: true
                            columns: 2
                            columnSpacing: 10

                            Label {
                                text: qsTr("Brightness")
                                Layout.preferredWidth: 150
                            }
                            SimpleSlider {
                                value: appSettings.brightness
                                onValueChanged: appSettings.brightness = value
                            }
                            Label { text: qsTr("Contrast") }
                            SimpleSlider {
                                value: appSettings.contrast
                                onValueChanged: appSettings.contrast = value
                            }
                            Label { text: qsTr("Margin") }
                            SimpleSlider {
                                value: appSettings._margin
                                onValueChanged: appSettings._margin = value
                            }
                            Label {
                                text: qsTr("Opacity")
                                visible: !appSettings.isMacOS
                            }
                            SimpleSlider {
                                visible: !appSettings.isMacOS
                                value: appSettings.windowOpacity
                                onValueChanged: appSettings.windowOpacity = value
                            }
                        }
                    }

                    SettingsSection {
                        title: qsTr("Effects")
                        Layout.fillWidth: true
                        ColumnLayout {
                            Layout.fillWidth: true
                            CheckableSlider {
                                name: qsTr("Bloom")
                                onNewValue: function(newValue) { appSettings.bloom = newValue }
                                value: appSettings.bloom
                            }
                            CheckableSlider {
                                name: qsTr("Burn-in")
                                onNewValue: function(newValue) { appSettings.burnIn = newValue }
                                value: appSettings.burnIn
                            }
                            CheckableSlider {
                                name: qsTr("Static noise")
                                onNewValue: function(newValue) { appSettings.staticNoise = newValue }
                                value: appSettings.staticNoise
                            }
                            CheckableSlider {
                                name: qsTr("Jitter")
                                onNewValue: function(newValue) { appSettings.jitter = newValue }
                                value: appSettings.jitter
                            }
                            CheckableSlider {
                                name: qsTr("Glow line")
                                onNewValue: function(newValue) { appSettings.glowingLine = newValue }
                                value: appSettings.glowingLine
                            }
                            CheckableSlider {
                                name: qsTr("Flickering")
                                onNewValue: function(newValue) { appSettings.flickering = newValue }
                                value: appSettings.flickering
                            }
                            CheckableSlider {
                                name: qsTr("Horizontal sync")
                                onNewValue: function(newValue) { appSettings.horizontalSync = newValue }
                                value: appSettings.horizontalSync
                            }
                            CheckableSlider {
                                name: qsTr("RGB shift")
                                onNewValue: function(newValue) { appSettings.rgbShift = newValue }
                                value: appSettings.rgbShift
                            }
                            CheckableSlider {
                                name: qsTr("Ambient light")
                                onNewValue: function(newValue) { appSettings.ambientLight = newValue }
                                value: appSettings.ambientLight
                            }
                        }
                    }

                    SettingsSection {
                        title: qsTr("Screen shape and frame")
                        Layout.fillWidth: true
                        ColumnLayout {
                            Layout.fillWidth: true
                            CheckableSlider {
                                name: qsTr("Curvature")
                                onNewValue: function(newValue) { appSettings.screenCurvature = newValue }
                                value: appSettings.screenCurvature
                            }
                            GridLayout {
                                Layout.fillWidth: true
                                columns: 2
                                columnSpacing: 10
                                Label {
                                    text: qsTr("Corner radius")
                                    Layout.preferredWidth: 150
                                }
                                SimpleSlider {
                                    value: appSettings._screenRadius
                                    onValueChanged: appSettings._screenRadius = value
                                }
                                Label { text: qsTr("Frame size") }
                                SimpleSlider {
                                    value: appSettings._frameSize
                                    onValueChanged: appSettings._frameSize = value
                                }
                            }
                            CheckableSlider {
                                name: qsTr("Frame shininess")
                                onNewValue: function(newValue) { appSettings._frameShininess = newValue }
                                value: appSettings._frameShininess
                            }
                            ColorButton {
                                name: qsTr("Frame")
                                Layout.fillWidth: true
                                Layout.preferredHeight: 40
                                onColorSelected: (color) => appSettings._frameColor = color
                                color: appSettings._frameColor
                            }
                        }
                    }

                    SettingsSection {
                        title: qsTr("Performance")
                        Layout.fillWidth: true
                        GridLayout {
                            Layout.fillWidth: true
                            columns: 3
                            columnSpacing: 10

                            Label {
                                text: qsTr("Effects FPS")
                                Layout.preferredWidth: 150
                            }
                            Slider {
                                id: effectsFpsSlider
                                Layout.fillWidth: true
                                from: 5
                                to: 1
                                stepSize: 1
                                value: appSettings.effectsFrameSkip
                                onMoved: appSettings.effectsFrameSkip = Math.round(value)
                            }
                            SizedLabel { text: Math.round(100 / Math.max(1, Math.round(effectsFpsSlider.value))) + "%" }

                            Label { text: qsTr("Texture quality") }
                            Slider {
                                id: textureSlider
                                Layout.fillWidth: true
                                from: 0.25
                                to: 1
                                stepSize: 0.05
                                value: appSettings.windowScaling
                                onMoved: appSettings.windowScaling = value
                            }
                            SizedLabel { text: Math.round(textureSlider.value * 100) + "%" }

                            Label { text: qsTr("Bloom quality") }
                            Slider {
                                id: bloomQualitySlider
                                Layout.fillWidth: true
                                from: 0.25
                                to: 1
                                stepSize: 0.05
                                value: appSettings.bloomQuality
                                onMoved: appSettings.bloomQuality = value
                            }
                            SizedLabel { text: Math.round(bloomQualitySlider.value * 100) + "%" }

                            Label { text: qsTr("Burn-in quality") }
                            Slider {
                                id: burnInQualitySlider
                                Layout.fillWidth: true
                                from: 0.25
                                to: 1
                                stepSize: 0.05
                                value: appSettings.burnInQuality
                                onMoved: appSettings.burnInQuality = value
                            }
                            SizedLabel { text: Math.round(burnInQualitySlider.value * 100) + "%" }
                        }
                    }
                }
            }
        }
    }

    // A group of settings that folds: only its title shows until clicked. Folded at first.
    component SettingsSection: ColumnLayout {
        property string title
        property bool expanded: false
        default property alias content: body.data
        spacing: 0

        ItemDelegate {
            Layout.fillWidth: true
            focusPolicy: Qt.NoFocus
            text: (parent.expanded ? "\u25BE  " : "\u25B8  ") + parent.title
            font.bold: true
            onClicked: parent.expanded = !parent.expanded
        }
        Frame {
            Layout.fillWidth: true
            visible: parent.expanded
            ColumnLayout {
                id: body
                anchors.left: parent.left
                anchors.right: parent.right
            }
        }
    }

    // DIALOGS ////////////////////////////////////////////////////////////////
    Dialog {
        id: deleteDialog
        parent: Overlay.overlay
        anchors.centerIn: parent
        modal: true
        title: qsTr("Delete profile")
        standardButtons: Dialog.Yes | Dialog.No
        width: 420
        Label {
            width: parent.width
            wrapMode: Text.Wrap
            text: qsTr("Are you sure you want to delete the profile \"%1\"?").arg(appSettings.activeProfileName)
        }
        onAccepted: appSettings.deleteProfile(appSettings.activeProfileName)
    }

    // Unsaved changes, before switching profiles or closing the window (see whenSaved).
    Dialog {
        id: unsavedDialog
        property var pendingAction: null

        parent: Overlay.overlay
        anchors.centerIn: parent
        modal: true
        title: qsTr("Unsaved changes")
        width: 440
        Label {
            width: parent.width
            wrapMode: Text.Wrap
            text: qsTr("Save the changes to the profile \"%1\"?").arg(appSettings.activeProfileName)
        }

        function finish(save) {
            if (save) {
                if (profilesTab.builtin)
                    appSettings.saveActiveProfileAsCopy()
                else
                    appSettings.saveActiveProfile()
            } else {
                appSettings.revertActiveProfile()
            }
            var action = pendingAction
            pendingAction = null
            close()
            if (action)
                action()
        }

        footer: DialogButtonBox {
            Button {
                text: profilesTab.builtin ? qsTr("Save as copy") : qsTr("Save")
                highlighted: true
                DialogButtonBox.buttonRole: DialogButtonBox.AcceptRole
                onClicked: unsavedDialog.finish(true)
            }
            Button {
                text: qsTr("Discard")
                DialogButtonBox.buttonRole: DialogButtonBox.DestructiveRole
                onClicked: unsavedDialog.finish(false)
            }
            Button {
                text: qsTr("Cancel")
                DialogButtonBox.buttonRole: DialogButtonBox.RejectRole
                onClicked: {
                    unsavedDialog.pendingAction = null
                    unsavedDialog.close()
                }
            }
        }
    }

    FileDialog {
        id: importDialog
        title: qsTr("Import a profile")
        nameFilters: [qsTr("Profiles (*.json)")]
        fileMode: FileDialog.OpenFile
        onAccepted: profilesTab.whenSaved(function() {
            profilesTab.errorText = appSettings.importProfile(importDialog.selectedFile)
        })
    }
}
