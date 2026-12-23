"""Prints the windows of carat as JSON, read through accessibility (what screen readers use), with
what is on the screen in those named in the arguments ("*": in any other).
A process of its own: every test has its own session bus."""
import json
import sys

import gi
gi.require_version("Atspi", "2.0")
from gi.repository import Atspi, GLib


def describe(item, inside=True):
    try:
        area = item.get_extents(Atspi.CoordType.SCREEN)
        states = item.get_state_set()
        # Everything on a hidden page has no size.
        inside = inside and area.width > 0
        children = [item.get_child_at_index(i) for i in range(item.get_child_count())] if inside else []
        return {
            "role": item.get_role_name(),
            "name": item.get_name() or "",
            "area": [area.x, area.y, area.width, area.height],
            "checked": states.contains(Atspi.StateType.CHECKED),
            "children": [describe(child) for child in children if child],
        }
    except GLib.Error:  # gone in the meantime
        return {"role": "", "name": "", "area": [0, 0, 0, 0], "checked": False, "children": []}


desktop = Atspi.get_desktop(0)
apps = [desktop.get_child_at_index(i) for i in range(desktop.get_child_count())]
frames = [app.get_child_at_index(i) for app in apps if app for i in range(app.get_child_count())]
wanted, others = sys.argv[1:2], sys.argv[2:]
print(json.dumps([describe(frame, frame.get_name() in wanted or (wanted == ["*"] and frame.get_name() not in others))
                  for frame in frames if frame]))
