import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Carat

// carat: one setting of the settings window: its name (and "?" with the explanation) in a column
// of fixed width, then the controls.
RowLayout {
    id: row
    property alias label: caption.text
    property string help
    default property alias content: field.data

    Layout.fillWidth: true
    Layout.minimumHeight: SettingsMetrics.rowHeight
    spacing: 8

    RowLayout {
        Layout.preferredWidth: SettingsMetrics.labelColumn
        Layout.maximumWidth: SettingsMetrics.labelColumn
        spacing: 6
        Label {
            id: caption
            elide: Text.ElideRight
            Layout.maximumWidth: SettingsMetrics.labelColumn - 22
        }
        HelpMark { help: row.help }
        Item { Layout.fillWidth: true }
    }

    RowLayout {
        id: field
        Layout.fillWidth: true
        Layout.maximumWidth: SettingsMetrics.fieldMaxWidth
        spacing: 8
    }

    Item { Layout.fillWidth: true }
}
