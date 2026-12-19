import QtQuick
import QtQuick.Controls

// carat: a ComboBox of the settings. A new model resets a ComboBox to its first choice, and the
// texts of the choices change with the language: then the box goes back to the chosen one.
ComboBox {
    id: box
    // The index of the current choice, bound to the setting.
    property int selected: 0
    currentIndex: selected

    Connections {
        target: translator
        function onLanguageChanged() {
            Qt.callLater(() => box.currentIndex = Qt.binding(() => box.selected))
        }
    }
}
