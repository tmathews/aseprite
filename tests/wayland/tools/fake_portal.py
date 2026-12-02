#!/usr/bin/env python3
# Fake org.freedesktop.portal.FileChooser for tests: logs the call and
# answers with the file given in $FAKE_PORTAL_URI (or cancels if it's
# "cancel").
import os, sys, json
from gi.repository import Gio, GLib

XML = """
<node>
  <interface name="org.freedesktop.portal.FileChooser">
    <method name="OpenFile">
      <arg type="s" name="parent_window" direction="in"/>
      <arg type="s" name="title" direction="in"/>
      <arg type="a{sv}" name="options" direction="in"/>
      <arg type="o" name="handle" direction="out"/>
    </method>
    <method name="SaveFile">
      <arg type="s" name="parent_window" direction="in"/>
      <arg type="s" name="title" direction="in"/>
      <arg type="a{sv}" name="options" direction="in"/>
      <arg type="o" name="handle" direction="out"/>
    </method>
    <property name="version" type="u" access="read"/>
  </interface>
  <interface name="org.freedesktop.portal.Screenshot">
    <method name="PickColor">
      <arg type="s" name="parent_window" direction="in"/>
      <arg type="a{sv}" name="options" direction="in"/>
      <arg type="o" name="handle" direction="out"/>
    </method>
    <property name="version" type="u" access="read"/>
  </interface>
</node>
"""
LOG = os.environ.get("FAKE_PORTAL_LOG", "/dev/stderr")
URI = os.environ.get("FAKE_PORTAL_URI", "file:///tmp/picked%20file.png")

def on_call(conn, sender, path, iface, method, params, invocation):
    if method == "PickColor":
        parent, options = params.unpack(); title = ""
    else:
        parent, title, options = params.unpack()
    token = options.get("handle_token", "t")
    req = "/org/freedesktop/portal/desktop/request/%s/%s" % (sender[1:].replace(".", "_"), token)
    opts = {}
    for k, v in options.items():
        if isinstance(v, (bytes, bytearray)) or (isinstance(v, list) and v and isinstance(v[0], int)):
            opts[k] = bytes(v).rstrip(b"\0").decode()
        else:
            opts[k] = v
    with open(LOG, "a") as f:
        f.write(json.dumps({"method": method, "parent": parent, "title": title, "options": opts}, default=str) + "\n")
    invocation.return_value(GLib.Variant("(o)", (req,)))
    def respond():
        if method == "PickColor":
            body = GLib.Variant("(ua{sv})", (0, {"color": GLib.Variant("(ddd)", (0.2, 0.4, 0.6))}))
        elif URI == "cancel":
            body = GLib.Variant("(ua{sv})", (1, {}))
        else:
            body = GLib.Variant("(ua{sv})", (0, {"uris": GLib.Variant("as", [URI])}))
        conn.emit_signal(sender, req, "org.freedesktop.portal.Request", "Response", body)
        return False
    GLib.timeout_add(200, respond)

def get_prop(conn, sender, path, iface, name):
    return GLib.Variant("u", 4)

node = Gio.DBusNodeInfo.new_for_xml(XML)
def on_bus(conn, name):
    for iface in node.interfaces:
        conn.register_object("/org/freedesktop/portal/desktop", iface, on_call, get_prop, None)
Gio.bus_own_name(Gio.BusType.SESSION, "org.freedesktop.portal.Desktop", 0, on_bus, None, lambda *a: sys.exit(1))
GLib.MainLoop().run()
