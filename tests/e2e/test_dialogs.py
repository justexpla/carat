import pytest

from carat import TERMINAL, wait_until


def open_from_menu(carat, item):
    """The menu of a right click in the terminal."""
    carat.click_at(640, 250, button=3)
    carat.click(item, TERMINAL, "menu item")


@pytest.fixture
def settings(carat):
    carat.start()
    open_from_menu(carat, "Settings")
    carat.wait_window("Settings")
    return carat


def test_settings_pages(settings):
    settings.wait_for("System theme", "Settings")
    # General: every page of the list, by something only this page has.
    for page, content in [("Window", "Hide on focus loss"), ("Tabs", "Max tab width"), ("About", "Check for updates")]:
        settings.click(page, "Settings", "list item")
        settings.wait_for(content, "Settings")
    settings.click("Profiles", "Settings", "page tab")
    for page in ("Font", "Screen", "Effects", "Frame", "Performance", "Colors"):
        settings.click(page, "Settings", "page tab")
    settings.click("Hotkeys", "Settings", "page tab")
    settings.wait_for("Show / hide the terminal", "Settings")


def test_changed_hotkey_works_at_once(settings):
    settings.click("Hotkeys", "Settings", "page tab")
    settings.click("F12", "Settings")
    settings.wait_for("Press a key...", "Settings")
    settings.key("F10")
    settings.wait_for("F10", "Settings")
    settings.key("alt+F4")
    settings.wait_no_window("Settings")
    settings.key("F10")
    settings.wait_hidden()
    settings.key("F12")
    settings.key("F10")
    settings.wait_shown()
    wait_until(lambda: settings.settings()["toggleShortcut"] == "F10", "the hotkey is saved")


def test_about(carat):
    carat.start()
    open_from_menu(carat, "About")
    carat.wait_window("About")
    version = carat.launch("--version").stdout.split()[1]
    carat.wait_for(f"Version {version}", "About")
    carat.click("Credits", "About")
    carat.wait_window("Credits")


def test_find(carat):
    carat.start()
    carat.shell("echo hidden")
    carat.key("ctrl+shift+f")
    carat.type("echo")
    carat.key("Return", "Escape")
    # Nothing of it went to the shell, and the shell has the focus again.
    assert carat.shell("echo works") == "works"


def test_copy_and_paste(carat):
    carat.start()
    carat.run("sh", "-c", "printf 'echo pasted' | timeout 8 xclip -selection clipboard >/dev/null 2>&1 &")
    wait_until(lambda: "pasted" in carat.run("xclip", "-o", "-selection", "clipboard"), "the clipboard is set")
    carat.key("ctrl+shift+v")
    assert carat.shell("") == "pasted"


def test_theme_hotkey(carat):
    carat.start()
    carat.key("ctrl+shift+d")
    wait_until(lambda: (carat.config / "settings.json").exists()
               and carat.settings()["activeProfileName"] != "Emerald", "another theme is saved")
