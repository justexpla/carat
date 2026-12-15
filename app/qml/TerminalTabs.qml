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

Item {
    id: tabsRoot

    readonly property int innerPadding: 6
    readonly property string currentTitle: currentIndex >= 0 && tabsModel.count > currentIndex
                                           ? tabName(tabsModel.get(currentIndex).customTitle, tabsModel.get(currentIndex).dir)
                                           : "carat"
    // Index of the current tab in tabsModel (all tabs of all workspaces). -1 while the tabs are
    // being created, so that none of them starts before the current one is known.
    property int currentIndex: -1
    readonly property int count: tabsModel.count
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

    function newTabEntry(dir, customTitle, workspace) {
        var uid = nextTabUid
        nextTabUid = uid + 1
        return { "uid": uid, "workspace": workspace, "customTitle": customTitle || "",
                 "dir": dir || "", "workDir": dir || "", "started": false }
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

    function newWorkspaceName() {
        return qsTr("Workspace %1").arg(workspacesModel.count + 1)
    }

    // Folder for a new tab: home, or that of the current tab (see the Carat settings).
    function newTabDir() {
        if (appSettings.newTabDirectory === "home")
            return homeDir
        if (currentIndex < 0 || currentIndex >= tabsModel.count)
            return ""
        var current = terminalsRepeater.itemAt(currentIndex)
        var dir = current ? current.currentDir() : ""
        return dir || tabsModel.get(currentIndex).dir
    }

    // The current tab has changed (or another tab took its index): start it, and remember it as
    // the current tab of its workspace.
    function tabActivated(index) {
        if (index < 0 || index >= tabsModel.count)
            return
        var tab = tabsModel.get(index)
        if (!tab.started)
            tabsModel.setProperty(index, "started", true)
        currentWorkspace = tab.workspace
        var w = workspaceIndex(tab.workspace)
        if (w >= 0 && workspacesModel.get(w).lastTab !== tab.uid)
            workspacesModel.setProperty(w, "lastTab", tab.uid)
    }

    function addTab() {
        var dir = newTabDir()
        var siblings = tabsOf(currentWorkspace)
        var position = appSettings.newTabPosition === "afterCurrent" && currentIndex >= 0 && currentIndex < tabsModel.count
                ? currentIndex + 1
                : (siblings.length > 0 ? siblings[siblings.length - 1] + 1 : tabsModel.count)
        tabsModel.insert(position, newTabEntry(dir, "", currentWorkspace))
        currentIndex = position
        appRoot.scheduleSessionSave()
    }

    // Alt+1..9: the n-th tab of the current workspace (from 0).
    function selectTabInWorkspace(n) {
        var list = tabsOf(currentWorkspace)
        if (n >= 0 && n < list.length)
            currentIndex = list[n]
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
                tabs.push({ "title": tab.customTitle, "dir": tab.dir || tab.workDir })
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
        var currentUid = tabsModel.get(currentIndex).uid
        var closedUid = tabsModel.get(index).uid
        var workspace = tabsModel.get(index).workspace
        var siblings = tabsOf(workspace)

        if (siblings.length <= 1) {
            if (workspacesModel.count <= 1) {
                terminalWindow.close()
                return
            }
            // The last tab of a workspace: the workspace stays, with a new tab instead.
            var closing = terminalsRepeater.itemAt(index)
            var dir = appSettings.newTabDirectory === "home"
                    ? homeDir : ((closing ? closing.currentDir() : "") || tabsModel.get(index).dir)
            tabsModel.insert(index + 1, newTabEntry(dir, "", workspace))
            siblings = tabsOf(workspace)
        }

        // Closing the current tab selects its neighbour in the same workspace.
        var nextUid = currentUid
        if (closedUid === currentUid) {
            var position = siblings.indexOf(indexOfTab(closedUid))
            var neighbour = position + 1 < siblings.length ? siblings[position + 1] : siblings[position - 1]
            nextUid = tabsModel.get(neighbour).uid
        }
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
            tabsModel.append(newTabEntry(newTabDir(), "", uid))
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
        var uid = nextWorkspaceUid
        nextWorkspaceUid = uid + 1
        var moving = tabIndex !== undefined && tabIndex >= 0 && tabIndex < tabsModel.count
        var dir = newTabDir()
        workspacesModel.append({ "uid": uid, "name": newWorkspaceName(), "lastTab": -1 })
        workspacesRevision++
        if (moving) {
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
        var tab = tabsModel.get(index)
        var source = tab.workspace
        if (source === workspace)
            return
        var movedUid = tab.uid
        var currentUid = currentIndex >= 0 && currentIndex < tabsModel.count ? tabsModel.get(currentIndex).uid : -1
        var siblings = tabsOf(source)

        if (siblings.length <= 1) {
            var terminal = terminalsRepeater.itemAt(index)
            var dir = appSettings.newTabDirectory === "home"
                    ? homeDir : ((terminal ? terminal.currentDir() : "") || tab.dir)
            tabsModel.insert(index + 1, newTabEntry(dir, "", source))
            siblings = tabsOf(source)
        }

        var nextUid = currentUid
        if (movedUid === currentUid) {
            var position = siblings.indexOf(indexOfTab(movedUid))
            var neighbour = position + 1 < siblings.length ? siblings[position + 1] : siblings[position - 1]
            nextUid = tabsModel.get(neighbour).uid
        }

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

    // DRAGGING A TAB ONTO THE WORKSPACES BUTTON: held there, the list opens; dropped on a
    // workspace of the list, the tab moves there.
    readonly property var workspacesButton: appSettings.workspacesButtonPosition === "right"
                                            ? rightWorkspacesButton : leftWorkspacesButton
    // The tab is over the button or its list: it does not reorder meanwhile.
    property bool tabDragOverWorkspaces: false

    function overItem(item, point) {
        if (!item || !item.visible)
            return false
        var p = item.mapFromItem(tabsRoot, point.x, point.y)
        return p.x >= 0 && p.y >= 0 && p.x < item.width && p.y < item.height
    }

    // point: the pointer, in tabsRoot coordinates.
    function tabDragMoved(point) {
        if (!appSettings.workspacesEnabled) {
            tabDragOverWorkspaces = false
            return
        }
        var overButton = overItem(workspacesButton, point)
        var dropIndex = workspacesButton.popupOpened ? workspacesButton.dropIndexAt(tabsRoot, point) : -1
        tabDragOverWorkspaces = overButton || dropIndex >= 0
                || (workspacesButton.popupOpened && workspacesButton.overPopup(tabsRoot, point))
        workspacesButton.setDropIndex(dropIndex)
        if (overButton && !workspacesButton.popupOpened) {
            if (!dragOpenTimer.running)
                dragOpenTimer.restart()
        } else {
            dragOpenTimer.stop()
        }
    }

    // Returns true if the tab was dropped on a workspace.
    function tabDragEnded(index, point) {
        dragOpenTimer.stop()
        var wasOver = tabDragOverWorkspaces
        tabDragOverWorkspaces = false
        if (!appSettings.workspacesEnabled || !workspacesButton.popupOpened)
            return false
        var dropIndex = workspacesButton.dropIndexAt(tabsRoot, point)
        workspacesButton.setDropIndex(-1)
        workspacesButton.closePopup()
        if (dropIndex < 0)
            return wasOver
        moveTabToWorkspace(index, workspacesModel.get(dropIndex).uid)
        return true
    }

    Timer {
        id: dragOpenTimer
        interval: 500
        onTriggered: tabsRoot.workspacesButton.openPopup()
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
        Qt.callLater(tabList.showCurrentTab)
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
            var uid = nextWorkspaceUid
            nextWorkspaceUid = uid + 1
            workspacesModel.append({ "uid": uid, "name": workspaces[w].name || newWorkspaceName(), "lastTab": -1 })
            var tabs = workspaces[w].tabs || []
            if (tabs.length === 0)
                tabs = [{ "title": "", "dir": "" }]
            for (var t = 0; t < tabs.length; t++) {
                var entry = newTabEntry(tabs[t].dir, tabs[t].title, uid)
                tabsModel.append(entry)
                if (t === (workspaces[w].currentIndex || 0) || t === 0)
                    workspacesModel.setProperty(w, "lastTab", entry.uid)
            }
        }

        if (workspacesModel.count === 0) {
            // The first tab starts where carat was started.
            workspacesModel.append({ "uid": nextWorkspaceUid, "name": newWorkspaceName(), "lastTab": -1 })
            nextWorkspaceUid++
            tabsModel.append(newTabEntry("", "", workspacesModel.get(0).uid))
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

    // Right click on a tab.
    Menu {
        id: tabMenu
        property int tabIndex: -1

        MenuItem {
            text: qsTr("New Tab")
            onTriggered: tabsRoot.addTab()
        }
        MenuItem {
            text: qsTr("Rename...")
            onTriggered: tabsRoot.renameTab(tabMenu.tabIndex)
        }
        // "Move to workspace", only with workspaces on (a submenu cannot simply be hidden).
        Instantiator {
            model: appSettings.workspacesEnabled ? 1 : 0
            delegate: Menu {
                id: moveMenu
                title: qsTr("Move to workspace")

                Instantiator {
                    model: workspacesModel
                    delegate: MenuItem {
                        text: model.name
                        enabled: tabMenu.tabIndex >= 0 && tabMenu.tabIndex < tabsModel.count
                                 && model.uid !== tabsModel.get(tabMenu.tabIndex).workspace
                        onTriggered: tabsRoot.moveTabToWorkspace(tabMenu.tabIndex, model.uid)
                    }
                    onObjectAdded: (index, object) => moveMenu.insertItem(index, object)
                    onObjectRemoved: (index, object) => moveMenu.removeItem(object)
                }
                MenuSeparator { }
                MenuItem {
                    text: qsTr("New workspace...")
                    onTriggered: tabsRoot.createWorkspace(tabMenu.tabIndex)
                }
            }
            onObjectAdded: (index, object) => tabMenu.insertMenu(2, object)
            onObjectRemoved: (index, object) => tabMenu.removeMenu(object)
        }
        MenuSeparator { }
        MenuItem {
            text: qsTr("Close Tab")
            onTriggered: tabsRoot.closeTab(tabMenu.tabIndex)
        }
        onClosed: tabsRoot.focusCurrentTerminal()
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

    FontMetrics {
        id: tabFont
    }

    // TAB BAR VISIBILITY //////////////////////////////////////////////////////////
    // Normally the tab bar sits above the terminals. In fullscreen it is hidden and can slide out
    // over them (without moving them): when the pointer stays at the top edge, and for a moment
    // when the tab or the workspace changes (see the Carat settings).
    readonly property bool tabBarWanted: !(appSettings.hideSingleTabBar && currentWorkspaceTabCount <= 1
                                           && !(appSettings.workspacesEnabled && workspacesModel.count > 1))
    readonly property bool tabBarInLayout: tabBarWanted && !terminalWindow.fullscreen
    readonly property bool tabBarRevealed: terminalWindow.fullscreen && tabBarWanted
                                           && (hoverRevealed || flashTimer.running)
    // How long the pointer has to stay at the top edge. The edge is only 3 px high: programs that
    // use the mouse on the first line (htop, mc) are clicked lower, so a short delay is enough.
    readonly property int tabBarRevealDelay: 300
    property bool hoverRevealed: false
    readonly property bool tabBarPopupsOpen: tabMenu.visible || tabsMenu.visible || renameDialog.visible
                                             || closeWorkspaceDialog.visible
                                             || leftWorkspacesButton.popupOpened || rightWorkspacesButton.popupOpened
                                             || leftMenuButton.popupOpened || rightMenuButton.popupOpened

    // Not when the bar is already out for the pointer (a tab clicked on it): it would then stay
    // longer than the pointer needs it.
    function flashTabBar() {
        if (terminalWindow.fullscreen && appSettings.fullscreenTabsOnSwitch && !hoverRevealed && !rowHover.hovered)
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
        running: tabsRoot.hoverRevealed && !rowHover.hovered && !edgeHover.hovered && !tabsRoot.tabBarPopupsOpen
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
            Layout.preferredHeight: tabRow.height
            visible: tabsRoot.tabBarInLayout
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
                    // The shell sets the title at every prompt: a good moment to look at the folder.
                    onTitleChanged: Qt.callLater(tabsRoot.refreshDirs)
                    onSessionFinished: tabsRoot.closeTab(index)
                    // All tabs have the same size: the current one tells it.
                    onTerminalSizeChanged: if (isActive) tabsRoot.terminalSize = terminalSize
                    onIsActiveChanged: if (isActive && started) tabsRoot.terminalSize = terminalSize
                }
            }
        }
    }

    // The top edge of the screen in fullscreen: the pointer resting there brings the tab bar.
    Item {
        z: 6
        anchors { left: parent.left; right: parent.right; top: parent.top }
        height: 3
        visible: terminalWindow.fullscreen && appSettings.fullscreenTabsOnHover
                 && tabsRoot.tabBarWanted && !tabsRoot.tabBarRevealed
        HoverHandler { id: edgeHover }
    }

    Rectangle {
        id: tabRow
        z: 5
        width: parent.width
        height: Math.max(28, Math.ceil(tabFont.height) + 2 * innerPadding)
        color: palette.window
        y: tabsRoot.tabBarInLayout || tabsRoot.tabBarRevealed ? 0 : -height
        visible: tabsRoot.tabBarInLayout || y > -height
        Behavior on y {
            enabled: terminalWindow.fullscreen
            NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
        }

        HoverHandler { id: rowHover }

        // Scroll buttons are shown only when the tabs do not fit.
        readonly property bool overflow: tabList.contentWidth > tabList.width + 1

        // Double click on the empty part of the bar opens a new tab. Tabs and buttons lie on top
        // and take their clicks themselves, so only the empty space reaches this area.
        MouseArea {
            anchors.fill: parent
            onDoubleClicked: tabsRoot.addTab()
        }

        RowLayout {
            anchors.fill: parent
            spacing: 0

            // At the very edge; the workspaces button comes after it.
            MenuButton {
                id: leftMenuButton
                tabs: tabsRoot
                side: "left"
                Layout.preferredWidth: tabRow.height
                visible: appSettings.menuButtonPosition === "left"
            }

            WorkspacesButton {
                id: leftWorkspacesButton
                tabs: tabsRoot
                side: "left"
                visible: appSettings.workspacesEnabled && appSettings.workspacesButtonPosition !== "right"
            }

            TabBarButton {
                size: tabRow.height
                text: "‹"
                visible: tabRow.overflow
                enabled: !tabList.atXBeginning
                autoRepeat: true
                onClicked: tabList.scrollBy(-tabList.width / 2)
            }

            ListView {
                id: tabList
                Layout.fillWidth: true
                Layout.fillHeight: true
                orientation: ListView.Horizontal
                clip: true
                interactive: false
                boundsBehavior: Flickable.StopAtBounds
                model: tabsModel
                delegate: tabDelegate

                onWidthChanged: Qt.callLater(showCurrentTab)

                function scrollBy(delta) {
                    var maxX = originX + Math.max(0, contentWidth - width)
                    contentX = Math.max(originX, Math.min(maxX, contentX + delta))
                }

                function showCurrentTab() {
                    if (tabsRoot.currentIndex >= 0 && tabsRoot.currentIndex < count)
                        positionViewAtIndex(tabsRoot.currentIndex, ListView.Contain)
                }

                // DRAG AND DROP of tabs. The dragged tab follows the pointer (a Translate over
                // its place in the list); it takes a neighbour's place once its edge passes
                // the middle of that neighbour, which then slides aside (moveDisplaced).
                // Tabs of other workspaces are in the list too, with no width: the neighbours
                // are the nearest tabs of the same workspace.
                property real dragPointerX: 0  // pointer, in content coordinates

                moveDisplaced: Transition {
                    NumberAnimation { property: "x"; duration: 150; easing.type: Easing.OutCubic }
                }

                // Left edge of the dragged tab as drawn, kept inside the tab bar.
                function dragLeft(item) {
                    var left = dragPointerX - item.dragPressX
                    return Math.max(originX, Math.min(left, originX + contentWidth - item.width))
                }

                function dragStep(item, from) {
                    // Past an edge, the tabs scroll so that hidden ones can be reached.
                    var pointerInView = dragPointerX - contentX
                    if (pointerInView < 0)
                        scrollBy(-20)
                    else if (pointerInView > width)
                        scrollBy(20)

                    var left = dragLeft(item)
                    var nextIndex = tabsRoot.neighbourInWorkspace(from, 1)
                    var next = nextIndex >= 0 ? itemAtIndex(nextIndex) : null
                    if (next && left > item.x + next.width / 2) {
                        tabsRoot.moveTab(from, nextIndex)
                        return
                    }
                    var previousIndex = tabsRoot.neighbourInWorkspace(from, -1)
                    var previous = previousIndex >= 0 ? itemAtIndex(previousIndex) : null
                    if (previous && left < item.x - previous.width / 2)
                        tabsRoot.moveTab(from, previousIndex)
                }

                WheelHandler {
                    onWheel: (event) => {
                        var delta = event.angleDelta.y !== 0 ? event.angleDelta.y : event.angleDelta.x
                        tabList.scrollBy(-delta)
                    }
                }
            }

            TabBarButton {
                size: tabRow.height
                text: "›"
                visible: tabRow.overflow
                enabled: !tabList.atXEnd
                autoRepeat: true
                onClicked: tabList.scrollBy(tabList.width / 2)
            }

            TabBarButton {
                size: tabRow.height
                text: "+"
                onClicked: tabsRoot.addTab()
            }

            TabBarButton {
                size: tabRow.height
                id: tabsMenuButton
                text: "▾"
                onClicked: tabsMenu.open()

                Menu {
                    id: tabsMenu
                    y: tabsMenuButton.height
                    x: tabsMenuButton.width - width
                    onClosed: tabsRoot.focusCurrentTerminal()

                    Instantiator {
                        model: tabsModel
                        // Only the tabs of the current workspace.
                        delegate: MenuItem {
                            visible: model.workspace === tabsRoot.currentWorkspace
                            height: visible ? implicitHeight : 0
                            text: tabsRoot.tabName(model.customTitle, model.dir)
                            font.bold: index === tabsRoot.currentIndex
                            onTriggered: tabsRoot.currentIndex = index
                        }
                        onObjectAdded: (index, object) => tabsMenu.insertItem(index, object)
                        onObjectRemoved: (index, object) => tabsMenu.removeItem(object)
                    }
                }
            }

            WorkspacesButton {
                id: rightWorkspacesButton
                tabs: tabsRoot
                side: "right"
                visible: appSettings.workspacesEnabled && appSettings.workspacesButtonPosition === "right"
            }

            MenuButton {
                id: rightMenuButton
                tabs: tabsRoot
                side: "right"
                Layout.preferredWidth: tabRow.height
                visible: appSettings.menuButtonPosition === "right"
            }
        }

        // Line between the tab bar and the terminal.
        Rectangle {
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            height: 1
            color: palette.mid
        }
    }

    // Over the terminals, at the right; under the tab bar or at the bottom (see the Carat settings).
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

    // A square button of the tab bar; it never takes the keyboard focus away from the terminal.
    // (Inline components cannot see the ids of this file, hence the size property.)
    component TabBarButton: ToolButton {
        property real size: 28
        focusPolicy: Qt.NoFocus
        Layout.fillHeight: true
        Layout.preferredWidth: size
        padding: 0
        font.pixelSize: Math.round(size * 0.55)
    }

    Component {
        id: tabDelegate

        Rectangle {
            id: tab

            readonly property bool isCurrent: index === tabsRoot.currentIndex
            // Tabs of other workspaces stay in the list, invisible and without width.
            readonly property bool shown: model.workspace === tabsRoot.currentWorkspace
            // Where the tab was grabbed, from its left edge (see dragging below).
            readonly property real dragPressX: mouseArea.pressX

            visible: shown
            // Dragged: drawn under the pointer and above its neighbours; dropped: slides into place.
            z: mouseArea.dragging ? 1 : 0
            transform: Translate {
                x: mouseArea.dragging ? tabList.dragLeft(tab) - tab.x : 0
                Behavior on x {
                    enabled: !mouseArea.dragging
                    NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
                }
            }
            // Once the list has laid the tab out at its new place, it may have to move on.
            onXChanged: if (mouseArea.dragging) Qt.callLater(tabList.dragStep, tab, index)
            // The limit is set in characters, like in Guake.
            readonly property real closeButtonWidth: closeButton.visible ? closeButton.width : innerPadding
            readonly property real maxWidth: tabFont.averageCharacterWidth * appSettings.tabMaxWidth
                                             + closeButtonWidth + 3 * innerPadding

            width: shown ? Math.max(80, Math.min(label.implicitWidth + closeButtonWidth + 3 * innerPadding, maxWidth)) : 0
            height: ListView.view.height
            color: isCurrent ? palette.base
                             : (mouseArea.containsMouse ? Qt.darker(palette.window, 1.06) : palette.window)

            MouseArea {
                id: mouseArea
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton

                // Drag to reorder: the tab moves once the pointer went past the drag distance.
                property real pressX: 0
                property bool dragging: false

                onPressed: (mouse) => {
                    if (mouse.button === Qt.LeftButton) {
                        pressX = mouse.x
                        dragging = false
                        tabsRoot.currentIndex = index
                    }
                }
                onPositionChanged: (mouse) => {
                    if (!(mouse.buttons & Qt.LeftButton))
                        return
                    if (!dragging && Math.abs(mouse.x - pressX) < Qt.styleHints.startDragDistance)
                        return
                    dragging = true
                    tabsRoot.tabDragMoved(mapToItem(tabsRoot, mouse.x, mouse.y))
                    if (tabsRoot.tabDragOverWorkspaces)
                        return
                    tabList.dragPointerX = mapToItem(tabList.contentItem, mouse.x, mouse.y).x
                    tabList.dragStep(tab, index)
                }
                onReleased: (mouse) => {
                    if (dragging)
                        tabsRoot.tabDragEnded(index, mapToItem(tabsRoot, mouse.x, mouse.y))
                    dragging = false
                }
                onCanceled: {
                    dragging = false
                    tabsRoot.tabDragOverWorkspaces = false
                }
                onClicked: (mouse) => {
                    if (mouse.button === Qt.MiddleButton) {
                        if (appSettings.showTabCloseButtons)
                            tabsRoot.closeTab(index)
                    } else if (mouse.button === Qt.RightButton) {
                        tabMenu.tabIndex = index
                        tabMenu.popup()
                    } else {
                        tabsRoot.currentIndex = index
                    }
                }
                onDoubleClicked: (mouse) => {
                    if (mouse.button === Qt.LeftButton)
                        tabsRoot.renameTab(index)
                }
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 2 * innerPadding
                anchors.rightMargin: innerPadding
                spacing: 0

                Label {
                    id: label
                    text: tabsRoot.tabName(model.customTitle, model.dir)
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignVCenter
                }

                ToolButton {
                    id: closeButton
                    visible: appSettings.showTabCloseButtons
                    text: "×"
                    focusPolicy: Qt.NoFocus
                    flat: true
                    padding: 2
                    Layout.preferredWidth: tab.height - 8
                    Layout.preferredHeight: tab.height - 8
                    Layout.alignment: Qt.AlignVCenter
                    onClicked: tabsRoot.closeTab(index)
                }
            }

            // The current tab is marked with an accent line at its bottom.
            Rectangle {
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: 2
                color: palette.highlight
                visible: tab.isCurrent
            }

            // Separator between tabs: visible, but softer than the text.
            Rectangle {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: 1
                height: parent.height - 2 * innerPadding
                color: palette.mid
            }
        }
    }
}
