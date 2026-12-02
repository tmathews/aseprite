# 001: Core Wayland backend

Status: step one implemented (laf `os/wayland`), tested on a headless
kosmos compositor. See [Results](#results) for what was verified and
what is still missing.

## Goal

A laf `os` backend that runs Aseprite as a native Wayland client with
one main window: create the window, draw into it, get keyboard and
pointer input, resize and maximize, and exit cleanly. No XWayland, no
libX11 at link time.

Addresses: #5417 (SIGSEGV without an X server), #3448 (umbrella),
#4540 and #5235 (maximize/restore), #3155 (negative screen
coordinates), #941 (batch mode requires a display), and part of
#5028 and #2065 (X11 motion-event lag).

## What laf asks of a backend

The X11 backend is about 3,700 lines, most of it in
`os/x11/window.cpp`. The pieces map like this:

| laf (X11) | Wayland equivalent |
|---|---|
| `x11/system.*`, `x11/x11.cpp` (Display connection) | `wl_display`, registry, bound globals |
| `x11/event_queue.cpp` (`select()` on the X fd plus a wakeup fd) | Same pattern: `wl_display_prepare_read` → `poll()` on the Wayland fd plus the wakeup fd → `read_events` → `dispatch_pending` |
| `x11/window.*` | `wl_surface` + `xdg_surface` + `xdg_toplevel` |
| `skia/skia_window_x11.cpp` raster path (`XPutImage`) | `wl_shm` buffer pool, double-buffered, `damage_buffer` + `commit` |
| `skia/skia_window_x11.cpp` GL path (GLX) | Vulkan (`VK_KHR_wayland_surface`, Skia Ganesh Vulkan); a later step. No EGL/GL path |
| `x11/keys.cpp` (keysym → `os::KeyScancode`) | xkbcommon keymap from `wl_keyboard`; the keysym table can be shared |
| `x11/xinput.cpp` (tablet) | `tablet-v2`, see the tablet note |
| `x11/screen.cpp`, `x11/monitor.cpp` | `wl_output` + `xdg-output`, for scale and name only |
| `x11/cursor.*` | `cursor-shape-v1`, falling back to `wl_cursor` themes |
| `x11/dnd.*` | `wl_data_device`, see the clipboard note |

Built as `os/wayland/*` with `skia/skia_window_wayland.*`, selected by
a CMake option. In this fork it replaces X11 as the Linux default;
X11 stays in the tree untouched.

## Defaults that keep the first step small

Two upstream preferences shrink step one considerably:

* `gpu_acceleration` defaults to `false`, so the raster path is what
  most users run. Step one implements only `wl_shm`. GPU acceleration
  comes later and uses Vulkan only (see below).
* `multiple_windows` ("UI with multiple windows") defaults to
  `false`. With it off, menus, dialogs, and tooltips are drawn inside
  the main window and no extra native windows are created. Step one
  supports only this mode and forces it off when running on Wayland.
  Popups and dialogs as real Wayland surfaces are their own design,
  [002](002-multiple-windows.md), and need decisions first.

## Interface methods that change meaning

Wayland clients cannot know or set their global position. These
`os::Window` methods need explicit behavior:

| Method | Behavior on Wayland |
|---|---|
| `frame()`, `contentRect()` | Origin is always (0, 0); size is the real size |
| `setFrame()` | Applies the size only; the position is ignored |
| `restoredFrame()` | Size from the last non-maximized configure |
| `setMousePosition()` | Not possible. Only `pointer-constraints` + `pointer-warp-v1` where available; otherwise ignored. Must audit what Aseprite uses it for |
| `captureMouse()` / `releaseMouse()` | Nearly free: Wayland gives an implicit grab while a button is held |
| `performWindowAction(Move/Resize*)` | `xdg_toplevel.move` / `.resize`, using the serial of the triggering button event |
| `activate()` | `xdg-activation-v1` if a token is available; otherwise ignored |
| `screen()` | The `wl_output` the surface entered most recently |
| `setIcons()` | `xdg-toplevel-icon-v1` where available |

`os::System::mousePosition()` (global) has no Wayland answer. Callers
need an audit; the likely fix is to answer with the last known
surface-local position.

## Decorations

Request server-side decorations through `xdg-decoration`. When the
compositor refuses (GNOME/Mutter does), the options are to link
libdecor or let Aseprite draw its own title bar, which it already
does for non-desktop windows. Since GNOME and KDE are not targets
for this fork, step one asks for server-side decorations and runs
undecorated if refused. Revisit if anyone asks.

## Scaling

See [HiDPI policy](#hidpi-policy).

## GPU acceleration: Vulkan only

The fork does not implement an EGL/GL path. GPU acceleration uses
Skia's Ganesh Vulkan backend (`GrDirectContexts::MakeVulkan`), which
fits laf's existing `GrDirectContext`-based `sk_grCtx()`, presenting
through a `VK_KHR_wayland_surface` swapchain.

Aseprite's prebuilt Skia (`aseprite/skia` release `m151-a90155cff0`,
Linux x64) is built without Vulkan: its `args.gn` leaves
`skia_use_vulkan` unset and `libskia.a` contains no `GrVkGpu`. So:

