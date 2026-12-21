import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Window

// carat: the work of others in carat (resources/credits.json): on the left the parts, on the
// right who made the chosen one, where it comes from and the full text of its license.
ApplicationWindow {
    id: creditsWindow
    title: qsTr("Credits")
    readonly property int preferredWidth: 940
    readonly property int preferredHeight: 560
    width: preferredWidth
    height: preferredHeight
    minimumWidth: 560
    minimumHeight: 320
    // Like About: over the terminal and modal (see showDialog).
    flags: Qt.Window | Qt.WindowStaysOnTopHint
    modality: Qt.ApplicationModal

    // As every window on a Mac; not while a hotkey is being recorded.
    Shortcut {
        sequence: "Meta+W"
        enabled: appSettings.isMacOS && !appRoot.recordingShortcut
        onActivated: creditsWindow.close()
    }

    // [{ section, name, by, url, note, license, files }], read once.
    readonly property var items: {
        var list = []
        var data = JSON.parse(configFiles.readText(":/credits.json") || "{}")
        var sections = data.sections || []
        for (var s = 0; s < sections.length; s++) {
            for (var i = 0; i < sections[s].items.length; i++) {
                var item = Object.assign({}, sections[s].items[i])
                item.section = sections[s].title
                list.push(item)
            }
        }
        return list
    }
    property int current: 0
    // The titles of the sections of credits.json, translated.
    readonly property var sectionTitles: ({
        "Terminal engine": qsTr("Terminal engine"),
        "Libraries": qsTr("Libraries"),
        "Fonts": qsTr("Fonts"),
        "Color schemes": qsTr("Color schemes")
    })
    readonly property var item: items.length > 0 ? items[current] : null

    // The list on the left, as a ListModel: a ListView groups only those into sections.
    ListModel { id: listModel }
    Component.onCompleted: {
        for (var i = 0; i < items.length; i++)
            listModel.append({ "name": items[i].name, "section": items[i].section })
    }

    // The texts of its license files, one after the other.
    function licenseText(item) {
        if (!item)
            return ""
        return item.files.map((path) => configFiles.readText(":/" + path)).join("\n\n" + "\u2500".repeat(40) + "\n\n")
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 16
        spacing: 12

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 12

            Frame {
                Layout.preferredWidth: 240
                Layout.fillHeight: true
                padding: 1

                ListView {
                    id: list
                    anchors.fill: parent
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    model: listModel
                    ScrollBar.vertical: ScrollBar { }
                    section.property: "section"
                    section.delegate: Label {
                        required property string section
                        width: ListView.view.width
                        leftPadding: 8
                        topPadding: 8
                        bottomPadding: 2
                        text: creditsWindow.sectionTitles[section] || section
                        font.bold: true
                        opacity: 0.6
                    }
                    delegate: ItemDelegate {
                        required property string name
                        required property int index
                        width: ListView.view.width
                        focusPolicy: Qt.NoFocus
                        text: name
                        highlighted: index === creditsWindow.current
                        onClicked: creditsWindow.current = index
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 4

                Label {
                    Layout.fillWidth: true
                    text: creditsWindow.item ? creditsWindow.item.name : ""
                    font.bold: true
                    font.pixelSize: 18
                    elide: Text.ElideRight
                }
                Label {
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                    text: creditsWindow.item ? creditsWindow.item.by : ""
                }
                Label {
                    Layout.fillWidth: true
                    visible: !!(creditsWindow.item && creditsWindow.item.note)
                    wrapMode: Text.WordWrap
                    opacity: 0.7
                    text: creditsWindow.item && creditsWindow.item.note ? creditsWindow.item.note : ""
                }
                Label {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    textFormat: Text.RichText
                    text: creditsWindow.item ? "<a href=\"%1\">%1</a>".arg(creditsWindow.item.url) : ""
                    onLinkActivated: (link) => Qt.openUrlExternally(link)
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                }
                Label {
                    Layout.fillWidth: true
                    Layout.bottomMargin: 6
                    wrapMode: Text.WordWrap
                    text: creditsWindow.item ? qsTr("License: %1").arg(creditsWindow.item.license) : ""
                }
                ScrollView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    TextArea {
                        readOnly: true
                        wrapMode: TextEdit.Wrap
                        font.family: appSettings.monospaceFont
                        text: creditsWindow.licenseText(creditsWindow.item)
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Item { Layout.fillWidth: true }
            Button {
                text: qsTr("Close")
                onClicked: creditsWindow.close()
            }
        }
    }
}
