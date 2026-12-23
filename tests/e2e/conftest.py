import os
import shutil
from pathlib import Path

import pytest

from carat import Carat

PROGRAM = os.environ["CARAT"]
RESULTS = Path(os.environ["RESULTS"])


@pytest.hookimpl(hookwrapper=True)
def pytest_runtest_makereport(item, call):
    report = (yield).get_result()
    if report.when == "call":
        item.failed = report.failed


@pytest.fixture
def carat(request, tmp_path):
    """carat, not started yet. A failed test leaves a screenshot and the log in the results."""
    app = Carat(tmp_path / "desktop", PROGRAM)
    try:
        app.start_desktop()
        yield app
        errors = app.qml_errors()
        if getattr(request.node, "failed", True) or errors:
            app.screenshot(RESULTS / f"{request.node.name}.png")
            if app.log.exists():
                shutil.copy(app.log, RESULTS / f"{request.node.name}.log")
        assert not errors, "QML errors in the log:\n" + "\n".join(errors)
    finally:
        app.stop_desktop()
