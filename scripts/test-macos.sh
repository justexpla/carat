#!/usr/bin/env bash
# Try carat out on a real Mac desktop, the one of a GitHub runner: installs it from the DMG, presses
# keys and looks at where its window is and who has the focus.
#
#   scripts/test-macos.sh carat-*.dmg OUTPUT_DIR
#
# Leaves screenshots and carat's messages in OUTPUT_DIR. Not for one's own Mac: it types into
# whatever has the focus and replaces /Applications/carat.app.
set -uo pipefail

DMG="$1"
OUT="$2"
APP=/Applications/carat.app
WORK="$(mktemp -d)"
FAILED=0
mkdir -p "$OUT"
OUT="$(cd "$OUT" && pwd -P)"

check() { # name, command...
    local name="$1"
    shift
    for _ in $(seq 1 20); do
        if "$@"; then
            echo "ok    $name"
            return
        fi
        sleep 0.5
    done
    echo "FAIL  $name (windows: $("$WORK/look" windows | tr '\n' ';') front: $("$WORK/look" front))"
    FAILED=1
}

press() { osascript -e "tell application \"System Events\" to key code $1 ${2:+using $2}"; sleep 1; }
type_line() { osascript -e "tell application \"System Events\" to keystroke \"$1\""; press 36; }
shot() { screencapture -x "$OUT/$1.png"; }
hotkey() { press 50 "control down"; } # the key under Esc

# The windows of carat on the screen ("layer x y width height"), or the application with the focus.
cat > "$WORK/look.swift" <<'SWIFT'
import AppKit
if CommandLine.arguments[1] == "front" {
    print(NSWorkspace.shared.frontmostApplication?.localizedName ?? "none")
} else {
    let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
    for window in list where window[kCGWindowOwnerName as String] as? String == "carat" {
        let bounds = window[kCGWindowBounds as String] as! [String: Any]
        let numbers = ["X", "Y", "Width", "Height"].map { Int((bounds[$0] as! NSNumber).doubleValue) }
        // Not the icon in the menu bar.
        if numbers[3] > 100 { print(window[kCGWindowLayer as String]!, numbers.map(String.init).joined(separator: " ")) }
    }
}
SWIFT
swiftc -o "$WORK/look" "$WORK/look.swift" || exit 1

shown() { [ -n "$("$WORK/look" windows)" ]; }
hidden() { ! shown; }
front() { [ "$("$WORK/look" front)" = "$1" ]; }
below_menu_bar() { [ "$("$WORK/look" windows | head -1 | cut -d' ' -f3)" -ge 20 ]; }
contains() { [ "$(cat "$1" 2>/dev/null)" = "$2" ]; }

hdiutil attach -quiet -nobrowse -mountpoint "$WORK/dmg" "$DMG" || exit 1
rm -rf "${APP:?}"
cp -R "$WORK/dmg/carat.app" "$APP"
hdiutil detach -quiet "$WORK/dmg"

# Without the Qt of the build: the application has to bring its own.
env -u QT_PLUGIN_PATH -u QML2_IMPORT_PATH -u QT_ROOT_DIR \
    open --stdout "$OUT/carat.log" --stderr "$OUT/carat.log" "$APP" --args --default-settings
check "shows its window on start" shown
check "has the focus on start" front carat
check "is below the menu bar" below_menu_bar
sleep 3
shot 1-start

mkdir -p "$WORK/folder"
FOLDER="$(cd "$WORK/folder" && pwd -P)"
type_line "echo typed > $WORK/typed"
check "types into the shell" contains "$WORK/typed" typed
type_line "sleep 600"
press 8 "control down"
type_line "echo stopped > $WORK/stopped"
check "Ctrl+C stops a program" contains "$WORK/stopped" stopped
type_line "cd $FOLDER"
press 17 "command down"
sleep 2
type_line "pwd -P > $WORK/pwd"
check "a new tab opens in the same folder" contains "$WORK/pwd" "$FOLDER"
shot 2-new-tab

open -a TextEdit "$OUT/carat.log"
check "TextEdit takes the focus" front TextEdit
hotkey
check "the hotkey brings it to the front" front carat
type_line "echo again > $WORK/again"
check "types into the shell after the hotkey" contains "$WORK/again" again
hotkey
check "the hotkey hides it" hidden
check "the focus goes back to TextEdit" front TextEdit
shot 3-hidden
hotkey
check "the hotkey shows it" shown
check "with the focus" front carat
shot 4-shown
hotkey

osascript -e 'tell application "System Events" to tell process "TextEdit" to set value of attribute "AXFullScreen" of window 1 to true'
sleep 3
hotkey
check "shows over a fullscreen application" shown
type_line "echo full > $WORK/full"
check "types over a fullscreen application" contains "$WORK/full" full
shot 5-over-fullscreen

pgrep -x carat > /dev/null || { echo "FAIL  is still running"; FAILED=1; }
osascript -e 'tell application "TextEdit" to quit' || true
pkill -x carat
cp ~/Library/Logs/DiagnosticReports/carat* "$OUT/" 2>/dev/null
echo "--- carat's messages"
cat "$OUT/carat.log"
exit $FAILED
