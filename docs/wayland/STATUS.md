# Status: things to test and to do

The single place for what's left. Design details are in the numbered
notes ([README](README.md)).

## To test (needs real hardware or a real session)

- [x] **Tablet** ([004](004-tablet.md#to-verify-with-a-tablet)): pressure,
      barrel buttons, cursors, positions at 150% (#4581), and the stylus
      while the mouse is over another window (#5917) confirmed.
- [ ] **Tablet eraser end**: needs a pen with an eraser.
- [x] **External GPU** ([007](007-vulkan.md#to-verify-on-a-real-session)):
      moving to the eGPU and back (the crash moving back is fixed,
      confirmed). The eGPU is NVIDIA (proprietary driver): Vulkan
      rendering works on it.
- [ ] **eGPU Disconnect** while Aseprite renders on the internal GPU.
- [ ] **Eyedropper outside the window** ([008](008-desktop-integration.md)):
      Aseprite calls the portal, but on a live session of kosmos (the fork author's private compositor)
      xdg-desktop-portal-wlr fails (`slurp -p` returns no point; works
      on a headless kosmos). Tracked in kosmos `.bugs` #y8j1.
- [x] **IME preedit with fcitx5 + mozc** ([006](006-text-input.md)): the
      endless commit loop that disconnected Aseprite is fixed (confirmed
      on kosmos).
- [ ] **Focus with multiple windows** ([008](008-desktop-integration.md)):
      after creating a sprite (Preview window opens), the main window
      has the keyboard focus.
- [x] **Drag & drop** ([003](003-clipboard-dnd.md)): images from
      Firefox (fixed, confirmed).
- [ ] **Touch screen** ([008](008-desktop-integration.md)): no device to
      test, and kosmos doesn't expose `wl_touch` yet.

Fixed and confirmed: custom cursors were blurry at 125% (now shown 1:1
with a viewport).

Fixed: when the compositor closes the connection, Aseprite exits with
"Lost connection with the Wayland compositor: ..." (with the protocol
error if there is one) instead of crashing in static destructors
(GPU resources released after their Vulkan device).

Found by the GUI tests on sway and fixed: a click right after a window
under the pointer closed (without moving the mouse) went to the widget
that was under the mouse before, even in another window.

Confirmed on a real kosmos session: core window/input, HiDPI 150%
(sharp), native and custom cursors, tabs, Vulkan rendering (sharp at
125%, smooth resizing), moving to the eGPU, portal file
dialogs, clipboard, IME commit, multiple windows (menus, dialogs,
dropdowns, color popup pinning), touchpad pinch zoom, app icon,
tablet (pressure, buttons, cursors, scaling).

## To do

- [x] **Popup placement**: menus, submenus, context menus, and
      combobox lists flip around their item/point (anchors from
      `ui::fit_bounds()` callers). [002](002-multiple-windows.md)
- [ ] **Color management** (`color-management-v1`): every screen is
      assumed sRGB. Blocked on compositor support (kosmos doesn't have
      it).
- [ ] **Tablet pads** (buttons/rings/strips) are ignored; pen
      tilt/rotation aren't in `os::Event` (Aseprite doesn't use them).
- [x] **Preedit when the focus moves**: the composed text stays in the
      field (commit on focus out); fcitx5 + mozc discards its
      composition, so nothing is duplicated. [006](006-text-input.md)
- [ ] **Pointer warp**: `setMousePosition()` does nothing
      (`pointer-warp-v1`); `System::mousePosition()` only knows positions
      inside our windows.
- [ ] **Script dialogs** with multiple windows: untested.
- [x] **Skia pipeline cache**: saved per GPU/driver in
      `$XDG_CACHE_HOME/aseprite/vulkan/`. [007](007-vulkan.md)

## Upkeep

- [x] **CI** (`.github/workflows/wayland-fork.yml`): builds the Wayland
      (upstream Skia and Vulkan Skia) and X11 configurations and runs the
      headless GUI tests ([tests/wayland](../../tests/wayland/README.md))
      on sway on each push. Run them locally on kosmos with
      `tests/wayland/run.sh -a build/bin/aseprite`.
- [x] **Upstream sync**: upstream `main` is merged daily and tested
      before it lands ([upstream-sync.md](upstream-sync.md)); needs the
      `SYNC_TOKEN` secret.
- [ ] **Skia releases**: tag the `tmathews/skia` fork to rebuild the
      Vulkan package when Aseprite moves to a new Skia.

## Upstream

The owner contacts the Aseprite team privately; nothing is posted on
upstream's trackers. Fixes in this fork that also apply to upstream
are documented here for them to find:

- `SkiaSurface::uploadBitmapAsTexture()`: GPU textures were never
  cached on Vulkan (every draw uploaded again) and, on GL, the stolen
  texture is never deleted. Fixed with `SkImages::TextureFromImage()`
  (laf commit `[skia] Fix slow and leaking GPU texture uploads`,
  details in [007](007-vulkan.md)).
- `int` overflow in `distance_squared()` / `limit_least()`
  (`src/ui/fit_bounds.cpp`), only reachable with windows very far
  apart (the fork's virtual window origins).
