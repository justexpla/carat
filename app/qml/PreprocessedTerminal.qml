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

import QtQuick 2.2
import QtQuick.Controls 2.0

import QMLTermWidget 2.0

import "menus"
import "utils.js" as Utils

Item{
    id: terminalContainer
    signal sessionFinished()

    property size virtualResolution: Qt.size(kterminal.totalWidth, kterminal.totalHeight)
    property alias mainTerminal: kterminal

    property ShaderEffectSource mainSource: kterminalSource
    property BurnInEffect burnInEffect: burnInEffect
    property real fontWidth: 1.0
    property real screenScaling: 1.0
    property real scaleTexture: 1.0
    property alias title: ksession.title
    // Folder the shell starts in; empty means the folder carat was started from.
    property string initialWorkDir: ""

    // Folder of the program in the foreground (usually the shell); empty if unknown.
    function currentDir() {
        return ksession.currentDir
    }
    property alias kterminal: kterminal
    property bool isActive: false

    // SEARCH (find bar) ///////////////////////////////////////////////////////
    // The current match, in lines from the top of the history; null when there is none.
    property var findMatch: null
    property string findHighlightPattern: ""
    // index: number of the match counted from the bottom (1 = the lowest); total: all matches.
    signal findFinished(bool found, int index, int total)

    // Plain text, case-insensitive. direction: -1 up (older), 1 down, 0 refine the current match.
    function find(text, direction) {
        if (text === "") {
            clearFind()
            return
        }
        var pattern = "(?i)" + text.replace(/[.*+?^${}()|[\]\\]/g, "\\$&")
        if (pattern !== findHighlightPattern) {
            findHighlightPattern = pattern
            kterminal.setFindHighlight(pattern)
        }

        var column, line, forwards
        if (findMatch && direction === 1) {
            column = findMatch.endColumn + 1; line = findMatch.endLine; forwards = true
        } else if (findMatch && direction === -1) {
            column = findMatch.startColumn; line = findMatch.startLine; forwards = false
        } else if (findMatch) {
            // Searching up from just after the start keeps the current match if it still fits.
            column = findMatch.startColumn + 1; line = findMatch.startLine; forwards = false
        } else {
            var start = kterminal.findStartPosition()
            column = start.x; line = start.y; forwards = direction === 1
        }
        ksession.search(pattern, line, column, forwards)
    }

    function clearFind() {
        findMatch = null
        findHighlightPattern = ""
        kterminal.clearFindMatch()
    }

    property size terminalSize: kterminal.terminalSize
    property size fontMetrics: kterminal.fontMetrics

    // Manage copy and paste
    Connections {
        target: copyAction

        onTriggered: {
            if (terminalContainer.isActive) {
                kterminal.copyClipboard()
            }
        }
    }
    Connections {
        target: pasteAction

        onTriggered: {
            if (terminalContainer.isActive) {
                kterminal.pasteClipboard()
            }
        }
    }

    //When settings are updated sources need to be redrawn.
    Connections {
        target: appSettings

        onFontScalingChanged: {
            terminalContainer.updateSources()
        }

        onFontWidthChanged: {
            terminalContainer.updateSources()
        }
    }
    Connections {
        target: terminalContainer

        onWidthChanged: {
            terminalContainer.updateSources()
        }

        onHeightChanged: {
            terminalContainer.updateSources()
        }
    }

    function updateSources() {
        kterminal.update()
    }

    QMLTermWidget {
        id: kterminal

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

        fullCursorHeight: true
        blinkingCursor: appSettings.blinkingCursor

        colorScheme: appSettings.colorScheme

        session: QMLTermSession {
            id: ksession

            onFinished: {
                terminalContainer.sessionFinished()
            }

            onMatchFound: function(startColumn, startLine, endColumn, endLine) {
                terminalContainer.findMatch = { startColumn: startColumn, startLine: startLine,
                                                endColumn: endColumn, endLine: endLine }
                kterminal.showFindMatch(startColumn, startLine, endColumn, endLine)
                var count = kterminal.findMatchCount(terminalContainer.findHighlightPattern, startColumn, startLine)
                terminalContainer.findFinished(true, count.x, count.y)
            }
            onNoMatchFound: {
                terminalContainer.clearFind()
                terminalContainer.findFinished(false, 0, 0)
            }
        }

        QMLTermScrollbar {
            id: kterminalScrollbar
            terminal: kterminal
            anchors.margins: width * 0.5
            width: terminal.fontMetrics.width * 0.75
            Rectangle {
                anchors.fill: parent
                anchors.topMargin: 1
                anchors.bottomMargin: 1
                color: "white"
                opacity: 0.7
            }
        }

        function handleFontChanged(fontFamily, pixelSize, lineSpacing, screenScaling, fontWidth, fallbackFontFamily, lowResolutionFont) {
            kterminal.lineSpacing = lineSpacing;
            kterminal.antialiasText = !lowResolutionFont;
            kterminal.smooth = !lowResolutionFont;
            kterminal.enableBold = !lowResolutionFont;
            kterminal.enableItalic = !lowResolutionFont;

            kterminal.font = Qt.font({
                family: fontFamily,
                pixelSize: pixelSize
            });

            terminalContainer.fontWidth = fontWidth;
            terminalContainer.screenScaling = screenScaling;
            scaleTexture = Math.max(1.0, Math.floor(screenScaling * appSettings.windowScaling));
        }

        Connections {
            target: appSettings

            onWindowScalingChanged: {
                scaleTexture = Math.max(1.0, Math.floor(terminalContainer.screenScaling * appSettings.windowScaling));
            }
        }

        function startSession() {
            // Retrieve the variable set in main.cpp if arguments are passed.
            if (defaultCmd) {
                ksession.setShellProgram(defaultCmd);
                ksession.setArgs(defaultCmdArgs);
            } else if (appSettings.useCustomCommand) {
                var args = Utils.tokenizeCommandLine(appSettings.customCommand);
                ksession.setShellProgram(args[0]);
                ksession.setArgs(args.slice(1));
            } else if (!defaultCmd && appSettings.isMacOS) {
                // OSX Requires the following default parameters for auto login.
                ksession.setArgs(["-i", "-l"]);
            }

            // A shell does not start in a folder that is gone (e.g. a restored tab of a deleted
            // or renamed folder): fall back to the start folder, then to home.
            var candidates = [terminalContainer.initialWorkDir, workdir, homeDir]
            for (var i = 0; i < candidates.length; i++) {
                if (fileIO.dirExists(candidates[i])) {
                    ksession.initialWorkingDirectory = candidates[i];
                    break;
                }
            }

            ksession.startShellProgram();
            forceActiveFocus();
        }
        Component.onCompleted: {
            if (appSettings.availableColorSchemes.length === 0) {
                var schemes = []
                for (var i = 0; i < kterminal.availableColorSchemes.length; i++)
                    schemes.push(kterminal.availableColorSchemes[i])
                appSettings.availableColorSchemes = schemes.sort()
            }
            appSettings.fontManager.terminalFontChanged.connect(handleFontChanged);
            appSettings.fontManager.refresh()
            startSession();
        }
        Component.onDestruction: {
            appSettings.fontManager.terminalFontChanged.disconnect(handleFontChanged);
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
        sourceComponent: (appSettings.isMacOS || (appSettings.showMenubar && !terminalWindow.fullscreen) ? shortContextMenu : fullContextMenu)
    }
    property alias contextmenu: menuLoader.item

    MouseArea {
        property real margin: appSettings.margin
        property real frameSize: appSettings.frameSize * terminalWindow.normalizedWindowScale

        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        anchors.fill: parent
        cursorShape: kterminal.terminalUsesMouse ? Qt.ArrowCursor : Qt.IBeamCursor
        // carat: scrolling proportional to the movement, for mouse wheels and touchpads alike.
        // A touchpad sends many tiny deltas (1-2 units, where a wheel step is 120), and the
        // terminal widget turned each of them into at least one whole line. Here every delta
        // becomes a fraction of lines (lines per wheel step / 120 per unit, as in VTE), the
        // fractions add up, and the widget only gets whole lines, in the units it understands.
        property real pendingScrollLines: 0

        onWheel: function(wheel) {
            if (wheel.modifiers & Qt.ControlModifier) {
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
            var usesMouse = kterminal.terminalUsesMouse;
            var unit = usesMouse ? appSettings.scrollLinesPerWheelStep : 1;
            var steps = Math.trunc(pendingScrollLines / unit);
            if (steps === 0)
                return;
            pendingScrollLines -= steps * unit;

            var coord = correctDistortion(wheel.x, wheel.y);
            var direction = steps > 0 ? 1 : -1;
            if (usesMouse) {
                for (var i = 0; i < Math.abs(steps); i++)
                    kterminal.simulateWheel(coord.x, coord.y, wheel.buttons, wheel.modifiers, Qt.point(0, 120 * direction));
            } else if (kterminal.scrollbarMaximum > 0) {
                // Scrollback: the widget scrolls one line per 120.
                kterminal.simulateWheel(coord.x, coord.y, wheel.buttons, wheel.modifiers, Qt.point(0, 120 * steps));
            } else {
                // Programs like less: the widget sends one arrow key per 40.
                kterminal.simulateWheel(coord.x, coord.y, wheel.buttons, wheel.modifiers, Qt.point(0, 40 * steps));
            }
        }
        onDoubleClicked: function(mouse) {
            var coord = correctDistortion(mouse.x, mouse.y);
            kterminal.simulateMouseDoubleClick(coord.x, coord.y, mouse.button, mouse.buttons, mouse.modifiers);
        }
        onPressed: function(mouse) {
            kterminal.forceActiveFocus()
            if ((!kterminal.terminalUsesMouse || mouse.modifiers & Qt.ShiftModifier) && mouse.button == Qt.RightButton) {
                contextmenu.popup();
            } else {
                var coord = correctDistortion(mouse.x, mouse.y);
                kterminal.simulateMousePress(coord.x, coord.y, mouse.button, mouse.buttons, mouse.modifiers)
            }
        }
        onReleased: function(mouse) {
            var coord = correctDistortion(mouse.x, mouse.y);
            kterminal.simulateMouseRelease(coord.x, coord.y, mouse.button, mouse.buttons, mouse.modifiers);
        }
        onPositionChanged: function(mouse) {
            var coord = correctDistortion(mouse.x, mouse.y);
            kterminal.simulateMouseMove(coord.x, coord.y, mouse.button, mouse.buttons, mouse.modifiers);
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

            return Qt.point((x - cc.width  * (1+distortion) * distortion) * (kterminal.totalWidth),
                           (y - cc.height * (1+distortion) * distortion) * (kterminal.totalHeight))
        }
    }
    ShaderEffectSource{
        id: kterminalSource
        sourceItem: kterminal
        hideSource: true
        wrapMode: ShaderEffectSource.Repeat
        visible: false
        textureSize: Qt.size(kterminal.totalWidth * scaleTexture, kterminal.totalHeight * scaleTexture)
        sourceRect: Qt.rect(-kterminal.margin, -kterminal.margin, kterminal.totalWidth, kterminal.totalHeight)
    }

    Item {
        id: burnInContainer

        property int burnInScaling: scaleTexture * appSettings.burnInQuality

        width: Math.round(appSettings.lowResolutionFont
               ? kterminal.totalWidth * Math.max(1, burnInScaling)
               : kterminal.totalWidth * scaleTexture * appSettings.burnInQuality)

        height: Math.round(appSettings.lowResolutionFont
                ? kterminal.totalHeight * Math.max(1, burnInScaling)
                : kterminal.totalHeight * scaleTexture * appSettings.burnInQuality)


        BurnInEffect {
            id: burnInEffect
        }
    }
}
