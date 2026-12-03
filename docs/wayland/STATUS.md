# Status: things to test and to do

The single place for what's left. Design details are in the numbered
notes ([README](README.md)).

## To test (needs real hardware or a real session)

- [x] **Tablet** ([004](004-tablet.md#to-verify-with-a-tablet)): pressure,
      barrel buttons, cursors, positions at 150% (#4581), and the stylus
      while the mouse is over another window (#5917) confirmed.
- [ ] **Tablet eraser end**: needs a pen with an eraser.
- [ ] **External GPU disconnect** ([007](007-vulkan.md#to-verify-on-a-real-session)):
      Disconnect while Aseprite renders on the internal GPU (moving
      between GPUs is confirmed).
- [ ] **Eyedropper outside the window** ([008](008-desktop-integration.md)):
      Aseprite calls the portal, but on the live kosmos session
      xdg-desktop-portal-wlr fails (`slurp -p` returns no point; works
      on a headless kosmos). Tracked in kosmos `.bugs` #y8j1.
- [ ] **IME preedit with fcitx5 + mozc** ([006](006-text-input.md)): it
      disconnected Aseprite (endless commit loop); fixed and verified
      headless with a real fcitx5 + mozc on sway. Retest on kosmos.
- [ ] **Focus with multiple windows** ([008](008-desktop-integration.md)):
      after creating a sprite (Preview window opens), the main window
      has the keyboard focus.
- [ ] **Drag & drop** ([003](003-clipboard-dnd.md)): an image from
      Firefox did nothing (only local files were supported); now the
      image itself is used (verified headless). Retest from Firefox, and
      a file from a file manager.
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
125%, smooth resizing), moving between GPUs (eGPU), portal file
dialogs, clipboard, IME commit, multiple windows (menus, dialogs,
dropdowns, color popup pinning), touchpad pinch zoom, app icon,
tablet (pressure, buttons, cursors, scaling).

## To do

- [ ] **Popup placement**: popups slide to stay on screen; menus should
      flip around the item instead (pass anchors and gravity from
      `ui::fit_bounds()` to the backend). [002](002-multiple-windows.md)
- [ ] **Color management** (`color-management-v1`): every screen is
      assumed sRGB. Blocked on compositor support (kosmos doesn't have
      it).
- [ ] **Tablet pads** (buttons/rings/strips) are ignored; pen
      tilt/rotation aren't in `os::Event` (Aseprite doesn't use them).
- [ ] **Preedit when the focus moves**: if a text field loses the focus
      while composing, the inserted preedit stays in it.
      [006](006-text-input.md)
- [ ] **Pointer warp**: `setMousePosition()` does nothing
      (`pointer-warp-v1`); `System::mousePosition()` only knows positions
      inside our windows.
- [ ] **Script dialogs** with multiple windows: untested.
- [ ] **Skia pipeline cache**: Vulkan pipelines are compiled again on
      each start (small delay on the first frames).

## Upkeep

- [x] **CI** (`.github/workflows/wayland-fork.yml`): builds the Wayland
      (upstream Skia and Vulkan Skia) and X11 configurations and runs the
      headless GUI tests ([tests/wayland](../../tests/wayland/README.md))
      on sway on each push. Run them locally on kosmos with
      `tests/wayland/run.sh -a build/bin/aseprite`.
- [ ] **Rebase** on upstream `main` regularly.
- [ ] **Skia releases**: tag the `tmathews/skia` fork to rebuild the
      Vulkan package when Aseprite moves to a new Skia.

## Outreach (the owner's call)

- [ ] Comment on aseprite/aseprite#3448 with links to the fork and these
      notes.
- [ ] Report upstream bugs found here, with fixes they can take:
      - GPU texture uploads leak and flush on every upload
        (`SkiaSurface::uploadBitmapAsTexture()`), laf commit
        `[skia] Fix slow and leaking GPU texture uploads`.
      - `int` overflow in `limit_least()` (`ui/fit_bounds.cpp`).
