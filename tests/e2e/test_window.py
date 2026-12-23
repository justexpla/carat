from carat import SCREEN, wait_until


def test_hotkey_hides_and_shows(carat):
    carat.start()
    carat.key("F12")
    carat.wait_hidden()
    carat.key("F12")
    carat.wait_shown()
    # The focus is back too: the shell gets what is typed.
    assert carat.shell("echo back") == "back"


def test_commands_from_outside(carat):
    carat.start()
    for option, shown in [("--toggle", False), ("--toggle", True), ("--hide", False), ("--hide", False),
                          ("--show", True), ("--show", True)]:
        assert carat.launch(option).returncode == 0
        carat.wait_shown() if shown else carat.wait_hidden()
    assert carat.shell("echo back") == "back"


def test_second_launch_shows_the_first(carat):
    carat.start()
    carat.key("F12")
    carat.wait_hidden()
    assert carat.launch().returncode == 0  # it returns: there is no second carat
    carat.wait_shown()
    assert len(carat.visible_windows()) == 1


def test_starts_hidden(carat):
    carat.start("--hidden", wait=False)
    wait_until(carat.windows, "carat is up", 20)
    assert not carat.terminal()
    carat.key("F12")
    carat.wait_shown()
    carat.wait_for_shell()


def test_fullscreen(carat):
    carat.start()
    carat.key("F11")
    wait_until(lambda: carat.terminal() == (0, 0, *SCREEN), "the window is fullscreen")
    carat.key("F11")
    wait_until(lambda: carat.terminal() and carat.terminal()[3] < SCREEN[1], "the window is as before")
    assert carat.shell("echo works") == "works"
