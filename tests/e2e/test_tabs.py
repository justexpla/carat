import json

from carat import wait_until


def wait_tabs(carat, counts):
    """counts: the tabs of each workspace."""
    wait_until(lambda: carat.tab_counts() == counts, f"the tabs are {counts}")


def current_tab(carat):
    session = carat.session()
    return session["workspaces"][session["currentWorkspace"]]["currentIndex"]


def test_open_switch_close(carat):
    carat.start()
    first = carat.shell("echo $$")
    carat.key("ctrl+shift+t")
    wait_tabs(carat, [2])
    carat.wait_for_shell()
    second = carat.shell("echo $$")
    assert first != second

    carat.key("alt+1")
    assert carat.shell("echo $$") == first
    carat.key("ctrl+Tab")
    assert carat.shell("echo $$") == second

    carat.key("ctrl+shift+w")
    wait_tabs(carat, [1])
    assert carat.shell("echo $$") == first


def test_new_tab_opens_in_the_same_folder(carat):
    (carat.home / "project").mkdir()
    carat.start()
    carat.shell("cd project")
    carat.key("ctrl+shift+t")
    carat.wait_for_shell()
    assert carat.shell("pwd") == str(carat.home / "project")


def test_exit_closes_only_its_tab(carat):
    carat.start()
    first = carat.shell("echo $$")
    carat.key("ctrl+shift+t")
    wait_tabs(carat, [2])
    carat.wait_for_shell()
    carat.type("exit\n")
    wait_tabs(carat, [1])
    assert carat.shell("echo $$") == first


def test_last_tab_closes_carat(carat):
    carat.start()
    carat.key("ctrl+shift+w")
    carat.wait_for_exit()


def test_tabs_come_back(carat):
    (carat.home / "project").mkdir()
    carat.start()
    carat.key("ctrl+shift+t")
    carat.wait_for_shell()
    carat.shell("cd project")
    carat.quit()
    assert carat.tab_counts() == [2]

    carat.start()
    assert carat.tab_counts() == [2]
    assert current_tab(carat) == 1
    assert carat.shell("pwd") == str(carat.home / "project")


def test_workspaces(carat):
    carat.state.mkdir(parents=True)
    tab = {"title": "", "dir": str(carat.home), "contents": ""}
    (carat.state / "session.json").write_text(json.dumps({"version": 2, "windows": [{
        "currentWorkspace": 0,
        "workspaces": [{"name": "Work", "currentIndex": 0, "tabs": [tab]},
                       {"name": "Home", "currentIndex": 1, "tabs": [tab, tab]}]}]}))
    carat.start()
    first = carat.shell("echo $$")
    carat.key("ctrl+alt+Next")
    wait_until(lambda: carat.session()["currentWorkspace"] == 1, "the second workspace is shown")
    carat.wait_for_shell()
    assert carat.shell("echo $$") != first
    # A new tab goes to the workspace on the screen.
    carat.key("ctrl+shift+t")
    wait_tabs(carat, [1, 3])
    carat.key("ctrl+alt+Prior")
    assert carat.shell("echo $$") == first
    assert [workspace["name"] for workspace in carat.session()["workspaces"]] == ["Work", "Home"]
