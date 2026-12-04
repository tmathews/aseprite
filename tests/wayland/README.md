# Wayland GUI tests

Headless tests for the Wayland backend: each test starts a compositor
with a virtual output (own `XDG_RUNTIME_DIR`, private D-Bus without
service activation), runs Aseprite inside, drives it with
`zwlr_virtual_pointer_v1` / `zwp_virtual_keyboard_v1` input, and checks
the Wayland protocol log (`WAYLAND_DEBUG`), files, the clipboard, and
screenshots (`grim`).

```sh
tests/wayland/run.sh -a build/bin/aseprite            # kosmos if installed, else sway
tests/wayland/run.sh -c sway -a build/bin/aseprite    # sway (used in CI)
tests/wayland/run.sh -k -a build/bin/aseprite test_draw   # one test, keep logs
```

(kosmos is the fork author's private compositor; everyone else uses
sway.)

Requirements: `kosmos` or `sway`, `grim`, `wl-clipboard`, `dbus-daemon`,
Python 3 with GObject introspection (`python-gobject`), a C compiler,
and the wayland/xkbcommon development files.

| Tool | Purpose |
|---|---|
| `tools/inject.c` | Virtual pointer and keyboard input |
| `tools/fakeime.c` | An input method (input-method-v2) that sends a preedit and a commit |
| `tools/fake_portal.py` | Fake xdg-desktop-portal (FileChooser, Screenshot.PickColor) that logs calls |
| `tools/bus.conf` | Session bus without service directories (nothing can be auto-started) |
| `tools/png_diff.py` | Pixel differences between screenshots |

Coordinates are relative to the window content; `tests.sh` has the
layout for each compositor (`layout()`).
