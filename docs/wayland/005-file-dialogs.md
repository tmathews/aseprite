# 005: Native file dialogs through the portal

Status: implemented. Tested against a fake FileChooser portal on a
private D-Bus; not yet with a real portal backend.

Addresses: #3974, #4351, #4565, #4648, #5073, #5160, #5840 (zenity/
kdialog problems), #2756.

## Design

* New `dlgs/file_dialog_portal.cpp`: `org.freedesktop.portal.FileChooser`
  (`OpenFile`/`SaveFile`) over a private libdbus-1 connection. Works
  with any portal backend (GTK, KDE, termfilechooser, ...), and inside
  sandboxes. No zenity/kdialog on Wayland builds.
* The dialog is parented to our window with an `xdg-foreign-unstable-v2`
  handle (`parent_window = "wayland:<handle>"`), exported on a private
  `wl_event_queue` of the same connection (laf-dlgs doesn't depend on
  laf-os).
* Options: `handle_token` (the Response signal is subscribed before the
  call, using the predictable request path), `modal`, `multiple`,
  `directory`, `current_folder` (as a byte string), `current_name`,
  `filters` with case-insensitive globs (`*.[pP][nN][gG]`), and an
  "All formats" filter for open dialogs; the default extension is the
  current filter when saving.
* If there is no portal (or it fails) `show()` returns `Error` and
  Aseprite uses its own file selector.
* Aseprite disables native dialogs on Linux by default (because of
  zenity/kdialog). Wayland builds enable them by default
  (`src/app/pref/preferences.cpp`).

## Results (fake portal on a private bus)

| Check | Result |
|---|---|
| Ctrl+O → `OpenFile` with parent handle, filters, folder | Correct |
| Returned `file://` URI with `%20` | Decoded, file opened |
| Save As → `SaveFile` with folder, name, `.aseprite` filter preselected | Correct, file saved |
| No portal on the bus | Falls back to Aseprite's file selector |

## Pitfalls

* Testing with `dbus-run-session` and the default config auto-starts
  the real `xdg-desktop-portal` and its backends from the system's
  service files, with the caller's environment (so a real picker can
  open on the live desktop). Use a bus config without `<servicedir>`.
* While the dialog is open we don't dispatch Wayland events (as the
  X11 zenity dialog didn't process X events): the window isn't
  repainted and a compositor may flag it as not responding after its
  ping timeout. TODO: dispatch from a laf-provided callback.
