import json
import re

from carat import SCREEN, wait_until


def test_shell_answers(carat):
    carat.start()
    assert carat.shell("echo $((6 * 7)) $TERM") == "42 xterm-256color"
    x, y, width, height = carat.terminal()
    assert (x, y, width) == (0, 0, SCREEN[0])
    assert abs(height - SCREEN[1] / 2) < 20


def test_quits(carat):
    carat.start()
    carat.quit()


def test_quits_with_the_shell(carat):
    carat.start()
    carat.type("exit\n")
    carat.wait_for_exit()


def test_version_and_help(carat):
    assert re.fullmatch(r"carat \d+\.\d+\.\d+\S*", carat.launch("--version").stdout.strip())
    assert "--toggle" in carat.launch("--help").stdout


def test_shell_does_not_get_appimage_variables(carat):
    carat.start()
    assert carat.shell("env | grep -cE '^(APPIMAGE|APPDIR|LD_LIBRARY_PATH|QT_PLUGIN_PATH)='") == "0"


def test_runs_a_command(carat):
    carat.start("-e", "/bin/sh", "-c", 'echo "$0 $1" > "$HOME/ran"; sleep 60', "one", "two", wait=False)
    ran = carat.home / "ran"
    wait_until(lambda: ran.exists() and ran.read_text() == "one two\n", "the command has run", 20)


def test_broken_settings_file(carat):
    carat.config.mkdir(parents=True)
    (carat.config / "settings.json").write_text('{ "settings": {')
    carat.start()
    assert carat.shell("echo works") == "works"


def test_default_settings_are_not_saved(carat):
    carat.config.mkdir(parents=True)
    settings = json.dumps({"settings": {"welcomeShown": True, "windowHeightPercent": 80}, "profile": {}})
    (carat.config / "settings.json").write_text(settings)
    carat.start("--default-settings")
    assert carat.terminal()[3] < SCREEN[1] * 0.6
    carat.quit()
    assert (carat.config / "settings.json").read_text() == settings
