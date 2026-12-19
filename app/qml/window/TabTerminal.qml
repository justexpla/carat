import QtQuick
import Carat

// carat: the terminal of one tab, created only once the tab is first shown. Until then the tab
// is just its name and folder (e.g. tabs restored from the session, or in other workspaces), so
// many tabs cost nothing at startup. Once started, the terminal lives on in the background.
Item {
    id: slot

    property bool started: false
    property string initialWorkDir: ""
    property string contentsFile: ""
    property bool isActive: false

    readonly property string title: loader.item ? loader.item.title : ""
    readonly property size terminalSize: loader.item ? loader.item.terminalSize : Qt.size(0, 0)
    readonly property int progressState: loader.item ? loader.item.progressState : 0
    readonly property int progressValue: loader.item ? loader.item.progressValue : -1

    signal sessionFinished()
    signal notificationClicked()
    signal outputActivity()
    signal bell()
    signal findFinished(bool found, int index, int total)
    // The terminal was just created (it may need the keyboard focus).
    signal terminalLoaded()

    function find(text, direction) {
        if (loader.item)
            loader.item.find(text, direction)
    }

    function clearFind() {
        if (loader.item)
            loader.item.clearFind()
    }

    function activate() {
        if (loader.item)
            loader.item.activate()
    }

    // Only a started terminal has new text to save.
    function saveContents(path) {
        return loader.item ? loader.item.saveContents(path) : false
    }

    // Empty until started: the tab keeps the folder it was saved with.
    function currentDir() {
        return loader.item ? loader.item.currentDir() : ""
    }

    Loader {
        id: loader
        anchors.fill: parent
        active: slot.started
        sourceComponent: TerminalContainer {
            initialWorkDir: slot.initialWorkDir
            contentsFile: slot.contentsFile
            isActive: slot.isActive
            onSessionFinished: slot.sessionFinished()
            onNotificationClicked: slot.notificationClicked()
            onOutputActivity: slot.outputActivity()
            onBell: slot.bell()
            onFindFinished: (found, index, total) => slot.findFinished(found, index, total)
        }
        onLoaded: slot.terminalLoaded()
    }
}