* Vulkan is a CMake option, off by default. A default build uses the
  upstream prebuilt Skia and the `wl_shm` raster path.
* Enabling it requires Skia built with `skia_use_vulkan=true`. Skia
  is BSD-licensed, so the fork can publish its own prebuilt Skia with
  Vulkan enabled, unlike Aseprite binaries.

## Headless and batch mode (#941)

Two separate cases, both required:

* **No compositor at all** (servers, CI, scripts). `aseprite -b`
  renders sprites on the CPU and never needs a window, so it must not
  touch Wayland. The compositor connection opens only when the first
  window is created, not when `os::System` is created, and the build
  must not require a running compositor or GPU. If the GUI is
  requested and the connection fails, exit with a clear message
  instead of crashing.
* **GUI on a headless compositor** (UI tests and screenshots in CI).
  `sway --headless` and weston's headless backend have no GPU, so
  this relies on the `wl_shm` path. CI should run the GUI this way.

`wl_shm` is the Wayland way to hand a compositor a CPU-drawn buffer;
it is not involved in the first case.

## Dependencies

`libwayland-client`, `wayland-protocols` + `wayland-scanner` (build
time), `xkbcommon`. Vulkan (loader + headers) only when the Vulkan
option is enabled.

## Open questions

* Whether to keep both backends compiled in the fork and choose at
  runtime. Current answer: no. The fork runs Wayland only. The X11
  backend stays in the tree and CI still compiles it, so shared laf
  changes stay acceptable upstream.
* How much of `x11/keys.cpp` can be shared code instead of copied.

## Results

Built with `-DLAF_LINUX_BACKEND=wayland` and tested in a headless
compositor (kosmos with the pixman renderer), driving it with
synthetic input from `zwlr_virtual_pointer_v1` and
`zwp_virtual_keyboard_v1`:

| Check | Result |
|---|---|
| `aseprite -b` with no `WAYLAND_DISPLAY`, no `XDG_RUNTIME_DIR` | Works (version, load/scale/save a PNG) |
| GUI with no compositor | Prints "Cannot connect to a Wayland compositor" (upstream X11: SIGSEGV with no message, #5417) |
| Window maps, server-side decorations | Works |
| Pointer: menus, clicks, drawing strokes | Works, positions correct |
| Wheel zoom (value120/discrete) | Works |
| Keyboard shortcuts (Ctrl+N), typing, Tab, Enter | Works |
| Key repeat (client-side timerfd) | Works, follows the compositor's rate/delay |
| Seat gaining a keyboard after startup | Works |
| Compositor close button → save prompt → clean exit | Works |
| Copy/paste inside Aseprite | Works (no crash), but not shared with other apps |

Then on a real kosmos session (laptop panel, 2026-12-02):

| Check | Result |
|---|---|
| Resize and maximize from the compositor | Works |
| Touchpad two-finger pan, news panel scrolling | Works (smoothness needs more use) |
| Wheel zoom, drawing, focus changes | Works |
| Native and custom cursors | Works |
| Tab clicks | Was broken (`mousePosition()` returned 0,0), fixed |
| 150% display scale | Was blurry (2x buffer downscaled), sharp with fractional-scale-v1 |
| First-run Screen Scaling at 1.0 display scale | 200% |

## HiDPI policy

laf works in device pixels on Wayland. The desktop scale never
changes the UI size by itself: Aseprite's own Screen Scaling
(100%/200%/...) is the only UI scale, so every UI pixel is a whole
number of device pixels at any desktop scale, including fractional
ones. Buffers are drawn at the exact device size (fractional-scale-v1
+ viewporter, or integer buffer scales without them).

To make up for that, the first run picks Screen Scaling = 2 × the
desktop scale (200% at 1x, 300% at 1.5x, 400% at 2x), using the new
`os::Screen::scaleFactor()` (from xdg-output on Wayland, 1.0 on other
platforms).

## Known gaps after step one

* **Clipboard** still goes through `clip`, which only speaks X11
  (xcb). Without XWayland nothing is shared with other apps. Needs
  `wl_data_device` (clipboard note).
* **File dialogs** still run zenity/kdialog. To be replaced by the
  portal FileChooser.
* **libX11 is still linked indirectly**: Skia's GL backend pulls in
  `libGL` → `libGLX` → `libX11`, and `clip` links `libxcb`. laf's `os`
  layer itself uses no X11. Both go away with the Vulkan-only Skia
  build and the Wayland clipboard.
* **Dead keys / compose** are not handled yet (xkb_compose), nor IME
  (`text-input-v3`).
* **Tablet input**: none yet (`tablet-v2`).
* **App icon**: none yet (`xdg-toplevel-icon-v1`); compositors use the
  `.desktop` file matching the `aseprite` app_id.
