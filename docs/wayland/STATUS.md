# Status: things to test and to do

The single place for what's left. Design details are in the numbered
notes ([README](README.md)).

## To test (needs real hardware or a real session)

- [x] **Tablet** ([004](004-tablet.md#to-verify-with-a-tablet)): pressure,
      barrel buttons, cursors, positions at 150% (#4581), and the stylus
      while the mouse is over another window (#5917) confirmed.
- [ ] **Tablet eraser end**: needs a pen with an eraser.
- [ ] **Custom cursors at 125%**: were blurry, now shown 1:1 with a
      viewport (verified headless on sway at 1.25).
- [ ] **External GPU** ([007](007-vulkan.md#to-verify-on-a-real-session)):
      move the main window to the eGPU's monitor and back (a new
      `VK: Using …` line in the log each time), then Disconnect while
      Aseprite renders on the internal GPU.
- [ ] **Touchpad pinch** ([008](008-desktop-integration.md)): zooms the
      canvas.
- [ ] **Eyedropper outside the window** ([008](008-desktop-integration.md)):
      drag from the foreground color, release outside Aseprite, pick a
      color with the portal (xdg-desktop-portal-wlr).
- [ ] **App icon** ([008](008-desktop-integration.md)) shown by the
      compositor.
- [ ] **IME preedit** ([006](006-text-input.md)): composing text is shown
      while typing.
- [ ] **Focus with multiple windows** ([008](008-desktop-integration.md)):
      after creating a sprite (Preview window opens), the main window
      has the keyboard focus.
- [ ] **Drag & drop** ([003](003-clipboard-dnd.md)): a file from a file
      manager onto the window.
- [ ] **GPU acceleration at 150%** ([007](007-vulkan.md)): sharp, no
      glitches, resizing is smooth.
- [ ] **Touch screen** ([008](008-desktop-integration.md)): no device to
      test, and kosmos doesn't expose `wl_touch` yet.

Found by the GUI tests on sway and fixed: a click right after a window
under the pointer closed (without moving the mouse) went to the widget
that was under the mouse before, even in another window.

Confirmed on a real kosmos session: core window/input, HiDPI 150%
(sharp), native and custom cursors, tabs, Vulkan rendering, portal file
dialogs, clipboard, IME commit, multiple windows (menus, dialogs,
dropdowns, color popup pinning).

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
