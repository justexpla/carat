#!/usr/bin/env bash
# Try carat out on a real Mac desktop, the one of a GitHub runner: installs it from the DMG, presses
# keys and looks at where its window is and who has the focus.
#
#   scripts/test-macos.sh carat-arm64.dmg OUTPUT_DIR
#
# Leaves screenshots, the icon as macOS shows it and carat's messages in OUTPUT_DIR. Not for one's own Mac: it types into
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
type_text() { osascript -e "tell application \"System Events\" to keystroke \"$1\""; sleep 0.5; }
type_line() { type_text "$1"; press 36; }
shot() { screencapture -x "$OUT/$1.png"; }
hotkey() { press 50 "control down"; } # the key under Esc

# The windows of carat on the screen ("layer x y width height"), the application with the focus, a
# click (with Command held), a drag down by some pixels, or the icon of an application.
cat > "$WORK/look.swift" <<'SWIFT'
import AppKit
if CommandLine.arguments[1] == "front" {
    print(NSWorkspace.shared.frontmostApplication?.localizedName ?? "none")
} else if CommandLine.arguments[1] == "click" {
    let point = CGPoint(x: Double(CommandLine.arguments[2])!, y: Double(CommandLine.arguments[3])!)
    for type in [CGEventType.mouseMoved, .leftMouseDown, .leftMouseUp] {
        let event = CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: point, mouseButton: .left)!
        event.flags = CommandLine.arguments.last == "command" ? .maskCommand : []
        event.post(tap: .cghidEventTap)
        usleep(300_000)
    }
} else if CommandLine.arguments[1] == "drag" {
    let x = Double(CommandLine.arguments[2])!, y = Double(CommandLine.arguments[3])!
    let distance = Double(CommandLine.arguments[4])!
    func post(_ type: CGEventType, _ offset: Double) {
        CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: CGPoint(x: x, y: y + offset),
                mouseButton: .left)!.post(tap: .cghidEventTap)
        usleep(100_000)
    }
    post(.mouseMoved, 0)
    post(.leftMouseDown, 0)
    for step in 1...10 { post(.leftMouseDragged, distance * Double(step) / 10) }
    post(.leftMouseUp, distance)
} else if CommandLine.arguments[1] == "icon" {
    let icon = NSWorkspace.shared.icon(forFile: CommandLine.arguments[2])
    let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 512, pixelsHigh: 512, bitsPerSample: 8,
                                  samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                  colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    icon.draw(in: NSRect(x: 0, y: 0, width: 512, height: 512))
    NSGraphicsContext.current!.flushGraphics()
    try! bitmap.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[3]))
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
not_front() { ! front "$1"; }
windows_are() { [ "$("$WORK/look" windows | wc -l | tr -d ' ')" = "$1" ]; }
height() { "$WORK/look" windows | head -1 | cut -d' ' -f5; }
height_is_about() { [ "$(height)" -ge $(($1 - 3)) ] && [ "$(height)" -le $(($1 + 3)) ]; }
contains() { [ "$(cat "$1" 2>/dev/null)" = "$2" ]; }

hdiutil attach -quiet -nobrowse -mountpoint "$WORK/dmg" "$DMG" || exit 1
check "the DMG has Applications to drag it to" test "$(readlink "$WORK/dmg/Applications")" = /Applications
rm -rf "${APP:?}"
cp -R "$WORK/dmg/carat.app" "$WORK/dmg/Applications/"
open "$WORK/dmg"
sleep 4
shot 0-dmg
hdiutil detach -quiet "$WORK/dmg" || hdiutil detach -quiet -force "$WORK/dmg"

runs_on() { xcrun vtool -show-build "$APP/Contents/MacOS/carat" | awk '$1 == "minos" { print $2 }'; }
check "runs on macOS 13" test "$(runs_on)" = 13.0
check "says so in Info.plist" test "$(plutil -extract LSMinimumSystemVersion raw "$APP/Contents/Info.plist")" = 13.0
"$WORK/look" icon "$APP" "$OUT/icon.png"

