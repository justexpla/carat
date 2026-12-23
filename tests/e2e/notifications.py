"""A notification daemon that writes what it is asked to show to a file, a JSON line each.
SIGUSR1 stands for a click on the last one."""
import json
import signal
import sys

from gi.repository import Gio, GLib

INTERFACE = "org.freedesktop.Notifications"
PATH = "/org/freedesktop/Notifications"
XML = f"""<node><interface name="{INTERFACE}">
  <method name="Notify">
    <arg type="s" direction="in"/><arg type="u" direction="in"/><arg type="s" direction="in"/>
    <arg type="s" direction="in"/><arg type="s" direction="in"/><arg type="as" direction="in"/>
    <arg type="a{{sv}}" direction="in"/><arg type="i" direction="in"/><arg type="u" direction="out"/>
  </method>
  <signal name="ActionInvoked"><arg type="u"/><arg type="s"/></signal>
</interface></node>"""

shown = 0


def on_call(connection, sender, path, interface, method, parameters, invocation):
    global shown
    shown += 1
    title, text = parameters.unpack()[3:5]
    with open(sys.argv[1], "a") as file:
        file.write(json.dumps([title, text]) + "\n")
    invocation.return_value(GLib.Variant("(u)", (shown,)))


def on_click():
    bus.emit_signal(None, PATH, INTERFACE, "ActionInvoked", GLib.Variant("(us)", (shown, "default")))
    return True


bus = Gio.bus_get_sync(Gio.BusType.SESSION)
bus.register_object(PATH, Gio.DBusNodeInfo.new_for_xml(XML).interfaces[0], on_call, None, None)
Gio.bus_own_name_on_connection(bus, INTERFACE, Gio.BusNameOwnerFlags.NONE,
                               lambda *_: open(sys.argv[1], "a").close(), None)
GLib.unix_signal_add(GLib.PRIORITY_DEFAULT, signal.SIGUSR1, on_click)
GLib.MainLoop().run()
