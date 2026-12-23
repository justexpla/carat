import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Window
import Carat

// Shown once, on the first start (see TerminalWindow.qml).
ApplicationWindow {
    id: welcomeWindow
    title: qsTr("Welcome")
    readonly property int preferredWidth: 640
    readonly property int preferredHeight: 450
    width: preferredWidth
    height: preferredHeight
    minimumWidth: 560
    minimumHeight: 430
    // As the settings (see SettingsWindow.qml).
    flags: Qt.Window | Qt.WindowStaysOnTopHint
    modality: Qt.ApplicationModal

    readonly property var globalShortcut: appRoot.globalShortcut
    readonly property var sequences: appSettings.hotkeyList.sequences
    readonly property bool lastPage: pages.currentIndex === pages.count - 1
    // Esc and Enter belong to the hotkey being recorded, or to the question about it.
    readonly property bool keysFree: !appRoot.recordingShortcut && !hotkeyDialog.visible
    // "Ctrl+Shift+A/D" if only the last character differs.
    readonly property string themeKeys: {
        var keys = [sequences.previousProfile, sequences.nextProfile]
            .filter((sequence) => sequence).map((sequence) => globalShortcut.displayText(sequence))
        if (keys.length === 2 && keys[0].slice(0, -1) === keys[1].slice(0, -1))
            return keys[0] + "/" + keys[1].slice(-1)
        return keys.join(" / ")
    }

    onClosing: {
        appRoot.showWindow()
    }

    function next() {
        if (lastPage)
            close()
        else
            pages.currentIndex++
    }

    // For ShortcutButton, as in the settings.
    function assignHotkey(id, sequence) {
        hotkeyDialog.assign(id, sequence)
    }

    HotkeyDialog { id: hotkeyDialog }

    Shortcut {
        sequences: appSettings.isMacOS ? ["Esc", "Meta+W"] : ["Esc"]
        enabled: welcomeWindow.keysFree
        onActivated: welcomeWindow.close()
    }
    Shortcut {
        sequences: ["Return", "Enter"]
        enabled: welcomeWindow.keysFree
        onActivated: welcomeWindow.next()
    }

    component Title: Label {
        Layout.fillWidth: true
        font.pixelSize: SettingsMetrics.titleSize
        font.bold: true
        wrapMode: Text.WordWrap
    }
    component Description: Label {
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        opacity: 0.7
    }

    // A look to choose, with a screenshot of its profile.
    component LookButton: AbstractButton {
        id: look
        property string profile
        property url screenshot

        Layout.fillWidth: true
        Layout.preferredWidth: 1 // both alike
        checked: appSettings.activeProfileName === profile
        onClicked: appSettings.activateProfile(profile)

        contentItem: ColumnLayout {
            spacing: 8
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: (width - 6) * 504 / 760 + 6
                radius: 4
                color: look.checked ? palette.highlight : "transparent"
                border.width: 1
                border.color: look.checked || look.hovered || look.visualFocus ? palette.highlight : "transparent"
                Image {
                    anchors.fill: parent
                    anchors.margins: 3
                    source: look.screenshot
                    smooth: true
                    mipmap: true
                }
            }
            Label {
                Layout.alignment: Qt.AlignHCenter
                text: look.text
                font.bold: look.checked
            }
        }
        HoverHandler { cursorShape: Qt.PointingHandCursor }
    }

    component Feature: RowLayout {
        property alias title: titleLabel.text
        property alias text: textLabel.text
        Layout.fillWidth: true
        spacing: 12
        Label {
            id: titleLabel
            Layout.preferredWidth: 140
            Layout.alignment: Qt.AlignTop
            font.bold: true
        }
        Label {
            id: textLabel
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
        }
    }

    component HotkeyLine: RowLayout {
        property alias title: nameLabel.text
        property alias keys: keysLabel.text
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        Label {
            id: nameLabel
            Layout.fillWidth: true
            elide: Text.ElideRight
        }
        Label {
            id: keysLabel
            font.bold: true
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 20
        spacing: 14

        StackLayout {
            id: pages
            Layout.fillWidth: true
            Layout.fillHeight: true

            // HOTKEY /////////////////////////////////////////////////////////
            ColumnLayout {
                spacing: 10
                Image {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: 112
                    Layout.preferredHeight: 112
                    source: "qrc:/icons/carat-256.png"
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                    mipmap: true
                }
                Title {
                    horizontalAlignment: Text.AlignHCenter
                    text: qsTr("Welcome to carat")
                }
                Description {
                    horizontalAlignment: Text.AlignHCenter
                    text: qsTr("A drop-down terminal with tabs, workspaces and themes.")
                }
                RowLayout {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.topMargin: 14
                    spacing: 10
                    Button {
                        readonly property string keys: portalButton.visible
                            ? welcomeWindow.globalShortcut.portalTrigger
                            : welcomeWindow.globalShortcut.displayText(welcomeWindow.sequences.toggle)
                        Layout.minimumWidth: 200
                        text: keys !== "" ? qsTr("Show / hide: %1").arg(keys) : qsTr("Show / hide")
                        onClicked: appRoot.toggleWindow()
                    }
                    ShortcutButton {
                        visible: !portalButton.visible
                        hotkeyId: "toggle"
                        caption: qsTr("Set another hotkey...")
                        dialogOwner: welcomeWindow
                    }
                    Button {
                        id: portalButton
                        visible: ["portal", "none"].includes(welcomeWindow.globalShortcut.backend)
                        enabled: welcomeWindow.globalShortcut.canConfigure
                        text: qsTr("Set another hotkey...")
                        onClicked: welcomeWindow.globalShortcut.configure()
                    }
                }
                Description {
                    // "⌃`" is hard to make out.
                    visible: appSettings.isMacOS && welcomeWindow.sequences.toggle === "Ctrl+`"
                    horizontalAlignment: Text.AlignHCenter
                    text: qsTr("Control and the key under Esc")
                }
                Label {
                    Layout.fillWidth: true
                    visible: text !== ""
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    color: "#e05050"
                    text: welcomeWindow.globalShortcut.errorString
                }
                SettingCheck {
                    visible: appRoot.autostart.supported
                    Layout.fillWidth: false
                    Layout.alignment: Qt.AlignHCenter
                    text: qsTr("Start on login")
                    help: qsTr("Starts hidden; the hotkey shows it.")
                    checked: appRoot.autostart.enabled
                    onToggled: {
                        appRoot.autostart.enabled = checked
                        checked = Qt.binding(() => appRoot.autostart.enabled)
                    }
                }
                Item { Layout.fillHeight: true }
            }

            // LOOK ///////////////////////////////////////////////////////////
            ColumnLayout {
                spacing: 12
                Title { text: qsTr("Choose the look") }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 16
                    LookButton {
                        profile: "Emerald"
                        screenshot: "qrc:/images/welcome/retro.jpg"
                        text: qsTr("Retro computer")
                    }
                    LookButton {
                        profile: "Onyx"
                        screenshot: "qrc:/images/welcome/classic.jpg"
                        text: qsTr("Classic")
                    }
                }
                HotkeyLine {
                    visible: welcomeWindow.themeKeys !== ""
                    title: qsTr("Switch theme")
                    keys: welcomeWindow.themeKeys
                }
                Description {
                    text: qsTr("All themes are in Settings, Profiles. Any of them can have a hotkey of its own.")
                }
                Item { Layout.fillHeight: true }
            }

            // FEATURES ///////////////////////////////////////////////////////
            ColumnLayout {
                spacing: 10
                Title { text: qsTr("What else is there") }
                Feature {
                    title: qsTr("Workspaces")
                    text: qsTr("Keep work and personal projects apart: each workspace has its own tabs.")
                }
                Feature {
                    title: qsTr("Window")
                    text: qsTr("At the top or the bottom of the screen, of any size. Customizable tabs.")
                }
                Feature {
                    title: qsTr("Profiles")
                    text: qsTr("A theme for every mood or task.")
                }
                Feature {
                    title: qsTr("Notifications")
                    text: qsTr("Get system notifications from commands in the terminal.")
                }
                Feature {
                    title: qsTr("Hotkeys")
                    text: qsTr("Customizable keys for the main functions.")
                }
                Rectangle {
                    Layout.fillWidth: true
                    Layout.topMargin: 4
                    Layout.bottomMargin: 4
                    implicitHeight: 1
                    color: palette.text
                    opacity: 0.2
                }
                GridLayout {
                    Layout.fillWidth: true
                    columns: 2
                    columnSpacing: 28
                    rowSpacing: 6
                    Repeater {
                        model: ["newTab", "copy", "paste", "find", "settings", "quit", "theme"]
                               .filter((id) => id === "theme" ? welcomeWindow.themeKeys : welcomeWindow.sequences[id])
                        delegate: HotkeyLine {
                            required property string modelData
                            readonly property bool theme: modelData === "theme"
                            title: theme ? qsTr("Switch theme") : appSettings.hotkeyList.actionTitle(modelData)
                            keys: theme ? welcomeWindow.themeKeys
                                        : welcomeWindow.globalShortcut.displayText(welcomeWindow.sequences[modelData])
                        }
                    }
                }
                Description {
                    visible: !welcomeWindow.sequences.settings
                    text: qsTr("The settings are in the menu ☰ next to the tabs.")
                }
                Item { Layout.fillHeight: true }
            }
        }

        Item {
            Layout.fillWidth: true
            implicitHeight: buttons.implicitHeight

            PageIndicator {
                anchors.centerIn: parent
                count: pages.count
                currentIndex: pages.currentIndex
                // The dots of the style do not show on dark themes.
                delegate: Rectangle {
                    required property int index
                    implicitWidth: 7
                    implicitHeight: 7
                    radius: width / 2
                    color: palette.text
                    opacity: index === pages.currentIndex ? 0.9 : 0.3
                }
            }
            RowLayout {
                id: buttons
                anchors.fill: parent
                spacing: 8
                Button {
                    visible: !welcomeWindow.lastPage
                    text: qsTr("Skip")
                    onClicked: welcomeWindow.close()
                }
                Item { Layout.fillWidth: true }
                Button {
                    visible: pages.currentIndex > 0
                    text: qsTr("Back")
                    onClicked: pages.currentIndex--
                }
                Button {
                    text: welcomeWindow.lastPage ? qsTr("Start") : qsTr("Next")
                    highlighted: true
                    onClicked: welcomeWindow.next()
                }
            }
        }
    }
}