# Without the Qt of the build: the application has to bring its own. And without a locale, as from Finder.
start() {
    env -u LANG -u LC_ALL -u LC_CTYPE -u QT_PLUGIN_PATH -u QML2_IMPORT_PATH -u QT_ROOT_DIR \
        open --stdout "$OUT/carat.log" --stderr "$OUT/carat.log" "$APP" --args --default-settings --no-welcome "$@"
}
running() { pgrep -x carat > /dev/null; }
not_running() { ! running; }

# What programs get from carat itself: the profile of the shell, which may set a locale too, is not read.
start -e /bin/sh -c "env > '$WORK/env'"
check "gives programs a full locale" grep -qE '^LANG=[a-z]+_[A-Z]+\.UTF-8$' "$WORK/env"
check "and no LC_CTYPE" test -z "$(grep '^LC_CTYPE=' "$WORK/env")"
check "quits with its last tab" not_running
start
check "shows its window on start" shown
check "has the focus on start" front carat
check "is below the menu bar" below_menu_bar
sleep 3
shot 1-start

type_line "pwd -P > $WORK/start"
check "starts in the home folder" contains "$WORK/start" "$(cd ~ && pwd -P)"
# bash is the shell of the runners.
type_line "shopt -q login_shell && echo login > $WORK/login"
check "starts a login shell" contains "$WORK/login" login

mkdir -p "$WORK/folder"
FOLDER="$(cd "$WORK/folder" && pwd -P)"
type_line "echo typed > $WORK/typed"
check "types into the shell" contains "$WORK/typed" typed
type_line "sleep 600"
press 8 "control down"
type_line "echo stopped > $WORK/stopped"
check "Ctrl+C stops a program" contains "$WORK/stopped" stopped
type_text "cho first second > $WORK/keys"
press 123 "command down"
type_text "e"
press 124 "command down"
press 123 "option down" # to "keys", in the path
press 124 "option down"
type_text "-moved"
press 36
check "Cmd and Option with arrows move in the line" contains "$WORK/keys-moved" "first second"
type_text "this is not a command"
press 51 "command down"
type_line "echo clean > $WORK/clean"
check "Cmd+Backspace deletes the line" contains "$WORK/clean" clean
type_line "cd $FOLDER"
press 17 "command down"
sleep 2
type_line "pwd -P > $WORK/pwd"
check "a new tab opens in the same folder" contains "$WORK/pwd" "$FOLDER"
shot 2-new-tab

press 43 "command down"
check "Cmd+, opens the settings" windows_are 2
sleep 1
shot 3-settings
press 13 "command down"
check "Cmd+W closes them" windows_are 1

# By its lower edge.
read -r _ x y width height <<< "$("$WORK/look" windows | head -1)"
"$WORK/look" drag $((x + width / 2)) $((y + height - 3)) 150
sleep 1.5 # a size it does not want, carat puts back after a moment
check "dragging the edge changes the height" height_is_about $((height + 150))
hotkey
check "hides after the drag" hidden
hotkey
check "keeps the height" height_is_about $((height + 150))

open -a TextEdit "$OUT/carat.log"
check "TextEdit takes the focus" front TextEdit
"$WORK/look" click 400 200
check "a click gives it the focus" front carat
type_line "echo click > $WORK/click"
check "types into the shell after the click" contains "$WORK/click" click
open -a TextEdit
check "TextEdit takes the focus back" front TextEdit
hotkey
check "the hotkey brings it to the front" front carat
type_line "echo again > $WORK/again"
check "types into the shell after the hotkey" contains "$WORK/again" again
hotkey
check "the hotkey hides it" hidden
check "the focus goes back to TextEdit" front TextEdit
shot 4-hidden
hotkey
check "the hotkey shows it" shown
check "with the focus" front carat
shot 5-shown
hotkey
check "is hidden again" hidden
open "$APP"
check "opening it again shows it" shown
check "opening it again gives it the focus" front carat
press 4 "command down"
check "Cmd+H hides it" hidden
check "the focus goes back after Cmd+H" front TextEdit
hotkey
check "the hotkey shows it after Cmd+H" shown
check "the hotkey gives it the focus after Cmd+H" front carat

