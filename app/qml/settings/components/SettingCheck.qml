import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Carat

// carat: a setting that is on or off, with "?" for its explanation. indented: depends on the
// setting above it.
RowLayout {
    id: row
    property alias text: box.text
    property alias checked: box.checked
    property string help
    property bool indented: false
    signal toggled()

    Layout.fillWidth: true
    Layout.minimumHeight: SettingsMetrics.rowHeight
    Layout.leftMargin: indented ? SettingsMetrics.indent : 0
    spacing: 6

    CheckBox {
        id: box
        leftPadding: 0
        onToggled: row.toggled()
    }
    HelpMark { help: row.help }
    Item { Layout.fillWidth: true }
}
