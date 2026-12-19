pragma Singleton
import QtQuick

// carat: sizes shared by the pages of the settings window, so that their columns line up.
QtObject {
    // Every setting takes the same height, whatever its control.
    readonly property int rowHeight: 28
    // Names of the settings.
    readonly property int labelColumn: 190
    // Controls do not stretch wider than this on a wide window.
    readonly property int fieldMaxWidth: 420
    // A setting that depends on the one above it.
    readonly property int indent: 26
    // The list of sections or profiles on the left.
    readonly property int listWidth: 190
    // Title of a page.
    readonly property int titleSize: 18
}
