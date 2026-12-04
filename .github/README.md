# Aseprite with native Wayland support (unofficial fork)

[![Wayland fork CI](https://github.com/tmathews/aseprite/actions/workflows/wayland-fork.yml/badge.svg?branch=wayland)](https://github.com/tmathews/aseprite/actions/workflows/wayland-fork.yml)
[![Upstream sync](https://github.com/tmathews/aseprite/actions/workflows/upstream-sync.yml/badge.svg)](https://github.com/tmathews/aseprite/actions/workflows/upstream-sync.yml)

[Aseprite](https://www.aseprite.org/) running natively on Linux Wayland
compositors (no X11 or XWayland), with optional Vulkan GPU acceleration.

> **This is not the official Aseprite.** It's an unofficial,
> source-only fork, not affiliated with or endorsed by Igara Studio.
> Aseprite's [EULA](../EULA.txt) lets you compile it for your own
> personal use, so this fork doesn't (and won't) distribute binaries:
> you build your own copy. If you like Aseprite, please
> [buy it](https://www.aseprite.org/#buy) to support its developers.
>
> **AI disclosure:** much of the code in this fork was written with an
> AI assistant (Claude). Every change has a design note in
> [docs/wayland](../docs/wayland/README.md).

## Features

* **Sharp at any desktop scale**, including fractional scales like
  125% or 150% (Aseprite's *Screen Scaling* is the only UI scale).
* **GPU acceleration with Vulkan** (optional, with a shared-memory
  software fallback). Follows the compositor when the window moves to
  another GPU, e.g. a monitor on an external GPU.
* **Drawing tablets**: pressure, eraser, and pen buttons.
* **Input methods** (e.g. fcitx5 for Japanese, Chinese, Korean), with
  the text being composed shown in the field.
* **Your desktop's file dialogs** through xdg-desktop-portal (or
  Aseprite's own dialog).
* **Multiple windows**: menus, dropdowns, and tooltips are real popups
  that flip to stay on screen; dialogs are placed by the compositor.
* Clipboard, drag & drop of files and of images from web browsers,
  touchpad pinch to zoom, cursor themes, and the app icon.
* **Command line / batch mode** works without any compositor (e.g. on
  servers).

## Install

Build it from source: **[docs/wayland/INSTALL.md](../docs/wayland/INSTALL.md)**
has the dependencies for Arch, Fedora, and Debian/Ubuntu, the build
commands, and how to install it for your user with a menu entry. In
short: clone the `wayland` branch with submodules, download a prebuilt
Skia, and build with CMake.

Needs `wayland` 1.23+ and `wayland-protocols` 1.37+ (Ubuntu 24.04 LTS
and Debian 12 are too old).

## Status

* Developed on the kosmos compositor and tested on sway (the automated
  tests run on sway). Tested with AMD (Mesa RADV) and NVIDIA
  (proprietary driver) GPUs.
* **GNOME**: works, but the window has no title bar (GNOME doesn't
  support server-side decorations and this fork doesn't draw its own).
* Picking colors outside the window needs a desktop portal that
  supports it.
* Every screen is treated as sRGB (no color management yet).

Details, what's been tested on real hardware, and what's left to do:
[docs/wayland/STATUS.md](../docs/wayland/STATUS.md).

## How it stays up to date

The fork follows upstream Aseprite's stable `main` branch: every day
upstream is merged into the `wayland` branch and only lands after the
builds and headless GUI tests pass
([how it works](../docs/wayland/upstream-sync.md)). The Wayland backend
lives in the [laf fork](https://github.com/tmathews/laf/tree/wayland)
(`os/wayland`), which is a submodule of this repository.

## Reporting problems

Use [this fork's issues](https://github.com/tmathews/aseprite/issues/new/choose)
("Wayland bug" or "Build problem"). Support is **best-effort**: the
fork is maintained in spare time. Please **don't report problems with
this fork to the official Aseprite trackers**; if a problem also
happens with the official Aseprite, report it there without
mentioning this fork.

## License

Aseprite is distributed under its [EULA](../EULA.txt). The
[laf fork](https://github.com/tmathews/laf/tree/wayland) (including the
Wayland backend) is MIT licensed, like laf.

Upstream's README: [README.md](../README.md).
