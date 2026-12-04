# 002: Popups and multiple windows

Status: implemented, tested headless with `multiple_windows = true`;
color popup pinning confirmed on a real session of kosmos (the fork author's private compositor). Builds on [001](001-core-backend.md).

Related issues: #3030, #3255, #2920, and the Sway/niri
centered-menu reports in #3448.

## The problem

Upstream's "UI with multiple windows" option (`multiple_windows`,
off by default) turns every non-main `ui::Window` into its own native
window. `ui::Manager` (`src/ui/manager.cpp`, the
`get_multiple_displays()` branch) creates each one as borderless,
floating, parented to the main window, and placed at absolute screen
coordinates (`WindowSpec::Position::Frame`). Wayland clients cannot
place windows, so compositors put them wherever they like. That is
why menus appear centered on Sway and niri under XWayland.

laf is never told what a window *is*. It only gets flags (borderless,
floating, parent, modal), but Wayland needs a role: a popup is an
`xdg_popup` positioned relative to its parent, a dialog is an
`xdg_toplevel` the compositor places.

## Decisions

1. **Aseprite tells laf the kind of window.** Add a kind to
   `os::WindowSpec` and set it in `ui::Manager`. Guessing from flags
   is out.
2. **Popups (menus, dropdowns, tooltips) use `xdg_popup`.** These are
   positioned relative to their parent, which Wayland supports.
3. **Dialogs are placed by the compositor.** They are `xdg_toplevel`
   with a parent; Aseprite does not choose their position.
4. **Other floating windows open wherever the compositor puts them**,
   and the user moves them freely. Aseprite only loses the ability
   to choose the starting position.
5. **Any feature that depends on Aseprite positioning windows itself
   is disabled on Wayland** instead of emulated.

## Window kinds

| Kind | Aseprite windows | Wayland |
|---|---|---|
| `Main` | `MainWindow` (desktop) | `xdg_toplevel` |
| `Menu` | `MenuBoxWindow`, submenus | `xdg_popup` with grab; submenus are popups of popups |
| `Popup` | `PopupWindow` subclasses: color, palette, brush, font, dynamics, timeline config, combobox lists | `xdg_popup` with grab |
| `Tooltip` | `TipWindow` | `xdg_popup` without grab |
| `Dialog` | Modal `Window`s, `Alert`, script `Dialog`s | `xdg_toplevel` + `set_parent`; `xdg-dialog-v1` `set_modal` when modal |
| `Utility` | Non-modal floating windows such as `PreviewEditorWindow` | `xdg_toplevel` + `set_parent` |

## Popups

`ui::fit_bounds()` (`src/ui/fit_bounds.cpp`) is where Aseprite
places native popups today: it computes a frame next to an anchor and
flips it when it would go off screen. `xdg_positioner` does the same
job, so for popups the backend needs the anchor rectangle in parent
coordinates, a preferred side, and flip/slide flags. That means
`fit_bounds` passes intent (anchor + gravity) to laf instead of a
finished absolute frame. Without a compositor that honors the
positioner, the fallback is the parent-relative offset, which Wayland
always allows.

Other popup details:

* An `xdg_popup` grab needs the serial of the input event that opened
  it. Menus and dropdowns open from clicks or keys, so the backend
  tracks the latest serial.
* The compositor dismisses a grabbing popup on an outside click
  (`popup_done`). That maps to the existing
  `ClickBehavior::CloseOnClickOutsideHotRegion` close path.
* `xdg_popup` cannot be dragged. Pinning a `ColorPopup`
  (`PopupWindowPin`) turns it into a floating window, so on Wayland
  that means destroying the popup and creating a `Utility` toplevel.
  It will not stay exactly where it was.

## Dialogs and floating windows

* Aseprite draws its own title bar on non-main windows. Dragging it
  calls `performWindowAction(WindowAction::Move)`, which maps to
  `xdg_toplevel.move`. Resizing from edges maps to
  `xdg_toplevel.resize`. Both already exist in laf's interface.
* Those windows keep Aseprite's own decorations and must not also get
  server-side ones.

## Disabled or degraded on Wayland

* **Remembered window positions** (`Window::lastNativeFrame()`).
  Only the size is restored.
* **Scripts setting a dialog's position** (`Dialog.bounds` in
  `src/app/script/dialog_class.cpp`). The size applies; the position
  is ignored. Must be documented for script authors.
