from carat import wait_until


def test_three_steps(carat):
    carat.start(welcome=True)
    carat.wait_window("Welcome")
    carat.wait_for("Welcome to carat", "Welcome")

    # The hotkey can be tried out here.
    carat.key("F12")
    carat.wait_hidden()
    carat.click("Show / hide: F12", "Welcome")
    carat.wait_shown()

    carat.click("Next", "Welcome")
    carat.click("Classic", "Welcome", "push button")
    wait_until(lambda: carat.settings()["activeProfileName"] == "Onyx", "the theme is chosen")
    carat.click("Next", "Welcome")
    carat.wait_for("Ctrl+Shift+T", "Welcome")
    carat.click("Start", "Welcome")
    carat.wait_no_window("Welcome")
    carat.wait_for_shell()

    # Only once.
    carat.quit()
    carat.start(welcome=True)
    carat.wait_for_shell()
    assert "Welcome" not in carat.visible_windows()


def test_skip(carat):
    carat.start(welcome=True)
    carat.wait_window("Welcome")
    carat.click("Skip", "Welcome")
    carat.wait_no_window("Welcome")
    carat.wait_for_shell()


def test_not_for_those_who_have_carat(carat):
    carat.config.mkdir(parents=True)
    (carat.config / "settings.json").write_text('{ "settings": {}, "profile": {} }')
    carat.start(welcome=True)
    carat.wait_for_shell()
    assert "Welcome" not in carat.visible_windows()
