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
import QtQml.Models
import Carat

Item {
    id: tabsRoot

    readonly property string currentTitle: currentIndex >= 0 && tabsModel.count > currentIndex
                                           ? tabName(tabsModel.get(currentIndex).customTitle, tabsModel.get(currentIndex).dir)
                                           : "carat"
    // Index of the current tab in tabsModel (all tabs of all workspaces). -1 while the tabs are
    // being created, so that none of them starts before the current one is known.
    property int currentIndex: -1
    property size terminalSize: Qt.size(0, 0)

    // TABS AND WORKSPACES ///////////////////////////////////////////////////////
    // tabsModel holds the tabs of all workspaces, each with the workspace it belongs to; the tab
    // bar shows those of the current workspace. All terminals stay in one stack, so switching
    // workspaces neither stops nor recreates them.
    //
    // Tab roles:
    //   uid          stable id of the tab (indexes change when tabs move)
    //   workspace    uid of its workspace
    //   customTitle  name given by the user; empty means "name it after the folder"
    //   dir          current folder of the tab, refreshed by refreshDirs()
    //   workDir      folder the tab's shell started in
    //   started      its terminal exists: tabs start when first shown (see TabTerminal.qml)
    // Workspace roles: uid, name, lastTab (uid of the tab that was current there).
    // Without workspaces (see the settings) there is just one, and nothing shows it.
    readonly property alias tabsModel: tabsModel
    readonly property alias workspacesModel: workspacesModel
    property int currentWorkspace: -1
    readonly property int workspaceCount: workspacesModel.count
    // Bumped on changes the bindings below cannot see (tabs added, removed, moved; renames).
    property int tabsRevision: 0
    property int workspacesRevision: 0
    readonly property string currentWorkspaceName: workspaceName(currentWorkspace, workspacesRevision)
    readonly property int currentWorkspaceTabCount: tabCount(currentWorkspace, tabsRevision)

    property int nextTabUid: 1
    property int nextWorkspaceUid: 1

    // contentId: the name of the file with the saved text of the tab (see saveContents()).
    function newTabEntry(dir, customTitle, workspace, contentId) {
        var uid = nextTabUid
        nextTabUid = uid + 1
        return { "uid": uid, "workspace": workspace, "customTitle": customTitle || "",
                 "dir": dir || "", "workDir": dir || "", "started": false,
                 "contentId": contentId || (Date.now().toString(36) + Math.random().toString(36).slice(2, 8)),
                 "progressState": 0, "progressValue": -1, "activity": false, "bell": false }
    }

    // What a tab shows: the user's name, else the last part of its folder.
    function tabName(customTitle, dir) {
        if (customTitle)
            return customTitle
        if (dir) {
            var trimmed = dir.replace(/\/+$/, "")
            return trimmed === "" ? "/" : trimmed.substring(trimmed.lastIndexOf("/") + 1)
        }
        return qsTr("Terminal")
    }

    function indexOfTab(uid) {
        for (var i = 0; i < tabsModel.count; i++) {
            if (tabsModel.get(i).uid === uid)
                return i
        }
        return -1
    }

    // Indexes (in tabsModel) of the tabs of a workspace, in their order.
    function tabsOf(workspace) {
        var list = []
        for (var i = 0; i < tabsModel.count; i++) {
            if (tabsModel.get(i).workspace === workspace)
                list.push(i)
        }
        return list
    }

    // The revision argument only makes bindings re-evaluate.
    function tabCount(workspace, revision) {
        return tabsOf(workspace).length
    }

    function tabCountText(n) {
        return n === 1 ? qsTr("1 tab") : qsTr("%1 tabs").arg(n)
    }

    function workspaceIndex(uid) {
        for (var i = 0; i < workspacesModel.count; i++) {
            if (workspacesModel.get(i).uid === uid)
                return i
        }
        return -1
    }

    function workspaceName(uid, revision) {
        var i = workspaceIndex(uid)
        return i >= 0 ? workspacesModel.get(i).name : ""
    }

    // Adds a workspace (still without tabs) and returns its uid.
    function appendWorkspace(name) {
        var uid = nextWorkspaceUid
        nextWorkspaceUid = uid + 1
        workspacesModel.append({ "uid": uid, "name": name || qsTr("Workspace %1").arg(workspacesModel.count + 1),
                                 "lastTab": -1 })
        workspacesRevision++
        return uid
    }

    // Folder for a tab opened from the tab at index: home, or that tab's own (see the General settings).
    function newTabDir(index) {
        if (appSettings.newTabDirectory === "home")
            return homeDir
        if (index < 0 || index >= tabsModel.count)
            return ""
        var terminal = terminalsRepeater.itemAt(index)
        return (terminal ? terminal.currentDir() : "") || tabsModel.get(index).dir
    }

    // The tab at index is about to leave its workspace (closed or moved). Returns the uid of the
    // tab that is current afterwards: the same one, or if it is the one leaving, its neighbour. A
    // workspace never stays empty: its last tab is replaced by a new one.
    function prepareToLeave(index) {
        var uid = tabsModel.get(index).uid
        var workspace = tabsModel.get(index).workspace
        var currentUid = currentIndex >= 0 && currentIndex < tabsModel.count ? tabsModel.get(currentIndex).uid : -1

        if (tabsOf(workspace).length <= 1)
            tabsModel.insert(index + 1, newTabEntry(newTabDir(index), "", workspace))
        if (uid !== currentUid)
            return currentUid

        var siblings = tabsOf(workspace)
        var position = siblings.indexOf(index)
        return tabsModel.get(position + 1 < siblings.length ? siblings[position + 1] : siblings[position - 1]).uid
    }

    // The current tab has changed (or another tab took its index): start it, and remember it as
    // the current tab of its workspace.
    function tabActivated(index) {
        if (index < 0 || index >= tabsModel.count)
            return
        var tab = tabsModel.get(index)
        if (!tab.started)
            tabsModel.setProperty(index, "started", true)
        if (tab.activity)
            tabsModel.setProperty(index, "activity", false)
        if (tab.bell)
            tabsModel.setProperty(index, "bell", false)
        currentWorkspace = tab.workspace
        var w = workspaceIndex(tab.workspace)
        if (w >= 0 && workspacesModel.get(w).lastTab !== tab.uid)
            workspacesModel.setProperty(w, "lastTab", tab.uid)
    }

    // folder: where the tab starts; without it, as the General settings say.
    function addTab(folder) {
        var dir = folder || newTabDir(currentIndex)
        var siblings = tabsOf(currentWorkspace)
        var position = appSettings.newTabPosition === "afterCurrent" && currentIndex >= 0 && currentIndex < tabsModel.count
                ? currentIndex + 1
                : (siblings.length > 0 ? siblings[siblings.length - 1] + 1 : tabsModel.count)
        tabsModel.insert(position, newTabEntry(dir, "", currentWorkspace))
        currentIndex = position
        appRoot.scheduleSessionSave()
    }

    // The n-th tab of the current workspace (from 0).
    function selectTabInWorkspace(n) {
        var list = tabsOf(currentWorkspace)
        if (n >= 0 && n < list.length)
            currentIndex = list[n]
    }

    // Next (1) or previous (-1) tab of the current workspace, round the list.
    function switchTabBy(step) {
        var list = tabsOf(currentWorkspace)
        var n = list.length
        currentIndex = list[((list.indexOf(currentIndex) + step) % n + n) % n]
    }

    // Moves the current tab one place to the right (1) or left (-1) in its workspace.
    function moveCurrentTabBy(step) {
        moveTab(currentIndex, neighbourInWorkspace(currentIndex, step))
    }

    function renameTab(index) {
        if (index < 0 || index >= tabsModel.count)
            return
        renameDialog.mode = "tab"
        renameDialog.target = index
        renameField.text = tabName(tabsModel.get(index).customTitle, tabsModel.get(index).dir)
        renameDialog.open()
    }

    function setCustomTitle(index, title) {
        if (index < 0 || index >= tabsModel.count)
            return
        tabsModel.setProperty(index, "customTitle", title.trim())
        appRoot.scheduleSessionSave()
    }

    // SAVED TEXT OF THE TABS //////////////////////////////////////////////////
    // With "restore the text of the tabs" on, every started tab keeps its text in a file of its
    // own, read again when the tab starts in the next session. Files of closed tabs go.
    readonly property string contentsDir: configFiles.stateDir + "/contents"

    function contentsPath(contentId) {
        return contentsDir + "/" + contentId + ".vt"
    }

    function saveContents() {
        var keep = {}
        var enabled = appSettings.restoreTabContents && appSettings.saveSession && !appSettings.defaultSettingsOnly
        if (enabled) {
            for (var i = 0; i < tabsModel.count; i++) {
                var id = tabsModel.get(i).contentId
                keep[id + ".vt"] = true
                var terminal = terminalsRepeater.itemAt(i)
                if (terminal)
                    terminal.saveContents(contentsPath(id))
            }
        }
        var files = configFiles.listFiles(contentsDir, "*.vt")
        for (var f = 0; f < files.length; f++) {
            var name = files[f].split("/").pop()
            if (!keep[name])
                configFiles.removeFile(contentsDir + "/" + name)
        }
    }

    // New output is saved now and then, not only with changes of the tabs: so that a logout
    // (which may not let carat finish) loses a minute at most.
    Timer {
        interval: 60000
        repeat: true
        running: appSettings.restoreTabContents
        onTriggered: tabsRoot.saveContents()
    }

    // Folders change with every `cd`: there is no signal for it, so they are polled.
    function refreshDirs() {
        var changed = false
        for (var i = 0; i < tabsModel.count; i++) {
            var terminal = terminalsRepeater.itemAt(i)
            var dir = terminal ? terminal.currentDir() : ""
            if (dir && dir !== tabsModel.get(i).dir) {
                tabsModel.setProperty(i, "dir", dir)
                changed = true
            }
        }
        if (changed)
            appRoot.scheduleSessionSave()
    }

    // { currentWorkspace, workspaces: [{ name, currentIndex, tabs: [{ title, dir }] }] }
    function sessionData() {
        var workspaces = []
        for (var w = 0; w < workspacesModel.count; w++) {
            var workspace = workspacesModel.get(w)
            var list = tabsOf(workspace.uid)
            var tabs = []
            var current = 0
            for (var i = 0; i < list.length; i++) {
                var tab = tabsModel.get(list[i])
                tabs.push({ "title": tab.customTitle, "dir": tab.dir || tab.workDir, "contents": tab.contentId })
                if (tab.uid === workspace.lastTab)
                    current = i
            }
            workspaces.push({ "name": workspace.name, "currentIndex": current, "tabs": tabs })
        }
        return { "currentWorkspace": Math.max(0, workspaceIndex(currentWorkspace)), "workspaces": workspaces }
    }

    function closeTab(index) {
        if (index < 0 || index >= tabsModel.count)
            return
        // The last tab of the only workspace: the window closes, and carat with it.
        if (tabsModel.count <= 1 && workspacesModel.count <= 1) {
            terminalWindow.close()
            return
        }
        var closedUid = tabsModel.get(index).uid
        var nextUid = prepareToLeave(index)
        tabsModel.remove(indexOfTab(closedUid))
        currentIndex = indexOfTab(nextUid)
        tabActivated(currentIndex)
        appRoot.scheduleSessionSave()
    }

    // Drag and drop of tabs. The terminals are moved too, not recreated: Repeater keeps its items
    // on a model move, so the shells keep running.
    function moveTab(from, to) {
        if (from === to || from < 0 || to < 0 || from >= tabsModel.count || to >= tabsModel.count)
            return
        var current = currentIndex
        tabsModel.move(from, to, 1)
        // The same tab stays current.
        if (current === from)
            currentIndex = to
        else if (from < current && to >= current)
            currentIndex = current - 1
        else if (from > current && to <= current)
            currentIndex = current + 1
        tabsRevision++
        appRoot.scheduleSessionSave()
    }

    // The nearest tab of the same workspace before (step -1) or after (step 1) a tab, or -1.
    function neighbourInWorkspace(index, step) {
        var workspace = tabsModel.get(index).workspace
        for (var i = index + step; i >= 0 && i < tabsModel.count; i += step) {
            if (tabsModel.get(i).workspace === workspace)
                return i
        }
        return -1
    }

    // Workspaces from a settings file (see SettingsTransfer.qml), added after the open ones; with
    // workspaces off, their tabs go to the current one.
    function importWorkspaces(workspaces) {
        for (var w = 0; w < workspaces.length; w++) {
            var tabs = workspaces[w].tabs || []
            if (tabs.length === 0)
                continue
            var uid = appSettings.workspacesEnabled ? appendWorkspace(String(workspaces[w].name || "")) : currentWorkspace
            for (var t = 0; t < tabs.length; t++) {
                var entry = newTabEntry(String(tabs[t].dir || ""), String(tabs[t].title || ""), uid)
                tabsModel.append(entry)
                if (t === 0 && appSettings.workspacesEnabled)
                    workspacesModel.setProperty(workspaceIndex(uid), "lastTab", entry.uid)
            }
        }
        appRoot.scheduleSessionSave()
    }

    // A tab asked for from outside (a click on its desktop notification): its workspace, the tab
    // and the window come to the front.
    function showTabFromOutside(index) {
        if (index < 0 || index >= tabsModel.count)
            return
        currentIndex = index
        tabActivated(index)
        appRoot.showWindow(true)
    }

    // WORKSPACE ACTIONS (from the workspaces button and the hotkeys) /////////////
    function switchWorkspace(uid) {
        if (uid === currentWorkspace)
            return
        var w = workspaceIndex(uid)
        if (w < 0)
            return
        var target = indexOfTab(workspacesModel.get(w).lastTab)
        if (target < 0 || tabsModel.get(target).workspace !== uid) {
            var list = tabsOf(uid)
            target = list.length > 0 ? list[0] : -1
        }
        if (target < 0) {
            tabsModel.append(newTabEntry(newTabDir(currentIndex), "", uid))
            target = tabsModel.count - 1
        }
        currentIndex = target
        tabActivated(target)
        appRoot.scheduleSessionSave()
    }

    // Next (1) or previous (-1) workspace, round the list.
    function switchWorkspaceBy(step) {
        var n = workspacesModel.count
        if (n < 2)
            return
        var w = workspaceIndex(currentWorkspace)
        switchWorkspace(workspacesModel.get(((w + step) % n + n) % n).uid)
    }

    // A new workspace, current at once; then its name is asked. It gets a new tab, or the tab
    // at tabIndex if given (moved there from its workspace).
    function createWorkspace(tabIndex) {
        var dir = newTabDir(currentIndex)
        var uid = appendWorkspace()
        if (tabIndex !== undefined && tabIndex >= 0 && tabIndex < tabsModel.count) {
            var movedUid = tabsModel.get(tabIndex).uid
            moveTabToWorkspace(tabIndex, uid)
            currentIndex = indexOfTab(movedUid)
        } else {
            tabsModel.append(newTabEntry(dir, "", uid))
            currentIndex = tabsModel.count - 1
        }
        tabActivated(currentIndex)
        appRoot.scheduleSessionSave()
        renameWorkspace(uid)
    }

    // Moves a tab (its terminal keeps running) to the end of another workspace. The current
    // workspace stays current: if the tab was the current one, its neighbour takes its place.
    // A workspace left without tabs gets a new one, as when its last tab is closed.
    function moveTabToWorkspace(index, workspace) {
        if (index < 0 || index >= tabsModel.count || workspaceIndex(workspace) < 0)
            return
        if (tabsModel.get(index).workspace === workspace)
            return
        var movedUid = tabsModel.get(index).uid
        var nextUid = prepareToLeave(index)

        // After the last tab of the target workspace.
        var from = indexOfTab(movedUid)
        tabsModel.setProperty(from, "workspace", workspace)
        var targets = tabsOf(workspace)
        var last = -1
        for (var i = 0; i < targets.length; i++) {
            if (targets[i] !== from)
                last = targets[i]
        }
        if (last >= 0 && last !== from)
            tabsModel.move(from, from < last ? last : last + 1, 1)

        currentIndex = indexOfTab(nextUid)
        tabActivated(currentIndex)
        tabsRevision++
        appRoot.scheduleSessionSave()
    }

    function renameWorkspace(uid) {
        if (workspaceIndex(uid) < 0)
            return
        renameDialog.mode = "workspace"
        renameDialog.target = uid
        renameField.text = workspaceName(uid, workspacesRevision)
        renameDialog.open()
    }

    function setWorkspaceName(uid, name) {
        var w = workspaceIndex(uid)
        name = name.trim()
        if (w < 0 || name === "")
            return
        workspacesModel.setProperty(w, "name", name)
        workspacesRevision++
        appRoot.scheduleSessionSave()
    }

    function moveWorkspace(from, to) {
        if (from === to || from < 0 || to < 0 || from >= workspacesModel.count || to >= workspacesModel.count)
            return
        workspacesModel.move(from, to, 1)
        workspacesRevision++
        appRoot.scheduleSessionSave()
    }

    function askCloseWorkspace(uid) {
        if (workspacesModel.count <= 1 || workspaceIndex(uid) < 0)
            return
        closeWorkspaceDialog.uid = uid
        closeWorkspaceDialog.open()
    }

    // Closes a workspace with all its tabs; the last workspace cannot be closed.
    function closeWorkspace(uid) {
        var w = workspaceIndex(uid)
        if (workspacesModel.count <= 1 || w < 0)
            return
        if (uid === currentWorkspace)
            switchWorkspace(workspacesModel.get(w + 1 < workspacesModel.count ? w + 1 : w - 1).uid)
        var currentUid = tabsModel.get(currentIndex).uid
        for (var i = tabsModel.count - 1; i >= 0; i--) {
            if (tabsModel.get(i).workspace === uid)
                tabsModel.remove(i)
        }
        workspacesModel.remove(workspaceIndex(uid))
        currentIndex = indexOfTab(currentUid)
        tabActivated(currentIndex)
        workspacesRevision++
        appRoot.scheduleSessionSave()
    }

    // Turning workspaces off keeps only the current one (the settings ask first).
    function closeOtherWorkspaces() {
        for (var w = workspacesModel.count - 1; w >= 0; w--) {
            var uid = workspacesModel.get(w).uid
            if (uid !== currentWorkspace)
                closeWorkspace(uid)
        }
    }

    // Tabs outside the current workspace (closed with them, see closeOtherWorkspaces()).
    function otherWorkspacesTabCount() {
        return tabsModel.count - tabCount(currentWorkspace, tabsRevision)
    }

    function focusCurrentTerminal() {
        if (renameDialog.visible || closeWorkspaceDialog.visible)
            return
        if (findBar.visible) {
            findBar.focusField()
            return
        }
        var terminal = terminalsRepeater.itemAt(currentIndex)
        if (terminal)
            terminal.activate()
    }

    // SEARCH //////////////////////////////////////////////////////////////////
    // The terminal the find bar searched last: its match is cleared when another one is searched.
    property var findTerminal: null

    function openFind() {
        findBar.open()
    }

    function findInCurrentTerminal(text, direction) {
        var terminal = terminalsRepeater.itemAt(currentIndex)
        if (findTerminal && findTerminal !== terminal)
            findTerminal.clearFind()
        findTerminal = terminal
        if (terminal)
            terminal.find(text, direction)
    }

    function closeFind() {
        if (findTerminal)
            findTerminal.clearFind()
        findTerminal = null
        focusCurrentTerminal()
    }

    onCurrentIndexChanged: {
        tabActivated(currentIndex)
        // The open find bar follows the tab switched to.
        if (findBar.visible && findBar.text !== "")
            Qt.callLater(function() { tabsRoot.findInCurrentTerminal(findBar.text, 0) })
        Qt.callLater(tabBar.showCurrentTab)
        flashTabBar()
        appRoot.scheduleSessionSave()
    }

    ListModel {
        id: tabsModel
        onCountChanged: tabsRoot.tabsRevision++
    }

    ListModel {
        id: workspacesModel
    }

    // The session (see appRoot.restoreSession()), or a single tab where carat was started.
    Component.onCompleted: {
        var session = terminalWindow.initialSession
        // (Lists passed in a property are not true JS arrays: no Array.isArray() nor concat().)
        var workspaces = session && session.workspaces && session.workspaces.length ? session.workspaces : []
        var currentWorkspaceIndex = session && session.currentWorkspace ? session.currentWorkspace : 0

        // Workspaces turned off while several were saved (only by editing the settings file):
        // all tabs go to one workspace, none is closed.
        if (!appSettings.workspacesEnabled && workspaces.length > 1) {
            var merged = { "name": workspaces[0].name, "currentIndex": 0, "tabs": [] }
            for (var m = 0; m < workspaces.length; m++) {
                if (m === currentWorkspaceIndex)
                    merged.currentIndex = merged.tabs.length + (workspaces[m].currentIndex || 0)
                var mergedTabs = workspaces[m].tabs || []
                for (var k = 0; k < mergedTabs.length; k++)
                    merged.tabs.push(mergedTabs[k])
            }
            workspaces = [merged]
            currentWorkspaceIndex = 0
        }

        for (var w = 0; w < workspaces.length; w++) {
            var uid = appendWorkspace(workspaces[w].name)
            var tabs = workspaces[w].tabs || []
            if (tabs.length === 0)
                tabs = [{ "title": "", "dir": "" }]
            for (var t = 0; t < tabs.length; t++) {
                var entry = newTabEntry(tabs[t].dir, tabs[t].title, uid, tabs[t].contents)
                tabsModel.append(entry)
                if (t === (workspaces[w].currentIndex || 0) || t === 0)
                    workspacesModel.setProperty(w, "lastTab", entry.uid)
            }
        }

        if (workspacesModel.count === 0) {
            // The first tab starts where carat was started.
            tabsModel.append(newTabEntry("", "", appendWorkspace()))
        }

        var current = workspacesModel.get(Math.max(0, Math.min(currentWorkspaceIndex, workspacesModel.count - 1)))
        var target = indexOfTab(current.lastTab)
        if (target < 0)
            target = tabsOf(current.uid)[0]
        currentIndex = target
        tabActivated(target)
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: tabsRoot.refreshDirs()
    }

    // A dialog inside the terminal window: a separate window would end up under the terminal.
    // Renames a tab (target: its index) or a workspace (target: its uid).
    Dialog {
        id: renameDialog
        property string mode: "tab"
        property int target: -1

        parent: Overlay.overlay
        anchors.centerIn: parent
        modal: true
        title: mode === "tab" ? qsTr("Rename tab") : qsTr("Name of the workspace")
        standardButtons: Dialog.Ok | Dialog.Cancel

        ColumnLayout {
            anchors.fill: parent
            TextField {
                id: renameField
                Layout.preferredWidth: 320
                Layout.fillWidth: true
                placeholderText: renameDialog.mode === "tab" ? qsTr("Folder name") : qsTr("Workspace")
                onAccepted: renameDialog.accept()
            }
            Label {
                visible: renameDialog.mode === "tab"
                text: qsTr("Leave empty to name the tab after its folder.")
                opacity: 0.7
            }
        }

        onOpened: {
            renameField.forceActiveFocus()
            renameField.selectAll()
        }
        onAccepted: {
            if (mode === "tab")
                tabsRoot.setCustomTitle(target, renameField.text)
            else
                tabsRoot.setWorkspaceName(target, renameField.text)
        }
        onClosed: tabsRoot.focusCurrentTerminal()
    }

    Dialog {
        id: closeWorkspaceDialog
        property int uid: -1

        parent: Overlay.overlay
        anchors.centerIn: parent
        modal: true
        title: qsTr("Close workspace")
        standardButtons: Dialog.Ok | Dialog.Cancel
        // Laid out like the rename dialog: with a width of its own, the text does not make the
        // dialog's width depend on itself (a binding loop in the style's Dialog).
        ColumnLayout {
            anchors.fill: parent
            // Enter confirms, Esc cancels.
            Label {
                id: closeWorkspaceText
                focus: true
                Layout.preferredWidth: 360
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                text: qsTr("Close the workspace “%1” and its %2?")
                      .arg(tabsRoot.workspaceName(closeWorkspaceDialog.uid, tabsRoot.workspacesRevision))
                      .arg(tabsRoot.tabCountText(tabsRoot.tabCount(closeWorkspaceDialog.uid, tabsRoot.tabsRevision)))
                Keys.onReturnPressed: closeWorkspaceDialog.accept()
                Keys.onEnterPressed: closeWorkspaceDialog.accept()
            }
        }

        onOpened: closeWorkspaceText.forceActiveFocus()
        onAccepted: tabsRoot.closeWorkspace(uid)
        onClosed: tabsRoot.focusCurrentTerminal()
    }

    // TAB BAR VISIBILITY //////////////////////////////////////////////////////////
    // Normally the tab bar sits above (or below, see the General settings) the terminals. In
    // fullscreen it is hidden and can slide out over them (without moving them): when the pointer
    // stays at its edge of the screen, and for a moment when the tab or the workspace changes.
    readonly property bool tabBarAtBottom: appSettings.tabBarPosition === "bottom"
    readonly property bool tabBarWanted: !(appSettings.hideSingleTabBar && currentWorkspaceTabCount <= 1
                                           && !(appSettings.workspacesEnabled && workspacesModel.count > 1))
    readonly property bool tabBarInLayout: tabBarWanted && !terminalWindow.fullscreen
    readonly property bool tabBarRevealed: terminalWindow.fullscreen && tabBarWanted
                                           && (hoverRevealed || flashTimer.running)
    // How long the pointer has to stay at the edge. The edge is only 3 px high: programs that use
    // the mouse on the first or last line (htop, mc) are clicked further in, so a short delay is enough.
    readonly property int tabBarRevealDelay: 300
    property bool hoverRevealed: false
    readonly property bool tabBarPopupsOpen: tabBar.popupsOpen || renameDialog.visible
                                             || closeWorkspaceDialog.visible

    // Not when the bar is already out for the pointer (a tab clicked on it): it would then stay
    // longer than the pointer needs it.
    function flashTabBar() {
        if (terminalWindow.fullscreen && appSettings.fullscreenTabsOnSwitch && !hoverRevealed && !tabBar.hovered)
            flashTimer.restart()
    }

    Timer {
        id: flashTimer
        interval: 1500
    }
    Timer {
        interval: tabsRoot.tabBarRevealDelay
        running: edgeHover.hovered
        onTriggered: tabsRoot.hoverRevealed = true
    }
    Timer {
        interval: 400
        running: tabsRoot.hoverRevealed && !tabBar.hovered && !edgeHover.hovered && !tabsRoot.tabBarPopupsOpen
        onTriggered: tabsRoot.hoverRevealed = false
    }
    Connections {
        target: terminalWindow
        function onFullscreenChanged() { tabsRoot.hoverRevealed = false }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        // The place of the tab bar, when it is not over the terminals.
        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: tabBar.height
            visible: tabsRoot.tabBarInLayout && !tabsRoot.tabBarAtBottom
        }

        // The terminals of all tabs, one over the other; only the current one is shown. (Not a
        // StackLayout: it does not always notice that tabs were moved, and then shows the wrong
        // terminal. The index of a Repeater item follows the moves.)
        Item {
            id: stack
            Layout.fillWidth: true
            Layout.fillHeight: true

            Repeater {
                id: terminalsRepeater
                model: tabsModel
                TabTerminal {
                    id: terminalDelegate
                    readonly property bool isCurrent: index === tabsRoot.currentIndex
                    property bool shouldHaveFocus: terminalWindow.active && isCurrent
                    anchors.fill: parent
                    visible: isCurrent
                    // Set by tabActivated(), not by being current: while tabs are moved or
                    // removed, another tab can be current for a moment, and must not start.
                    started: model.started
                    isActive: isCurrent
                    onShouldHaveFocusChanged: {
                        if (shouldHaveFocus) {
                            tabsRoot.focusCurrentTerminal()
                        }
                    }
                    // Started by being shown: it takes the focus once it exists.
                    onTerminalLoaded: {
                        if (shouldHaveFocus)
                            Qt.callLater(tabsRoot.focusCurrentTerminal)
                    }
                    onFindFinished: (found, index, total) => {
                        if (isActive)
                            findBar.setResult(found, index, total)
                    }
                    Component.onDestruction: {
                        if (tabsRoot.findTerminal === terminalDelegate)
                            tabsRoot.findTerminal = null
                    }
                    initialWorkDir: model.workDir
                    contentsFile: tabsRoot.contentsPath(model.contentId)
                    // The shell sets the title at every prompt: a good moment to look at the folder.
                    onTitleChanged: Qt.callLater(tabsRoot.refreshDirs)
                    onSessionFinished: tabsRoot.closeTab(index)
                    onNotificationClicked: tabsRoot.showTabFromOutside(index)
                    // The tab bar shows the progress of the program (OSC 9;4).
                    onProgressStateChanged: tabsModel.setProperty(index, "progressState", progressState)
                    onProgressValueChanged: tabsModel.setProperty(index, "progressValue", progressValue)
                    // Marks on tabs out of sight (cleared when the tab is shown, see tabActivated).
                    onOutputActivity: if (!isCurrent && !model.activity) tabsModel.setProperty(index, "activity", true)
                    onBell: if (!isCurrent && !model.bell) tabsModel.setProperty(index, "bell", true)
                    // All tabs have the same size: the current one tells it.
                    onTerminalSizeChanged: if (isActive) tabsRoot.terminalSize = terminalSize
                    onIsActiveChanged: if (isActive && started) tabsRoot.terminalSize = terminalSize
                }
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: tabBar.height
            visible: tabsRoot.tabBarInLayout && tabsRoot.tabBarAtBottom
        }
    }

    // The edge of the screen in fullscreen: the pointer resting there brings the tab bar.
    Item {
        z: 6
        anchors { left: parent.left; right: parent.right }
        y: tabsRoot.tabBarAtBottom ? parent.height - height : 0
        height: 3
        visible: terminalWindow.fullscreen && appSettings.fullscreenTabsOnHover
                 && tabsRoot.tabBarWanted && !tabsRoot.tabBarRevealed
        HoverHandler { id: edgeHover }
    }

    TabsBar {
        id: tabBar
        z: 5
        tabs: tabsRoot
        width: parent.width
        readonly property bool shown: tabsRoot.tabBarInLayout || tabsRoot.tabBarRevealed
        // Slid out of the window when hidden.
        y: tabsRoot.tabBarAtBottom ? (shown ? tabsRoot.height - height : tabsRoot.height)
                                   : (shown ? 0 : -height)
        visible: tabsRoot.tabBarInLayout || (y > -height && y < tabsRoot.height)
        Behavior on y {
            enabled: terminalWindow.fullscreen
            NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
        }
    }

    // Over the terminals, at the right; under the tab bar or at the bottom (see the General settings).
    FindBar {
        id: findBar
        z: 10
        anchors.right: parent.right
        anchors.rightMargin: 12
        y: appSettings.findBarPosition === "top"
           ? stack.y + 8
           : stack.y + stack.height - height - 8
        onSearch: (text, direction) => tabsRoot.findInCurrentTerminal(text, direction)
        onClosed: tabsRoot.closeFind()
    }
}