* **Opening a dialog on a specific monitor** (#3030): whichever
  output the compositor picks, usually the parent's.

## Interface changes

* `os::WindowSpec`: add `kind` (above), plus anchor rectangle and
  gravity for popup kinds.
* `os::Window`: no new methods expected. `setFrame()` on a popup
  repositions it through `xdg_popup.reposition`; on toplevels it
  changes only the size.
* `ui::Manager` and `ui::fit_bounds`: set the kind and pass anchors
  instead of absolute frames. These are the only Aseprite-side
  changes. They are platform-neutral and would also be correct on
  Windows and macOS.

## Order

Step one in 001 keeps `multiple_windows` forced off. This note is
implemented after the core backend works, starting with menus and
tooltips (the visible bug), then dialogs, then pinning.

## Implementation notes

* `os::WindowSpec::Kind` is set in `ui::Manager::_openWindow()` with
  `dynamic_cast` (`MenuBoxWindow` → Menu, `TipWindow` → Tooltip,
  `PopupWindow` → Popup, foreground → Dialog, else Utility).
* **Popup anchors** (`os::WindowSpec::popupAnchor(rect, side)`, set
  from `ui::Window::setPopupAnchor()` in the `fit_bounds()` logic of
  the caller): Aseprite can't flip popups itself on Wayland (it doesn't
  know where its window is on the screen), the compositor can. The
  backend makes the `xdg_positioner` from the anchor:

  | Side | Used by | Anchor / gravity | Constraint adjustment |
  |---|---|---|---|
  | `AtPoint` | context menus (`Menu::showPopup()`) | 1x1 at the click, top-left / bottom-right | flip X+Y, slide |
  | `BelowAnchor` | menu bar menus, combobox lists | item, bottom-left / bottom-right | flip Y, slide |
  | `RightOfAnchor` | submenus | parent menu at the item's height, top-right / bottom-right (offset to align the first item) | flip X, slide |

  Other popups (no anchor) use a 1x1 anchor at the requested frame
  origin (clamped inside the parent, the rest goes in the offset) and
  only slide. `test_context_menu_flips` checks a context menu at the
  bottom opens above the clicked point.
* Popups get an origin in the coordinate space of their top-level
  window (from `xdg_popup.configure`), so `frame()`, `contentRect()`
  and `System::mousePosition()` are consistent between the main window
  and its popups (Aseprite compares "screen" positions across
  displays, e.g. moving from a menu back to the menu bar).
* Child popups are destroyed before their parents (protocol error
  otherwise). `popup_done` closes the window with a CloseWindow event.
* Dialogs: client-side decorations (Aseprite's own title bar);
  dragging the title calls `performWindowAction(Move)` →
  `xdg_toplevel.move`.
* `AppLeave` is deferred until the end of the event batch, because the
  keyboard focus moves between our top-level and its grabbing popups.

* **Top-levels don't share a screen space.** Aseprite finds the window
  under the mouse with `nativeWindow->frame().contains(screenPos)`
  (`Manager::pickFromScreenPos()`). With every top-level at (0,0), a
  click on the main window went to the Preview window (opened after
  the New Sprite dialog), and nothing could be clicked (reported after
  saving through the portal, which opens no window of ours but
  followed a dialog). Each extra top-level now gets a far-away origin
  (multiples of 65536 in x) in a virtual screen space; `screen()` and
  `listScreens()` include copies of the outputs in those spaces so
  `fit_bounds()`/`limit_least()` keep popups inside their top-level.
  This exposed an `int` overflow in `limit_least()`'s
  `distance_squared()` (fixed with 64-bit integers).
* **Kind detection uses `isMoveable()`**: combobox lists are plain
  `Window`s (not `PopupWindow`) that can't be moved, so they're
  popups.

## Results (headless kosmos, `multiple_windows = true`)

| Check | Result |
|---|---|
| File menu | `xdg_popup` with grab, correct position |
| Submenu (Export) | `xdg_popup` of the menu, correct position |
| Click outside | Popups destroyed child-first |
| New Sprite dialog | Separate top-level, centered by the compositor |
| Drag dialog by its title | `xdg_toplevel.move`, moved |
| Tool tooltip | Non-grabbing `xdg_popup` next to the button |
| Preview window | Separate utility top-level |
| `multiple_windows = false` | Unchanged (one top-level, no popups) |
| Dialog + Preview, then menus | Menus open (were dead before) |
| File > Save As (portal), then Edit menu | Saved, menu opens |
| Combobox in Preferences dialog | Popup under the field, selection works |

Not tested yet: script dialogs, fractional scales with popups.
