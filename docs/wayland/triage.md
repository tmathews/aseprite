# Linux issue triage

Snapshot of open issues in aseprite/aseprite as of 2026-12-02: the
95 labeled `linux` plus 36 found by searching for Wayland, X11, and
desktop names. Each was classified from the issue text and comments
alone; nothing has been reproduced yet. Confidence reflects that.

| Category | Issues |
|---|---|
| Fixed by a native Wayland backend | 42 |
| The backend must design for these | 11 |
| Independent of the backend (still relevant on Wayland) | 17 |
| Build and packaging | 41 |
| Needs a reproduction | 7 |
| Not Linux-specific (found by keyword search) | 13 |

## Fixed by a native Wayland backend

| Issue | Area | Protocols | Conf. | Why |
|---|---|---|---|---|
| [#1854](https://github.com/aseprite/aseprite/issues/1854) Can't paste from native clipboard on Linux | clipboard-dnd | wl_data_device | medium | Crash/freeze pasting external images is in the X11 clip implementation (INCR/TARGETS handling, munmap invalid pointer); a new wl_data_device clipboard path replaces that code. |
| [#2024](https://github.com/aseprite/aseprite/issues/2024) Crash when pasting | clipboard-dnd | wl_data_device | low | Paste crash with native clipboard on Linux, same family as #1854/#2382 in X11 clip code; vague report. |
| [#2382](https://github.com/aseprite/aseprite/issues/2382) Crash when pasting from clipboard [X11] | clipboard-dnd | wl_data_device | high | Crash (heap corruption) pasting screenshot clipboard on X11, title literally [X11]; native Wayland clipboard path avoids the X11 clip code (though image decoding must be robust). |
| [#3547](https://github.com/aseprite/aseprite/issues/3547) Crash accessing native clipboard on Steam Deck / SteamOS | clipboard-dnd | wl_data_device | medium | Crash reading native clipboard image specs on SteamOS (X11 clip path); replaced by Wayland data_device clipboard, though the File>New clipboard probe must be non-blocking. |
| [#3609](https://github.com/aseprite/aseprite/issues/3609) Linux - Drag and drop leaves the dragged image thumbnail onscreen | clipboard-dnd | wl_data_device | high | Stuck DnD thumbnail occurs only on X11 per reporter (not on Wayland session); XDND handling is replaced by wl_data_device DnD. |
| [#5669](https://github.com/aseprite/aseprite/issues/5669) On Linux drag-and-drop does not work on GNOME and Nautilus file manager | clipboard-dnd | wl_data_device, text/uri-list | high | DnD from Nautilus fails on GNOME Wayland via XWayland (Dolphin works); native wl_data_device DnD accepting text/uri-list (and application/vnd.portal.filetransfer) fixes the XWayland bridge issue. |
| [#948](https://github.com/aseprite/aseprite/issues/948) Hide soft cursor when mouse leaves window | cursor | wl_pointer enter/leave, cursor-shape-v1 | medium | Soft cursor left behind when pointer exits is an X11 leave-event race; wl_pointer.leave is reliable per-surface so the backend can hide it deterministically. |
| [#1676](https://github.com/aseprite/aseprite/issues/1676) Adjustable window refresh rate | cursor | cursor-shape-v1, wl_surface frame callback | medium | Choppy 60Hz cursor on 144Hz monitor comes from software cursor; compositor-drawn hardware cursor and frame callbacks tied to display refresh fix it. |
| [#2098](https://github.com/aseprite/aseprite/issues/2098) Laggy windows movement when using non-native cursors | cursor | cursor-shape-v1, wp_cursor_shape / wl_pointer.set_cursor | medium | Laggy window movement with non-native cursors on X11 (same as #2065); Wayland cursor surfaces/hardware cursors avoid the Xcursor path. |
| [#2983](https://github.com/aseprite/aseprite/issues/2983) Mouse cursor is rendered in a wrong location, every time the cursor style changes and until you move the mouse | cursor | cursor-shape-v1, wl_pointer.set_cursor hotspot | medium | Custom cursor drawn at wrong position after style changes on AMD/X11 (Xcursor update issue); Wayland wl_pointer.set_cursor with explicit hotspot replaces this path. |
| [#4905](https://github.com/aseprite/aseprite/issues/4905) Wrong cursor icon while painting with tablet (Linux) | cursor | tablet-v2 zwp_tablet_tool_v2.set_cursor, cursor-shape-v1 | medium | Cursor gets stuck on wrong icon only with tablet on KDE Wayland via XWayland; native tablet tools have their own set_cursor so the backend must set cursor per tool, which fixes the XWayland mismatch. |
| [#2671](https://github.com/aseprite/aseprite/issues/2671) Shift+PrintScreen "freezes" the gnome shell | input-keyboard |  | medium | Shift+PrintScreen freezes GNOME Shell because Aseprite grabs/overrides the pointer under X11; Wayland clients cannot grab input globally, so this class of bug disappears. |
| [#3846](https://github.com/aseprite/aseprite/issues/3846) Alt-tab changes selected tool | input-keyboard | wl_keyboard enter/leave, xdg-shell | medium | Alt pressed for Alt-Tab is seen but release is lost on focus change under X11; wl_keyboard.leave/enter with pressed-keys array lets the backend reset modifier state deterministically (must still be implemented correctly). |
| [#1021](https://github.com/aseprite/aseprite/issues/1021) Cursor Lags in Fedora 23 | input-pointer | wl_pointer frame | low | Cursor lag on Fedora/i3 is one of the X11 mouse-event throughput issues tracked in #3119; native Wayland pointer events with frame batching and hardware cursor plausibly avoid it. |
| [#2065](https://github.com/aseprite/aseprite/issues/2065) Bad performance when dragging with a mouse | input-pointer | wl_pointer frame, cursor-shape-v1 | medium | Dragging lag fixed by enabling native cursors, pointing at X11 Xcursor/custom cursor + high-rate motion events; one reporter says it is gone on Sway. |
| [#3119](https://github.com/aseprite/aseprite/issues/3119) Performance issues on Linux | input-pointer | wl_pointer frame, tablet-v2 | medium | Umbrella Linux perf issue; Wayland gives frame-grouped events and frame-callback pacing, but app-side event coalescing/background processing is still needed. |
| [#3155](https://github.com/aseprite/aseprite/issues/3155) Aseprite doesn't recognize mouse events at negative screen positions | input-pointer |  | high | Mouse ignored on monitors at negative coordinates under sway/XWayland (global-coordinate math); Wayland pointer coordinates are surface-local so this disappears. |
| [#4422](https://github.com/aseprite/aseprite/issues/4422) Mouse teleports when changing tools using hotkeys | input-pointer | wl_pointer | low | Cursor position jumps on tool change on Linux only, suspected X11 multi-device/XInput pointer confusion; Wayland wl_pointer gives single surface-local coordinates, but unconfirmed (labelled we-cannot-reproduce). |
| [#2539](https://github.com/aseprite/aseprite/issues/2539) Slow when using pen. Linux. | input-tablet | tablet-v2 | medium | Pen much slower than mouse under (X)Wayland; listed in #3119; native tablet-v2 events with frame batching replace XInput2 path. |
| [#2940](https://github.com/aseprite/aseprite/issues/2940) Double click not working when using a wacom tablet. | input-tablet | tablet-v2 | medium | Pen double-click not registering on Linux via XInput; tablet-v2 tool button/tip events let the backend synthesize clicks properly (also seen on Windows, so app logic may share blame). |
| [#3176](https://github.com/aseprite/aseprite/issues/3176) Recognizing tablet / stylus / pen / eraser on Linux | input-tablet | tablet-v2 | high | Fragile XInput name matching for stylus/eraser; zwp_tablet_v2 explicitly exposes tools, types (pen/eraser) and pressure, solving detection entirely. |
| [#4581](https://github.com/aseprite/aseprite/issues/4581) Cursor offset using Huion 950P on Linux | input-tablet | tablet-v2, fractional-scale-v1, wp_viewporter | high | Tablet cursor offset appears only with desktop scaling != 100% under XWayland; native tablet-v2 surface-local coords with proper scale handling eliminate the mismatch. |
| [#5832](https://github.com/aseprite/aseprite/issues/5832) [Linux] Stylus input causes keyboard shortcuts to stop working until new pen stroke is made | input-tablet | tablet-v2 | medium | Stylus button shortcuts on X11 break subsequent shortcuts until new stroke; with tablet-v2 stylus buttons arrive as tool button events with clear state, though driver-emitted keystrokes may still need care. |
| [#5897](https://github.com/aseprite/aseprite/issues/5897) Pen Pressure doesn't work in Linux Mint on Huion Kamvas Pro 12 | input-tablet | tablet-v2 | low | Pen pressure not working via X11 with OpenTabletDriver; reporter says fixed in 1.3.18-beta3, native tablet-v2 pressure would also cover it. |
| [#5917](https://github.com/aseprite/aseprite/issues/5917) Stylus Input Ignored while Mouse Cursor is Outside Aseprite | input-tablet | tablet-v2, wl_pointer | high | Under XWayland the stylus is ignored unless the mouse pointer is inside the window (xwayland-tablet device); native tablet-v2 proximity_in on the surface delivers stylus events independently of wl_pointer focus. |
| [#6013](https://github.com/aseprite/aseprite/issues/6013) Input not detected from tablet. | input-tablet | tablet-v2 | medium | On GNOME (Wayland, Ubuntu 26.04) with OpenTabletDriver, tablet gets a separate cursor and no input reaches Aseprite under XWayland; native tablet-v2 handling should receive it. |
| [#3448](https://github.com/aseprite/aseprite/issues/3448) Wayland support | other | xdg-shell, xdg_popup, fractional-scale-v1, wp_viewporter | high | The umbrella request: segfault without XWayland, XWayland tearing, sway centering menus, blurry fractional scaling; this is exactly what the backend delivers. |
| [#2920](https://github.com/aseprite/aseprite/issues/2920) Aseprite 1.3 dialogs freeze the whole desktop | popups-multiwindow | xdg-shell xdg_popup, xdg_toplevel set_parent | medium | Multi-window dialogs going fullscreen and freezing the desktop on Openbox is X11 WM interaction; Wayland backend must map dialogs to xdg_toplevel with parent and menus to xdg_popup. |
| [#3255](https://github.com/aseprite/aseprite/issues/3255) Menus not visible on Linux while in fullscreen with native windows enabled | popups-multiwindow | xdg-shell xdg_popup | high | Menus invisible in fullscreen on DWM because they are separate toplevel windows; xdg_popup is always stacked above its parent, including in fullscreen. |
| [#5156](https://github.com/aseprite/aseprite/issues/5156) Can't select specific sub windows when using separate windows on Linux. | popups-multiwindow | xdg-shell xdg_popup, xdg_toplevel.set_parent | low | Separate-window mode sub-popups (brush/symmetry) click through on Linux; on Wayland these must be xdg_popups with grabs, which avoids X11 override-redirect/focus issues, but report is terse. |
| [#5711](https://github.com/aseprite/aseprite/issues/5711) Color selector frequently closes when currently in use | popups-multiwindow | xdg-shell xdg_popup, xdg_popup.grab | medium | Color selector popup closes randomly in multiple-windows mode on i3 X11, fixed by one-window mode; xdg_popup with explicit grab/dismiss semantics replaces X11 focus-based closing. |
| [#1428](https://github.com/aseprite/aseprite/issues/1428) Horrible screen tearing in Arch Linux | rendering-perf | wp_presentation, wl_surface frame callback | medium | Tearing under X11 with Nvidia; Wayland compositors present atomically so tearing goes away. |
| [#3153](https://github.com/aseprite/aseprite/issues/3153) Screen tearing on Arch Linux (Steam) | rendering-perf | wl_surface frame callback | high | Screen tearing on X11/AMD; Wayland compositing is tear-free by design. |
| [#3749](https://github.com/aseprite/aseprite/issues/3749) (Linux) Aseprite windows only lag while moving under X11 | rendering-perf | wl_shm, wp_viewporter | medium | Reporter says window-move lag occurs under X11 only; X11 MotionNotify flood/X11 blitting path goes away with native Wayland surfaces. |
| [#5028](https://github.com/aseprite/aseprite/issues/5028) Lag on Linux | rendering-perf | wl_shm, wp_presentation, frame callbacks | medium | General lag tied to X11 motion event flood and blit path; also reported on Wayland (via XWayland) and 4K, so a native backend with frame callbacks/event coalescing should help but app render perf remains. |
| [#5039](https://github.com/aseprite/aseprite/issues/5039) Lagging when dragging internal windows still 2025 Linux | rendering-perf | wl_shm, frame callbacks | medium | Dragging internal windows lag on Linux tied to X11 MotionNotify handling; native Wayland event loop with frame-paced redraws avoids it. |
| [#941](https://github.com/aseprite/aseprite/issues/941) Aseprite requires an active graphics context, even in batch mode | startup-crash |  | medium | Batch mode fails without DISPLAY because the X11/Allegro backend initializes a display; a Wayland-only build must init display lazily anyway, so headless -b should be made to work without WAYLAND_DISPLAY (verify `none`/lazy init path). |
| [#5417](https://github.com/aseprite/aseprite/issues/5417) SIGSEGV when running without an X server on Linux | startup-crash | wl_display, xdg-shell | high | Segfault when no X server (Sway without XWayland); a native Wayland backend is exactly the fix (and should fail gracefully if no compositor). |
| [#569](https://github.com/aseprite/aseprite/issues/569) Better support for tiling window managers | window-mgmt | xdg-shell xdg_toplevel configure | medium | Tiling WM not resizing content correctly is an X11 window-type/resize handling issue; xdg_toplevel configure-driven sizing on sway/Hyprland should handle this natively (reporter-era issue, may already be fixed). |
| [#4540](https://github.com/aseprite/aseprite/issues/4540) Window content displaced up and left | window-mgmt | xdg-shell xdg_toplevel, xdg-decoration | high | Root-caused by commenter to WindowX11::restoredFrame using XGetGeometry parent-relative coords plus Muffin quirk; Wayland clients cannot position themselves and restore size comes from configure, so this disappears. |
| [#4668](https://github.com/aseprite/aseprite/issues/4668) The Cyrillic characters in the title are not correct. | window-mgmt | xdg-shell xdg_toplevel.set_title | medium | Cyrillic title mangled because X11 title property encoding (WM_NAME vs _NET_WM_NAME UTF8) is wrong; xdg_toplevel.set_title is UTF-8 only. |
| [#5235](https://github.com/aseprite/aseprite/issues/5235) Maximizing is not reliable | window-mgmt | xdg-shell xdg_toplevel.set_maximized, configure states | high | Maximized state not restored on GNOME XWayland; xdg_toplevel.set_maximized before first commit plus configure state tracking makes this reliable. |

## The backend must design for these

| Issue | Area | Protocols | Conf. | Why |
|---|---|---|---|---|
| [#4515](https://github.com/aseprite/aseprite/issues/4515) Detect that the Linux Window Manager is getting the Alt shortcut instead of us | input-keyboard | xdg-shell xdg_toplevel.move | medium | Compositors (GNOME/KDE) still bind Alt/Super+drag on Wayland so native backend does not fix it; backend could detect lost pointer/compositor-initiated moves to warn the user. |
| [#4957](https://github.com/aseprite/aseprite/issues/4957) Touchscreen Support on Linux | input-pointer | wl_touch, pointer-gestures-unstable-v1 | high | Linux lacks touch pinch/pan that Windows has; Wayland backend must implement wl_touch and zwp_pointer_gestures (pinch/swipe) and map them to laf gesture events. |
| [#477](https://github.com/aseprite/aseprite/issues/477) Detect previous instance: open file / sprite as a new tab in existing Aseprite session / window | other |  | medium | Single-instance file opening needs an IPC mechanism (e.g. D-Bus/named pipe, xdg-activation-v1 to raise the existing window); not provided by any backend automatically. |
| [#3030](https://github.com/aseprite/aseprite/issues/3030) Windows/dialogs open on wrong display (v1.3-beta7, regression) | popups-multiwindow | xdg-shell xdg_toplevel set_parent, xdg_popup | high | Dialogs opening on wrong monitor: on Wayland clients cannot position toplevels, so dialogs must be parented (xdg_toplevel.set_parent / xdg-dialog-v1) or rendered as subsurfaces to stay on the right output. |
| [#3974](https://github.com/aseprite/aseprite/issues/3974) Mouse doesn't work on X11 native file dialog | portals | xdg-desktop-portal FileChooser | medium | Zenity dialog mouse input broken when launched from Home tab (likely X11 grab/focus interaction); Wayland backend should use the FileChooser portal with proper parent window handle instead of spawning zenity. |
| [#4351](https://github.com/aseprite/aseprite/issues/4351) Save color palette requires to manually enter type, else error "Cannot save a color palette in  format" | portals | xdg-desktop-portal FileChooser | high | Zenity does not append selected filter extension; FileChooser portal returns current_filter so the backend can append the extension itself. |
| [#4565](https://github.com/aseprite/aseprite/issues/4565) Native file picker on KDE | portals | xdg-desktop-portal FileChooser | high | Requests KDE-native file picker via xdg portals; a Wayland backend should use FileChooser portal which gives the DE-native dialog automatically. |
| [#4648](https://github.com/aseprite/aseprite/issues/4648) Use kdialog on KDE-based distros | portals | xdg-desktop-portal FileChooser | high | Choosing zenity vs kdialog is moot if the backend uses the FileChooser portal, which picks the DE-native dialog. |
| [#5073](https://github.com/aseprite/aseprite/issues/5073) wrong native dialog when opening via steam - linux | portals | xdg-desktop-portal FileChooser | high | Steam runtime environment makes kdialog/zenity selection wrong; FileChooser portal over D-Bus works from inside Steam runtime and uses the host DE dialog. |
| [#5160](https://github.com/aseprite/aseprite/issues/5160) Native file picker ignores default export extension preference | portals | xdg-desktop-portal FileChooser | high | Native dialog (KDE X11) defaults to .ase instead of configured .png; portal FileChooser supports current_filter/current_name so backend must pass default filter. |
| [#5840](https://github.com/aseprite/aseprite/issues/5840) Linux: add option to use Aseprite file selector, zenity, or kdialog | portals | xdg-desktop-portal FileChooser | high | Backend should add an xdg-desktop-portal option (and likely default) instead of only zenity/kdialog. |

## Independent of the backend (still relevant on Wayland)

| Issue | Why |
|---|---|
| [#533](https://github.com/aseprite/aseprite/issues/533) Handle migration of sprites from trial version to full version | Custom clipboard MIME type for layers is an app/clip-library feature; Wayland data_device can carry it but must be implemented explicitly. |
| [#951](https://github.com/aseprite/aseprite/issues/951) File dialog not listing folders on XFS filesystem | File dialog not listing folders on XFS is likely d_type/DT_UNKNOWN handling in base fs code; unrelated to display server (unless replaced by portal FileChooser). |
| [#1191](https://github.com/aseprite/aseprite/issues/1191) Aseprite follows symlinks to get filenames | Symlink resolution when normalizing filenames (commit 221e9bf) is app/base filesystem logic. |
| [#1375](https://github.com/aseprite/aseprite/issues/1375) Cursor lagging when over certain areas | Lag tied to Screen Scaling and crosshair-on-sprite also reported on macOS/Windows, so mostly render-path; native hardware cursor on Wayland might help. |
| [#1530](https://github.com/aseprite/aseprite/issues/1530) aseprite is not able to browse mounted exfat partition | exFAT folders treated as files in file dialog is a base fs directory-detection bug (same family as #951). |
| [#2253](https://github.com/aseprite/aseprite/issues/2253) Can't open the app | Segfault from config-file migration; app code, not display backend. |
| [#2982](https://github.com/aseprite/aseprite/issues/2982) Higher "UI Element Scaling" causes lag? (Possibly 4K related) | Lag at high UI scaling when maximized at 4K is mainly render cost; Wayland buffer-scale/fractional scaling lets screen scaling be done properly but app render cost remains. |
| [#4355](https://github.com/aseprite/aseprite/issues/4355) pcmanfm-qt linux file manager: "open with aseprite" says file is invalid | pcmanfm-qt passes file:// URIs on the command line; CLI argument parsing fix independent of windowing (though DnD/portal URIs also need decoding). |
| [#4356](https://github.com/aseprite/aseprite/issues/4356) Linux: Exporting and confirming without selecting output folder with 3-dots button will export to Home instead of last folder | Export output folder not retained when native folder dialog is cancelled; app logic bug present on macOS too. |
| [#4381](https://github.com/aseprite/aseprite/issues/4381) I can't open the theme folder or any other folder | Open-folder fails under Steam on Arch; launching xdg-open from Steam runtime, could be replaced by OpenURI portal but not a windowing bug. |
| [#4544](https://github.com/aseprite/aseprite/issues/4544) Application unresponsive after some time. | CPU spin traced via gdb to PlayState::onPlaybackTick after long uptime/suspend; reproduced on Wayland too, app timer logic. |
| [#5220](https://github.com/aseprite/aseprite/issues/5220) [bug] "Insert Text" tool calculates height wrongly | Text tool height cropping for certain fonts appears Linux-only; font/text-shaping code (fontconfig/FreeType), not windowing. |
| [#5260](https://github.com/aseprite/aseprite/issues/5260) OTB bitmap fonts render incorrectly | OTB bitmap font rendered via bilinear upscaling; font rendering code. |
| [#5272](https://github.com/aseprite/aseprite/issues/5272) Text Tool - Invalid size validation causes crash | Text tool font size combobox accepts non-numeric input leading to crash; UI validation code. |
| [#5392](https://github.com/aseprite/aseprite/issues/5392) Text Tool - All System Fonts are rendered as Unicode Fallback [LINUX] | System fonts all render as fallback on Linux; fontconfig/Skia font manager integration, independent of windowing. |
| [#5856](https://github.com/aseprite/aseprite/issues/5856) File Browser doesn't detect files in mounted folders | Built-in file browser does not list mounted partitions (and Steam-sandboxed visibility); filesystem enumeration/sandbox, possibly Steam runtime, not windowing. |
| [#5928](https://github.com/aseprite/aseprite/issues/5928) Memory leaks from fontconfig | LeakSanitizer noise from fontconfig; unrelated to windowing. |

## Build and packaging

| Issue | Why |
|---|---|
| [#821](https://github.com/aseprite/aseprite/issues/821) Build request: RPM file for linux distros. | RPM packaging request. |
| [#834](https://github.com/aseprite/aseprite/issues/834) Thumbnails on file managers | Freedesktop thumbnailer integration is desktop packaging, independent of display backend. |
| [#1574](https://github.com/aseprite/aseprite/issues/1574) Linux build currently installs extra files from vendored libraries | Install target installs vendored library files. |
| [#1602](https://github.com/aseprite/aseprite/issues/1602) aseprite installs bogus files | Duplicate of #1574: bogus installed files from bundled libs. |
| [#1603](https://github.com/aseprite/aseprite/issues/1603) Executable depends on the stabdalone harfbuzz even though it is bundled | Harfbuzz shared-library dependency / USE_SHARED_HARFBUZZ option. |
| [#1672](https://github.com/aseprite/aseprite/issues/1672) trying to compile for haiku os. | Haiku build fails on missing X11; a Wayland-only backend would change but not fix this (Haiku has no Wayland). |
| [#1771](https://github.com/aseprite/aseprite/issues/1771) Adding thumbnailing to ubuntu | Thumbnailer packaging contribution. |
| [#2344](https://github.com/aseprite/aseprite/issues/2344) Skia failure: Ninja can't find the SkShaper_harfbuzz.cpp file | Skia build failure (missing harfbuzz headers). |
| [#2345](https://github.com/aseprite/aseprite/issues/2345) ninja can't compile laf | laf link error (missing -lfreetype). |
| [#2468](https://github.com/aseprite/aseprite/issues/2468) [Aseprite Compiling] gn: command not found  [Linux/Ubuntu] | gn not found during Skia build. |
| [#2529](https://github.com/aseprite/aseprite/issues/2529) ninja build failed Linux ninja: build stopped: subcommand failed. | ninja build failure on Arch. |
| [#2558](https://github.com/aseprite/aseprite/issues/2558) Help compiling Aseprite on Linux | curl build failure on Raspberry Pi/ARM. |
| [#2602](https://github.com/aseprite/aseprite/issues/2602) Linux build instructions missing some dependencies | INSTALL.md missing dependencies; Wayland fork will need its own dep list (wayland-client, xkbcommon, etc.). |
| [#2835](https://github.com/aseprite/aseprite/issues/2835) ARM / Raspberry Pi / ChromeOS ARM support | ARM/Raspberry Pi build request. |
| [#2843](https://github.com/aseprite/aseprite/issues/2843) Remove USE_SHARED_ flags to avoid issues with Linux distros | Proposal to remove USE_SHARED_ flags. |
| [#3003](https://github.com/aseprite/aseprite/issues/3003) Thumbnails doesn't appear on Pop!_OS 21.04 | Thumbnailer not working on Pop!_OS after manual install; desktop integration. |
| [#3109](https://github.com/aseprite/aseprite/issues/3109) Steam installation on Linux doesn't list Aseprite as an installed app (?) | Steam install lacks .desktop file; desktop integration (also needed for Wayland app_id matching). |
| [#3112](https://github.com/aseprite/aseprite/issues/3112) Add Sentry crash handler on Linux | Crash reporter/SSL dependency, not display-related. |
| [#3150](https://github.com/aseprite/aseprite/issues/3150) Cannot build beta-10 on Xubuntu 20.04 | Build failure (Skia/GLX link) on Xubuntu. |
| [#3293](https://github.com/aseprite/aseprite/issues/3293) Build fail on ubuntu 20.04: fatal error: 'SkTypes.h' file not found | Skia header not found due to wrong Skia version. |
| [#3381](https://github.com/aseprite/aseprite/issues/3381) On Ubuntu 22.04LTS, I have an issue with compiling the aseprite.  | clang/libc++ toolchain issue on Ubuntu 22.04. |
| [#3438](https://github.com/aseprite/aseprite/issues/3438) Compilation on Fedora 36 fails | Fedora build failure. |
| [#3685](https://github.com/aseprite/aseprite/issues/3685) Compilation Fails: glibc error | Shared tinyxml causes malloc assertion in gen on Void Linux. |
| [#3742](https://github.com/aseprite/aseprite/issues/3742) Filter_Neon keeping aseprite from successfully compiling with Ninja after successful cmake compile | Raspberry Pi/ARM compile failure in Skia/png NEON filter code; toolchain issue, no windowing involvement. |
| [#3771](https://github.com/aseprite/aseprite/issues/3771) ninja: build stopped after a lot of undefined references | libstdc++ vs libc++ Skia prebuilt mismatch causing linker errors. |
| [#3823](https://github.com/aseprite/aseprite/issues/3823) Raspberry pi version? | Question about installing/building on aarch64 Raspberry Pi. |
| [#3955](https://github.com/aseprite/aseprite/issues/3955) Linux Thumbnailer conflicts with the default one  | Shipped GNOME .thumbnailer file claims common image MIME types and overrides gdk-pixbuf thumbnailer; desktop-integration packaging. |
| [#3994](https://github.com/aseprite/aseprite/issues/3994) Linker error during ninja compilation | ARM64 self-built Skia missing freetype/harfbuzz libs at link time. |
| [#4004](https://github.com/aseprite/aseprite/issues/4004) FAILED: src/app/check-translations.txt | check-translations build step failure under WSL Debian. |
| [#4061](https://github.com/aseprite/aseprite/issues/4061) ninja: error: loading 'build.ninja': No such file or directory | User ran ninja without successful cmake configure on RPi. |
| [#4085](https://github.com/aseprite/aseprite/issues/4085) Compile Aseprite for Linux | Docs request for clearer Linux compile instructions. |
| [#4198](https://github.com/aseprite/aseprite/issues/4198) error: void function 'rebuildRecentList' should not return a value | FreeBSD port compile error with clang-16 on return types; not windowing. |
| [#4274](https://github.com/aseprite/aseprite/issues/4274) ERROR:: in-source builds are disabled! | simpleini CMakeLists aborts when build dir detection misfires. |
| [#4379](https://github.com/aseprite/aseprite/issues/4379) Linux dependencies sync issue | git-sync-deps network clone failure for Skia deps. |
| [#4440](https://github.com/aseprite/aseprite/issues/4440) Issue while compiling: "/usr/bin/cc - broken" | CC/CXX not picked up by cmake; gcc rejects -stdlib=libc++. |
| [#4534](https://github.com/aseprite/aseprite/issues/4534) Random crash on the palette viewer | std::clamp assertion only triggered in debug builds from AUR packaging. |
| [#4763](https://github.com/aseprite/aseprite/issues/4763) Failed to compile (LINUX) | Link error: zlibstatic not found as file. |
| [#4938](https://github.com/aseprite/aseprite/issues/4938) Can't build aseprite from source code(Fail while using Ninja) | laf os/system.cpp compile failure, likely bad SKIA_DIR. |
| [#5182](https://github.com/aseprite/aseprite/issues/5182) Compile failed on Ubuntu 25.04 | Undefined-reference link failure on Ubuntu 25.04; workaround via build.sh. |
| [#5920](https://github.com/aseprite/aseprite/issues/5920) Steam-launched Aseprite can't access some directories on certain Linux distros | Steam-launched Aseprite cannot write to some paths on Fedora; Steam runtime/sandbox packaging issue, not the windowing layer. |
| [#5972](https://github.com/aseprite/aseprite/issues/5972) Linux Steam build has no mimetype/icon/thumbnailer | Steam build does not install MIME types/icons/thumbnailer; desktop integration packaging. |

## Needs a reproduction

| Issue | Why |
|---|---|
| [#1289](https://github.com/aseprite/aseprite/issues/1289) aseprite runs fine once | 2016 Allegro-era report of massive lag on second launch on i3; no follow-up. |
| [#2095](https://github.com/aseprite/aseprite/issues/2095) Heavy performance drop when using KWin's zoom-in feature | Perf drop with KWin xrender compositor zoom; KWin-X11 specific and stale, likely moot on Wayland but unverifiable. |
| [#2099](https://github.com/aseprite/aseprite/issues/2099) Reversed native mouse cursor | Reversed native cursor depends on the user cursor theme (per commenter); with cursor-shape-v1 the compositor picks themed shapes, so likely moot. |
| [#2234](https://github.com/aseprite/aseprite/issues/2234) Periodic UI hitching on Arch Linux w/ DWM | Periodic repaint hitching on DWM after resume; no follow-up, X11-specific environment. |
| [#3520](https://github.com/aseprite/aseprite/issues/3520) Investigate about Steam Deck support/issues | Steam Deck investigation placeholder with no concrete bug; Gamescope/KDE on Deck are Wayland-based so backend may matter later. |
| [#4955](https://github.com/aseprite/aseprite/issues/4955) Aseprite only shows a black screen | Black window primarily on Windows 7/macOS; one Linux Wayland report resolved itself after restart. |
| [#6151](https://github.com/aseprite/aseprite/issues/6151) Aseprite opens a blank, nameless window that can't be interacted after being compiled on Fedora 45 KDE | Blank black window after Fedora 45 upgrade and rebuild on KDE; likely libcrypto/build/GL issue, details only in attached logs. |

## Not Linux-specific (found by keyword search)

| Issue | Why |
|---|---|
| [#113](https://github.com/aseprite/aseprite/issues/113) Add support to load/save .xcf files for GIMP interoperability | Feature request for GIMP .xcf load/save; file format work, no platform component. |
| [#1175](https://github.com/aseprite/aseprite/issues/1175) transparent aseprite window/painting surface to allow rotoscoping anything behind the window | Cross-platform feature request for a transparent canvas window; on Wayland it would only need an ARGB buffer, but it is not a Linux bug. |
| [#2514](https://github.com/aseprite/aseprite/issues/2514) Stuck on pan (move?) tool | Stuck on pan tool, originally macOS; one transient Wayland(XWayland) comment, likely modifier key state, too vague. |
| [#3019](https://github.com/aseprite/aseprite/issues/3019) Dialog flickers when it's closed and reopened (UI with multiple windows enabled) | Reported on Windows; but Wayland backend will also recreate toplevels on dialog close/reopen, so worth keeping in mind. |
| [#3982](https://github.com/aseprite/aseprite/issues/3982) TGA files saved with indexed color do not retain alpha channel in some applications | TGA indexed alpha encoding issue reported on Windows; file-format code. |
| [#4488](https://github.com/aseprite/aseprite/issues/4488) app.alert's width > window's width | app.alert sizing/newline handling is scripting/UI code, platform-independent. |
| [#5153](https://github.com/aseprite/aseprite/issues/5153) PNG generated by "export sprite sheet" is invalid | Indexed PNG export with out-of-palette mask index; file-format logic. |
| [#5622](https://github.com/aseprite/aseprite/issues/5622) Using Shift for modifier keys is broken | Shortcut conflict logic bug (Shift bound to two actions), reproduces on Windows too. |
| [#5686](https://github.com/aseprite/aseprite/issues/5686) Holding shift no longer adds selections when selecting | Same keyboard-shortcut conflict as #5622; app keymap logic. |
| [#5881](https://github.com/aseprite/aseprite/issues/5881) Mini font selection was set to normal font after close window, but the actual effect remained unchanged | Preferences dialog shows wrong mini font after reopen; pure UI logic bug. |
| [#5922](https://github.com/aseprite/aseprite/issues/5922) Text tool does not snap to grid | Text tool snap-to-grid behaviour; app logic. |
| [#6085](https://github.com/aseprite/aseprite/issues/6085) OpenRaster support/spec improvements | File format feature request. |
| [#6105](https://github.com/aseprite/aseprite/issues/6105) .kra/Krita file support | Krita .kra file format feature request. |
