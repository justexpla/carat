"""A desktop of its own (X server, window manager, session bus, home folder) with carat in it."""
import json
import os
import re
import shlex
import signal
import subprocess
import sys
import time
from pathlib import Path

SCREEN = (1280, 800)
DIALOGS = ("Welcome", "Settings", "About", "Credits")
TERMINAL = "terminal"  # its window: the title is that of the tab, and changes

# What a QML mistake looks like in the log.
QML_ERRORS = re.compile(r"\.qml:\d+|qrc:/|TypeError|ReferenceError|Binding loop|Cannot load QML")


def wait_until(check, what, timeout=10):
    """The first true result of check(); the tests wait for things to happen, never for a time."""
    end = time.monotonic() + timeout
    while True:
        result = check()
        if result:
            return result
        if time.monotonic() > end:
            raise AssertionError(f"Not within {timeout} s: {what}")
        time.sleep(0.1)


class Carat:
    def __init__(self, folder, program):
        self.folder = Path(folder)
        self.program = program
        self.home = self.folder / "home"
        self.config = self.home / ".config/carat"
        self.state = self.home / ".local/state/carat"
        self.log = self.folder / "carat.log"
        self.process = None
        self._helpers = []

        runtime = self.folder / "run"
        temp = self.folder / "tmp"
        for path in (self.home, runtime, temp):
            path.mkdir(parents=True)
        runtime.chmod(0o700)
        (self.home / ".bashrc").write_text("PS1='$ '\n")
        self.env = {
            "PATH": os.environ["PATH"],
            "HOME": str(self.home),
            "SHELL": "/bin/bash",
            "LANG": "C.UTF-8",
            "TMPDIR": str(temp),
            "XDG_RUNTIME_DIR": str(runtime),
            "QT_LINUX_ACCESSIBILITY_ALWAYS_ON": "1",
        }

    # DESKTOP #################################################################

    def start_desktop(self):
        read, write = os.pipe()
        self._helper("Xvfb", "-displayfd", str(write), "-screen", "0", "%dx%dx24" % SCREEN,
                     "-nolisten", "tcp", pass_fds=[write])
        os.close(write)
        with os.fdopen(read) as number:
            self.env["DISPLAY"] = ":" + number.readline().strip()
        bus = self._helper("dbus-daemon", "--session", "--nofork", "--print-address",
                           stdout=subprocess.PIPE, text=True)
        self.env["DBUS_SESSION_BUS_ADDRESS"] = bus.stdout.readline().strip()
        self._helper("openbox")
        wait_until(lambda: "window id" in self.run("xprop", "-root", "_NET_SUPPORTING_WM_CHECK"),
                   "the window manager is running")
        self.windows()  # starts the accessibility bus, which carat looks for at its start

    def _helper(self, *command, stdout=subprocess.DEVNULL, **options):
        process = subprocess.Popen(command, env=self.env, stdout=stdout, stderr=subprocess.DEVNULL,
                                   start_new_session=True, **options)
        self._helpers.append(process)
        return process

    def stop_desktop(self):
        if self.running():
            self.process.kill()
            self.process.wait()
        for helper in reversed(self._helpers):
            helper.terminate()
            helper.wait()

    def run(self, *command, timeout=15):
        return subprocess.run(command, env=self.env, capture_output=True, text=True, timeout=timeout).stdout

    def screenshot(self, path):
        self.run("import", "-window", "root", str(path))

    # CARAT ###################################################################

    def start(self, *options, welcome=False, wait=True):
        """Starts carat and waits for its shell, unless told otherwise."""
        if not welcome:
            options = ("--no-welcome",) + options
        with open(self.log, "ab") as log:
            self.process = subprocess.Popen([self.program, *options], env=self.env, cwd=self.home,
                                            stdout=log, stderr=log)
        if wait:
            wait_until(self.terminal, "the terminal window is shown", 20)
            if not welcome:
                self.wait_for_shell()

    def launch(self, *options):
        """Another launch of carat, as from a menu or a hotkey of the desktop."""
        return subprocess.run([self.program, *options], env=self.env, cwd=self.home, timeout=20,
                              capture_output=True, text=True)

    def running(self):
        return self.process is not None and self.process.poll() is None

    def quit(self):
        self.key("ctrl+shift+q")
        self.wait_for_exit()

    def wait_for_exit(self):
        wait_until(lambda: not self.running(), "carat has quit")
        assert self.process.returncode == 0

    def qml_errors(self):
        text = self.log.read_text(errors="replace") if self.log.exists() else ""
        return [line for line in text.splitlines() if QML_ERRORS.search(line)]

    def settings(self):
        return json.loads((self.config / "settings.json").read_text())["settings"]

    def session(self):
        """The saved tabs: they follow every change after half a second."""
        try:
            return json.loads((self.state / "session.json").read_text())["windows"][0]
        except (FileNotFoundError, ValueError):
            return {"currentWorkspace": 0, "workspaces": []}

    def tab_counts(self):
        return [len(workspace["tabs"]) for workspace in self.session()["workspaces"]]

    # KEYS AND THE SHELL ######################################################

    def key(self, *keys):
        self.run("xdotool", "key", "--delay", "40", *keys)

    def type(self, text):
        """A line break at the end presses Enter."""
        self.run("xdotool", "type", "--delay", "15", text.rstrip("\n"))
        if text.endswith("\n"):
            self.key("Return")

    def shell(self, command):
        """Runs a command in the terminal by typing it; returns its output."""
        output = self.folder / "output"
        done = self.folder / "done"
        done.unlink(missing_ok=True)
        self.type(f"{command} > {shlex.quote(str(output))}; touch {shlex.quote(str(done))}\n")
        wait_until(done.exists, f"the shell has run: {command}")
        return output.read_text().strip()

    def wait_for_shell(self):
        """The shell answers what is typed: a new tab needs a moment."""
        ready = self.folder / "ready"
        ready.unlink(missing_ok=True)

        def answers():
            self.key("ctrl+u")
            self.type(f"touch {shlex.quote(str(ready))}\n")
            time.sleep(0.3)
            return ready.exists()
        wait_until(answers, "the shell answers", 20)

    # WINDOWS #################################################################

    def visible_windows(self):
        """{ title: (x, y, width, height) } of the windows on the screen."""
        found = {}
        for window in self.run("xdotool", "search", "--onlyvisible", "--class", "carat").split():
            lines = self.run("xdotool", "getwindowgeometry", "--shell", window).splitlines()
            area = dict(line.split("=") for line in lines if "=" in line)
            if area:
                name = self.run("xdotool", "getwindowname", window).strip()
                found[name] = tuple(int(area[key]) for key in ("X", "Y", "WIDTH", "HEIGHT"))
        return found

    def terminal(self):
        """The place of the terminal window, or None if it is hidden."""
        for name, area in self.visible_windows().items():
            if name not in DIALOGS and area[2] > 200:
                return area
        return None

    def active_window(self):
        return self.run("xdotool", "getactivewindow", "getwindowname").strip()

    def wait_shown(self):
        return wait_until(self.terminal, "the terminal is shown")

    def wait_hidden(self):
        wait_until(lambda: not self.terminal(), "the terminal is hidden")

    def wait_window(self, title):
        wait_until(lambda: title in self.visible_windows(), f"the window {title} is open")

    def wait_no_window(self, title):
        wait_until(lambda: title not in self.visible_windows(), f"the window {title} is closed")

    def windows(self, inside=""):
        """All windows, hidden ones too; with their contents only the one asked for."""
        names = ["*", *DIALOGS] if inside == TERMINAL else [inside]
        output = self.run(sys.executable, str(Path(__file__).with_name("a11y.py")), *names)
        return json.loads(output or "[]")

    def find(self, name, window, role=None):
        """What is on the screen in this window under this name, or None."""
        def search(item):
            if item["name"] == name and item["area"][2] > 0 and role in (None, item["role"]):
                return item
            return next(filter(None, map(search, item["children"])), None)
        return next(filter(None, (search(item) for frame in self.windows(window) for item in frame["children"])), None)

    def wait_for(self, name, window, role=None):
        return wait_until(lambda: self.find(name, window, role), f"“{name}” is shown in {window}")

    def click(self, name, window, role=None):
        x, y, width, height = self.wait_for(name, window, role)["area"]
        self.click_at(x + width // 2, y + height // 2)

    def click_at(self, x, y, button=1):
        self.run("xdotool", "mousemove", str(x), str(y), "click", str(button))

    def menu(self, item):
        """Chooses from the menu of a right click in the terminal."""
        self.click_at(SCREEN[0] // 2, 250, button=3)
        self.click(item, TERMINAL, "menu item")

    def open_settings(self, page):
        self.menu("Settings")
        self.wait_window("Settings")
        self.click(page, "Settings", "list item")

    # NOTIFICATIONS ###########################################################

    def start_notification_daemon(self):
        """What shows the notifications in a real desktop; this one only writes them down."""
        self._notifications = self.folder / "notifications"
        self._daemon = self._helper(sys.executable, str(Path(__file__).with_name("notifications.py")),
                                    str(self._notifications))
        wait_until(self._notifications.exists, "the notification daemon is running")

    def notifications(self):
        """[title, text] of each one so far."""
        return [json.loads(line) for line in self._notifications.read_text().splitlines()]

    def click_notification(self):
        self._daemon.send_signal(signal.SIGUSR1)
