# Native Wayland support

**Building and installing: [INSTALL.md](INSTALL.md). What's left to test and to do: [STATUS.md](STATUS.md).**

This fork adds a native Wayland backend to laf (`laf/os/wayland`) so
Aseprite runs without X11 or XWayland.

## Repositories and branches

| Repository | Branch | Purpose |
|---|---|---|
| [tmathews/aseprite](https://github.com/tmathews/aseprite) | `wayland` | App-side changes, kept small |
| [tmathews/laf](https://github.com/tmathews/laf) | `wayland` | The Wayland backend (MIT licensed) |

`main` in both forks mirrors upstream and is never committed to.
`.gitmodules` uses a relative URL (`../laf.git`) so the `laf`
submodule resolves to the laf fork that sits next to whichever
aseprite repository you cloned.

## Building

**Users:** follow [INSTALL.md](INSTALL.md) (dependencies, Skia, build
commands, installing for your user, troubleshooting).

**Developers:** the fork defaults to `-DLAF_LINUX_BACKEND=wayland`;
pass `-DLAF_LINUX_BACKEND=x11` to build upstream's X11 backend. The
headless GUI tests are in [tests/wayland](../../tests/wayland/README.md)
and run in CI ([`.github/workflows/wayland-fork.yml`](../../.github/workflows/wayland-fork.yml)).
Upstream `main` is merged automatically: see [upstream-sync.md](upstream-sync.md).

## Status

Step one of the core backend works (see
[001](001-core-backend.md#results)). Planned work, in order (design
notes linked where written):

1. [Core backend](001-core-backend.md): `wl_display`, `xdg-shell` toplevel, `wl_seat`
   pointer and keyboard (xkbcommon), raster through `wl_shm`. GPU
   acceleration with [Vulkan](007-vulkan.md) only (needs a Skia built
   with Vulkan).
2. [Popups and multiple windows](002-multiple-windows.md): done
   (menus, dropdowns, and tooltips as `xdg_popup`; dialogs placed by
   the compositor).
3. HiDPI: `fractional-scale-v1` and `viewporter`: done (see
   [001](001-core-backend.md#hidpi-policy)).
4. [Clipboard and drag and drop](003-clipboard-dnd.md): done.
5. [Tablet input](004-tablet.md): done, untested with hardware.
6. [Dead keys, Compose and IME](006-text-input.md): done, with
   preedit.
7. Cursors: `cursor-shape-v1`, with a `wl_cursor` fallback.
8. Portals: [FileChooser](005-file-dialogs.md) for native file
   dialogs and [PickColor](008-desktop-integration.md) for the
   eyedropper outside the window: done.
9. [App icon, activation, touchpad pinch, touch](008-desktop-integration.md):
   done (touch untested).

## Issue triage

See [triage.md](triage.md) for open upstream Linux issues mapped to
the backend work that addresses them.

## Design notes

Each change gets a note in this directory named
`NNN-topic.md` with:

* the upstream issues it addresses,
* the Wayland protocols or portals it uses,
* which laf or Aseprite assumptions had to change,
* pitfalls and compositor differences found while testing.

The notes are written so the change can be reimplemented from them
without reading this fork's code.

## Contribution conventions

Commits follow upstream's rules from
[CONTRIBUTING.md](../../CONTRIBUTING.md) so they stay easy to adopt:
one fix or feature per commit, rebased on upstream `main` with no
merge commits, messages wrapped at 72 columns, and upstream's
formatting and pre-commit checks. AI-assisted commits carry a
`Co-Authored-By` trailer.
