# 004: Pen tablets

Status: implemented, **not tested with real hardware yet**.

Addresses: #3176 (detecting stylus/eraser), #5917 (stylus ignored
while the mouse pointer is outside the window), #4581 (cursor offset
with desktop scaling), #4905 (wrong cursor with a tablet), #6013,
#2539.

## Design

* Bind `zwp_tablet_manager_v2` (version 1, enough for tools; v2 adds
  pad dials) and get the `zwp_tablet_seat_v2` of our seat. When a
  client binds it, compositors stop emulating the mouse for the
  tablet: positions come straight from the tablet in surface
  coordinates, so there is no X11-style device-name matching
  (`x11StylusId`) and no offset from pointer mapping.
* Each `zwp_tablet_tool_v2` accumulates the events of a frame and
  emits laf mouse events at `frame`: MouseEnter on proximity in,
  MouseMove, MouseDown/Up(Left) for the tip, MouseLeave on proximity
  out (releasing the tip if needed).
* `PointerType`: eraser tools → `Eraser`, pens/brushes/pencils/
  airbrushes → `Pen`, tablet mice/lenses → `Cursor`.
* Pressure is normalized from 0–65535; it's reset on up/proximity.
* Stylus buttons follow GTK: `BTN_STYLUS` → middle, `BTN_STYLUS2` →
  right, `BTN_STYLUS3` → X1.
* Each tool has its own cursor: `cursor-shape-v1` through
  `wp_cursor_shape_manager_v1_get_tablet_tool_v2`, or a cursor surface
  per tool for theme/custom cursors. The cursor code is shared with
  the pointer (`Wayland::applyCursor()` with a `CursorTarget`).
* Pads (express keys, rings, strips) are ignored for now.
* Listeners are filled field by field so the code builds with both
  `unstable/tablet/tablet-unstable-v2.xml` and the newer
  `stable/tablet/tablet-v2.xml` (whose structs have more fields).

## To verify with a tablet

1. Pressure in the pencil with dynamics enabled.
2. Eraser end switches to the eraser tool (Aseprite's "eraser"
   pointer type handling).
3. Stylus works while the mouse pointer is over another window
   (#5917).
4. Positions are exact at 150% desktop scale (#4581).
5. Cursor shape over the canvas and UI with the pen (#4905).
6. Barrel buttons (middle/right click).
