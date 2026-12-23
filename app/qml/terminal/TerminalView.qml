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

import Carat

import "../utils.js" as Utils

Item{
    id: terminalContainer
    signal sessionFinished()
    // A desktop notification of this terminal was clicked.
    signal notificationClicked()
    // Progress reported by the program (see Terminal.progressState).
    readonly property int progressState: terminalItem.progressState
    readonly property int progressValue: terminalItem.progressValue
    signal outputActivity()
    signal bell()

    property size virtualResolution: Qt.size(terminalItem.totalWidth, terminalItem.totalHeight)
    property alias mainTerminal: terminalItem

    property ShaderEffectSource mainSource: terminalItemSource
    property BurnInEffect burnInEffect: burnInEffect
    property real fontWidth: 1.0
    property real screenScaling: 1.0
    property real scaleTexture: 1.0
    property alias title: terminalItem.title
    // Folder the shell starts in; empty means the folder carat was started from.
    property string initialWorkDir: ""
    // The saved text of the tab (see TerminalTabs.saveContents()); empty for none.
    property string contentsFile: ""

    function saveContents(path) {
        return terminalItem.saveContents(path)
    }

    // Folder of the program in the foreground (usually the shell); empty if unknown.
    function currentDir() {
        return terminalItem.currentDir()
    }
    property bool isActive: false

    // SEARCH (find bar) ///////////////////////////////////////////////////////
    // index: number of the match counted from the bottom (1 = the lowest); total: all matches.
    signal findFinished(bool found, int index, int total)

    // Simple: plain text, Latin letters in any case. Advanced (the find bar's options): case,
    // regular expressions, whole words. direction: -1 up (older), 1 down, 0 refine.
    function find(text, direction) {
        var flags = 0
        if (appSettings.findAdvanced) {
            flags = Terminal.FindAdvanced
            if (appSettings.findMatchCase) flags |= Terminal.FindMatchCase
            if (appSettings.findRegex) flags |= Terminal.FindRegex
            if (appSettings.findWholeWords) flags |= Terminal.FindWholeWords
        }
        terminalItem.find(text, direction, flags)
    }

    function clearFind() {
        terminalItem.clearFind()
    }

    property size terminalSize: terminalItem.terminalSize

    // The actions of the window go to the current terminal.
    Connections {
        target: copyAction
        enabled: terminalContainer.isActive
        function onTriggered() { terminalItem.copyClipboard() }
    }
    Connections {
        target: pasteAction
        enabled: terminalContainer.isActive
        function onTriggered() { terminalItem.pasteClipboard() }
    }

    // The sources of the effects are redrawn when the terminal changes its size or its font.
    onWidthChanged: terminalItem.update()
    onHeightChanged: terminalItem.update()
    Connections {
        target: appSettings
        function onFontScalingChanged() { terminalItem.update() }
        function onFontWidthChanged() { terminalItem.update() }
    }

    Terminal {
        id: terminalItem

        property int textureResolutionScale: appSettings.lowResolutionFont ? Screen.devicePixelRatio : 1
        property int margin: appSettings.margin / screenScaling
        property int totalWidth: Math.floor(parent.width / (screenScaling * fontWidth))
        property int totalHeight: Math.floor(parent.height / screenScaling)

        property int rawWidth: totalWidth - 2 * margin
        property int rawHeight: totalHeight - 2 * margin

        textureSize: Qt.size(width / textureResolutionScale, height / textureResolutionScale)

        width: ensureMultiple(rawWidth, Screen.devicePixelRatio)
        height: ensureMultiple(rawHeight, Screen.devicePixelRatio)

        /** Ensure size is a multiple of factor. This is needed for pixel perfect scaling on highdpi screens. */
        function ensureMultiple(size, factor) {
            return Math.round(size / factor) * factor;
        }

        blinkingCursor: appSettings.blinkingCursor
        colorScheme: appSettings.colorScheme
        historySize: appSettings.scrollbackLines
        darkAppearance: appSettings.backgroundColor.hslLightness < 0.5
        notificationsEnabled: appSettings.desktopNotifications
        onNotificationClicked: terminalContainer.notificationClicked()
        onOutputActivity: terminalContainer.outputActivity()
        confirmUnsafePaste: appSettings.confirmUnsafePaste
        drawBoxCharacters: appSettings.drawBoxCharacters
        optionAsAlt: appSettings.optionAsAlt
        compressHistory: appSettings.compressHistory
        scrollKeys: ["scrollPageUp", "scrollPageDown", "scrollTop", "scrollBottom"]
                    .map((id) => appSettings.hotkeyList.sequences[id])
        restoreContentsFrom: appSettings.restoreTabContents && appSettings.saveSession ? terminalContainer.contentsFile : ""
        onUnsafePaste: (text) => pasteDialog.ask(text)
        onBell: terminalContainer.bell()

        onFinished: terminalContainer.sessionFinished()
        onFindFinished: (found, index, total) => terminalContainer.findFinished(found, index, total)

        function handleFontChanged(fontFamily, pixelSize, lineSpacing, screenScaling, fontWidth, fallbackFontFamily, lowResolutionFont) {
            terminalItem.lineSpacing = lineSpacing;
            terminalItem.antialiasText = !lowResolutionFont;
            terminalItem.smooth = !lowResolutionFont;
            terminalItem.enableBold = !lowResolutionFont;
            terminalItem.enableItalic = !lowResolutionFont;

            terminalItem.font = Qt.font({
                family: fontFamily,
                pixelSize: pixelSize
            });

            terminalContainer.fontWidth = fontWidth;
            terminalContainer.screenScaling = screenScaling;
            scaleTexture = Math.max(1.0, Math.floor(screenScaling * appSettings.windowScaling));
        }

        Connections {
            target: appSettings
            function onWindowScalingChanged() {
                scaleTexture = Math.max(1.0, Math.floor(terminalContainer.screenScaling * appSettings.windowScaling));
            }
        }

        function startSession() {
            // Retrieve the variable set in main.cpp if arguments are passed.
            if (defaultCmd) {
                terminalItem.shellProgram = defaultCmd;
                terminalItem.shellArguments = defaultCmdArgs || [];
            } else if (appSettings.useCustomCommand && appSettings.customCommand.trim() !== "") {
                var args = Utils.tokenizeCommandLine(appSettings.customCommand);
                terminalItem.shellProgram = args[0];
                terminalItem.shellArguments = args.slice(1);
            } else {
                // A shell that is gone falls back to $SHELL (see PtyProcess::start).
                var shell = appSettings.shellProgram || shells.systemShell;
                terminalItem.shellProgram = shell;
                // On macOS always a login shell, as in its other terminals: that is where PATH is set.
                terminalItem.shellArguments = appSettings.loginShell || appSettings.isMacOS
                        ? shells.loginArguments(shell) : [];
            }

            // A shell does not start in a folder that is gone (e.g. a restored tab of a deleted
            // or renamed folder): fall back to the start folder, then to home.
            var candidates = [terminalContainer.initialWorkDir, workdir, homeDir]
            for (var i = 0; i < candidates.length; i++) {
                if (configFiles.dirExists(candidates[i])) {
                    terminalItem.initialWorkingDirectory = candidates[i];
                    break;
                }
            }

            terminalItem.startShellProgram();
            forceActiveFocus();
        }
        Component.onCompleted: {
            if (appSettings.availableColorSchemes.length === 0) {
                var schemes = []
                for (var i = 0; i < terminalItem.availableColorSchemes.length; i++)
                    schemes.push(terminalItem.availableColorSchemes[i])
                appSettings.availableColorSchemes = schemes
            }
            appSettings.fontManager.terminalFontChanged.connect(handleFontChanged);
            appSettings.fontManager.refresh()
            startSession();
        }
        Component.onDestruction: {
            appSettings.fontManager.terminalFontChanged.disconnect(handleFontChanged);
        }
    }

    // Pasting text with line breaks into a shell without bracketed paste runs it at once.
    Dialog {
        id: pasteDialog
        property string pending: ""

        function ask(text) {
            pending = text
            open()
        }

        parent: Overlay.overlay
        anchors.centerIn: parent
        modal: true
        title: qsTr("Paste and run?")
        standardButtons: Dialog.Ok | Dialog.Cancel

        ColumnLayout {
            anchors.fill: parent
            // Enter pastes, Esc cancels.
            Label {
                id: pasteQuestion
                focus: true
                Layout.preferredWidth: 440
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                text: qsTr("The text has line breaks: the shell will run it right away.")
                Keys.onReturnPressed: pasteDialog.accept()
                Keys.onEnterPressed: pasteDialog.accept()
            }
            Label {
                Layout.preferredWidth: 440
                Layout.fillWidth: true
                font.family: appSettings.monospaceFont
                elide: Text.ElideRight
                maximumLineCount: 8
                text: pasteDialog.pending
                opacity: 0.8
            }
        }

        onOpened: pasteQuestion.forceActiveFocus()
        onAccepted: terminalItem.pasteConfirmed(pending)
        onClosed: {
            pending = ""
            terminalItem.forceActiveFocus()
        }
    }

    // Files dropped from a file manager: their paths, quoted for the shell; other things as text.
    DropArea {
        anchors.fill: parent
        function shellQuote(path) {
            return /^[A-Za-z0-9_@%+=:,.\/-]+$/.test(path) ? path : "'" + path.replace(/'/g, "'\\''") + "'"
        }
        onDropped: (drop) => {
            if (drop.hasUrls) {
                var parts = []
                for (var i = 0; i < drop.urls.length; i++) {
                    var url = drop.urls[i].toString()
                    parts.push(url.startsWith("file://")
                               ? shellQuote(decodeURIComponent(url.substring(7)))
                               : url)
                }
                terminalItem.pasteConfirmed(parts.join(" ") + " ")
            } else if (drop.hasText) {
                terminalItem.paste(drop.text)
            }
            drop.accept(Qt.CopyAction)
            terminalItem.forceActiveFocus()
        }
    }

    Component {
        id: shortContextMenu
        ShortContextMenu { }
    }

    Component {
        id: fullContextMenu
        FullContextMenu { }
    }

    Loader {
        id: menuLoader
        sourceComponent: appSettings.isMacOS ? shortContextMenu : fullContextMenu
    }
    property alias contextmenu: menuLoader.item

    MouseArea {
        property real margin: appSettings.margin
        property real frameSize: appSettings.frameSize * terminalWindow.normalizedWindowScale

        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        anchors.fill: parent
        cursorShape: terminalItem.cursorShape
        // Moves without a button: links under Ctrl (Command on macOS), and programs that follow the mouse.
        hoverEnabled: true
        // carat: scrolling proportional to the movement, for mouse wheels and touchpads alike.
        // A touchpad sends many tiny deltas (1-2 units, where a wheel step is 120), and the
        // terminal widget turned each of them into at least one whole line. Here every delta
        // becomes a fraction of lines (lines per wheel step / 120 per unit, as in VTE), the
        // fractions add up, and the widget only gets whole lines, in the units it understands.
        property real pendingScrollLines: 0

        onWheel: function(wheel) {
            if (wheel.modifiers & (appSettings.isMacOS ? Qt.MetaModifier : Qt.ControlModifier)) {
               wheel.angleDelta.y > 0 ? zoomIn.trigger() : zoomOut.trigger();
                return;
            }

            var lines = wheel.angleDelta.y / 120 * appSettings.scrollLinesPerWheelStep;
            if (lines === 0)
                return;
            // A change of direction drops what was left over from the other one.
            if (pendingScrollLines !== 0 && (lines > 0) !== (pendingScrollLines > 0))
                pendingScrollLines = 0;
            pendingScrollLines += lines;

            // Programs that handle the mouse themselves get one wheel event per wheel step.
            var usesMouse = terminalItem.terminalUsesMouse;
            var unit = usesMouse ? appSettings.scrollLinesPerWheelStep : 1;
            var steps = Math.trunc(pendingScrollLines / unit);
            if (steps === 0)
                return;
            pendingScrollLines -= steps * unit;

            if (usesMouse) {
                var coord = correctDistortion(wheel.x, wheel.y);
                terminalItem.mouseWheel(coord.x, coord.y, steps, wheel.modifiers);
            } else {
                // History, or arrow keys on the alternate screen (less, man). Up is negative.
                terminalItem.scrollLines(-steps);
            }
        }
        onPressed: function(mouse) {
            terminalItem.forceActiveFocus()
            if ((!terminalItem.terminalUsesMouse || mouse.modifiers & Qt.ShiftModifier) && mouse.button == Qt.RightButton) {
                contextmenu.popup();
            } else {
                var coord = correctDistortion(mouse.x, mouse.y);
                terminalItem.mousePress(coord.x, coord.y, mouse.button, mouse.modifiers)
            }
        }
        onReleased: function(mouse) {
            var coord = correctDistortion(mouse.x, mouse.y);
            terminalItem.mouseRelease(coord.x, coord.y, mouse.button, mouse.modifiers);
        }
        onPositionChanged: function(mouse) {
            var coord = correctDistortion(mouse.x, mouse.y);
            terminalItem.mouseMove(coord.x, coord.y, mouse.buttons, mouse.modifiers);
        }

        function correctDistortion(x, y) {
            x = (x - margin) / width;
            y = (y - margin) / height;

            x = x * (1 + frameSize * 2) - frameSize;
            y = y * (1 + frameSize * 2) - frameSize;

            var cc = Qt.size(0.5 - x, 0.5 - y);
            var distortion = (cc.height * cc.height + cc.width * cc.width)
                    * appSettings.screenCurvature * appSettings.screenCurvatureSize
                    * terminalWindow.normalizedWindowScale;

            return Qt.point((x - cc.width  * (1+distortion) * distortion) * (terminalItem.totalWidth),
                           (y - cc.height * (1+distortion) * distortion) * (terminalItem.totalHeight))
        }
    }
    ShaderEffectSource{
        id: terminalItemSource
        sourceItem: terminalItem
        hideSource: true
        wrapMode: ShaderEffectSource.Repeat
        visible: false
        textureSize: Qt.size(terminalItem.totalWidth * scaleTexture, terminalItem.totalHeight * scaleTexture)
        sourceRect: Qt.rect(-terminalItem.margin, -terminalItem.margin, terminalItem.totalWidth, terminalItem.totalHeight)
    }

    Item {
        id: burnInContainer

        property int burnInScaling: scaleTexture * appSettings.burnInQuality

        width: Math.round(appSettings.lowResolutionFont
               ? terminalItem.totalWidth * Math.max(1, burnInScaling)
               : terminalItem.totalWidth * scaleTexture * appSettings.burnInQuality)

        height: Math.round(appSettings.lowResolutionFont
                ? terminalItem.totalHeight * Math.max(1, burnInScaling)
                : terminalItem.totalHeight * scaleTexture * appSettings.burnInQuality)


        BurnInEffect {
            id: burnInEffect
        }
    }
}
