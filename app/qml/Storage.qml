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

// carat: the configuration lives in JSON files (cool-retro-term kept it in an SQLite database):
//   ~/.config/carat/settings.json        application settings and the current look ("profile")
//   ~/.config/carat/profiles/*.json      custom profiles, one per file
//   ~/.local/state/carat/session.json    open tabs
// The files are indented, so they can be read, edited and shared outside carat.
QtObject {
    readonly property string configDir: configFiles.configDir
    readonly property string settingsPath: configDir + "/settings.json"
    readonly property string profilesDir: configDir + "/profiles"
    readonly property string sessionPath: configFiles.stateDir + "/session.json"

    // Profile files read or written by carat. Only these are deleted when their profile is
    // removed: a file carat could not read (a typo made by hand) is left alone.
    property var _profileFiles: ({})

    // The parsed file, or undefined if it is missing or not valid JSON.
    function readJson(path) {
        var text = configFiles.readText(path)
        if (!text)
            return undefined
        try {
            return JSON.parse(text)
        } catch (error) {
            console.warn("carat: " + path + " is not valid JSON (" + error + "), ignoring it")
            return undefined
        }
    }

    // Unchanged content is not written again: autosave calls this after every change.
    function writeJson(path, value) {
        var text = JSON.stringify(value, null, 2) + "\n"
        if (configFiles.readText(path) === text)
            return true
        return configFiles.writeText(path, text)
    }

    // PROFILES ///////////////////////////////////////////////////////////////
    // A profile file: { "name": "My profile", "created": ISO date, ...the settings of the profile }.

    // [{ name, created, profile }] of the files in profilesDir ("created" may be empty).
    function readProfiles() {
        var result = []
        var files = configFiles.listFiles(profilesDir, "*.json")
        for (var i = 0; i < files.length; i++) {
            var data = readJson(profilesDir + "/" + files[i])
            if (!data || typeof data !== "object" || Array.isArray(data))
                continue
            var name = data.name ? String(data.name) : files[i].replace(/\.json$/, "")
            var profile = {}
            for (var key in data) {
                if (key !== "name" && key !== "created")
                    profile[key] = data[key]
            }
            _profileFiles[files[i]] = true
            result.push({ "name": name, "created": data.created ? String(data.created) : "", "profile": profile })
        }
        return result
    }

    // Writes [{ name, created, profile }], one file each, and deletes the files of removed profiles.
    function writeProfiles(profiles) {
        var wanted = {}
        for (var i = 0; i < profiles.length; i++) {
            var file = fileNameFor(profiles[i].name, wanted)
            wanted[file] = true
            var data = { "name": profiles[i].name }
            if (profiles[i].created)
                data.created = profiles[i].created
            for (var key in profiles[i].profile)
                data[key] = profiles[i].profile[key]
            writeJson(profilesDir + "/" + file, data)
        }
        for (var known in _profileFiles) {
            if (!wanted[known])
                configFiles.removeFile(profilesDir + "/" + known)
        }
        _profileFiles = wanted
    }

    // "My Profile" -> "my-profile.json"; a number is added when two names give the same file.
    function fileNameFor(name, taken) {
        var base = String(name).toLowerCase().replace(/[^a-z0-9\u0400-\u04ff]+/g, "-").replace(/^-+|-+$/g, "")
        if (!base)
            base = "profile"
        var file = base + ".json"
        for (var n = 2; taken[file]; n++)
            file = base + "-" + n + ".json"
        return file
    }
}