# The first notification: macOS asks whether carat may show them.
printf '%s\n' 'sleep 3' "printf '\\033]9;hello from carat\\007'" > "$WORK/notify.sh"
type_line "sh $WORK/notify.sh"
hotkey
sleep 6
shot 6-notification
hotkey

for _ in $(seq 1 400); do printf 'https://example.com/ '; done > "$WORK/links"
type_line "clear; cat $WORK/links"
sleep 1
"$WORK/look" click 400 200 command
check "Cmd+click opens a link" not_front carat
sleep 2
shot 7-link
open -a TextEdit
check "TextEdit takes the focus again" front TextEdit
# Hidden, whether the click left it on the screen or not.
if shown; then hotkey; front carat && hotkey; fi
check "is hidden before fullscreen" hidden

osascript -e 'tell application "System Events" to tell process "TextEdit" to set value of attribute "AXFullScreen" of window 1 to true'
sleep 3
hotkey
check "shows over a fullscreen application" shown
type_line "echo full > $WORK/full"
check "types over a fullscreen application" contains "$WORK/full" full
shot 8-over-fullscreen

check "is still running" running
osascript -e 'tell application "TextEdit" to quit' || true
pkill -x carat
check "quits" not_running

# Start on login: carat corrects the entry of a program that is gone, and macOS starts it by that entry.
AGENT="$HOME/Library/LaunchAgents/io.github.justexpla.carat.plist"
mkdir -p "$(dirname "$AGENT")"
cat > "$AGENT" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict><key>ProgramArguments</key><array><string>/gone/carat</string></array></dict></plist>
PLIST
# With the user's settings this time: Option as Alt.
SETTINGS="$HOME/Library/Preferences/carat/settings.json"
mkdir -p "$(dirname "$SETTINGS")"
echo '{"settings":{"optionAsAlt":true,"welcomeShown":true},"profile":{"bloom":0}}' > "$SETTINGS"
open --stdout "$OUT/carat.log" --stderr "$OUT/carat.log" "$APP"
check "starts with the settings" front carat
agent_program() { plutil -extract ProgramArguments.0 raw "$AGENT"; }
check "corrects the login entry" test "$(agent_program)" = "$APP/Contents/MacOS/carat"
sleep 2
type_line "cat -v > $WORK/option"
press 11 "option down" # B
press 14 "option down" # E, a dead key otherwise
press 36
press 2 "control down"
check "Option is Alt" contains "$WORK/option" "^[b^[e"
shot 9-option
pkill -x carat
check "quits again" not_running
launchctl bootstrap "gui/$(id -u)" "$AGENT"
check "starts by the login entry" running
sleep 4
check "stays hidden then" hidden
hotkey
check "the hotkey shows it then" shown
check "with the focus then" front carat
shot 10-login
launchctl bootout "gui/$(id -u)" "$AGENT"
pkill -x carat
check "quits once more" not_running
rm -f "$AGENT" "$SETTINGS"

open --stdout "$OUT/carat.log" --stderr "$OUT/carat.log" "$APP"
check "welcomes on the first start" windows_are 2
sleep 1
shot 11-welcome-1
press 36
shot 11-welcome-2
press 36
shot 11-welcome-3
press 36
check "closes the welcome after its last page" windows_are 1
sleep 2 # until the settings are saved
pkill -x carat
check "quits after the welcome" not_running
open --stdout "$OUT/carat.log" --stderr "$OUT/carat.log" "$APP"
check "starts again" shown
sleep 3
check "without the welcome" windows_are 1
pkill -x carat
cp ~/Library/Logs/DiagnosticReports/carat* "$OUT/" 2>/dev/null
echo "--- carat's messages"
cat "$OUT/carat.log"
exit $FAILED
