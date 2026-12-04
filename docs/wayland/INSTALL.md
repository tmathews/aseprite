# Building Aseprite with native Wayland support

This fork of Aseprite runs natively on Wayland (no XWayland), with
optional GPU acceleration through Vulkan. This page explains how to
build it and install it in your home directory.

> **Unofficial and best-effort.** This fork isn't made or supported
> by Igara Studio, the Aseprite developers. Please don't report
> problems with this build to the official Aseprite trackers; use
> [this fork's issues](https://github.com/tmathews/aseprite/issues)
> instead (see [Reporting problems](#reporting-problems)).

There are no downloads of the program: Aseprite's
[EULA](../../EULA.txt) lets you compile it for your own personal use,
so everyone builds their own copy. If you like Aseprite, please
[buy it](https://www.aseprite.org/#buy) to support its developers.

## Requirements

* Linux, x86-64.
* A Wayland compositor (see [Compositor support](#compositor-support)).
* `wayland` 1.23 or newer and `wayland-protocols` 1.37 or newer.
  Check with:

  ```sh
  pkg-config --modversion wayland-client wayland-protocols
  ```

  Ubuntu 24.04 LTS and Debian 12 ship older versions and can't
  build this fork.
* About 2 GB of disk space for the source and build.
* Optional: a GPU with a Vulkan driver for GPU acceleration. Tested
  with AMD (Mesa's RADV) and NVIDIA (proprietary driver, as an
  external GPU); Intel (Mesa's ANV) should work but hasn't been
  tested.

## 1. Install the build dependencies

**Arch Linux** (the exact list used by this fork's CI):

```sh
sudo pacman -S --needed base-devel git clang cmake ninja unzip curl \
  fontconfig wayland wayland-protocols libxkbcommon dbus \
  vulkan-icd-loader vulkan-headers
```

**Fedora** (not tested by CI yet):

```sh
sudo dnf install -y git gcc-c++ clang cmake ninja-build unzip curl \
  fontconfig-devel wayland-devel wayland-protocols-devel \
  libxkbcommon-devel dbus-devel vulkan-loader-devel vulkan-headers
```

**Debian 13 / Ubuntu 25.04 or newer** (not tested by CI yet):

```sh
sudo apt install -y git g++ clang cmake ninja-build unzip curl \
  libfontconfig-dev libwayland-dev wayland-protocols \
  libxkbcommon-dev libdbus-1-dev libvulkan-dev
```

No X11 development packages are needed.

## 2. Get the source

```sh
git clone --recursive -b wayland https://github.com/tmathews/aseprite.git
cd aseprite
```

`--recursive` also downloads the submodules (laf, which has the
Wayland backend, and the third-party libraries). If you forgot it,
run `git submodule update --init --recursive`.

## 3. Download Skia

Aseprite draws with [Skia](https://skia.org/). Download a prebuilt
copy; which one depends on whether you want GPU acceleration:

**With GPU acceleration (Vulkan)**, built by this fork from Aseprite's
Skia (`aseprite-m124`) with Vulkan enabled:

```sh
mkdir -p ~/deps && cd ~/deps
curl -LO https://github.com/tmathews/skia/releases/download/m124-vulkan-1/Skia-Linux-Release-x64-vulkan.zip
unzip -q Skia-Linux-Release-x64-vulkan.zip
SKIA=~/deps/Skia-Linux-Release-x64-vulkan
cd -
```

**Without GPU acceleration**, Aseprite's own prebuilt Skia:

```sh
mkdir -p ~/deps/skia && cd ~/deps/skia
curl -LO https://github.com/aseprite/skia/releases/download/m124-08a5439a6b/Skia-Linux-Release-x64.zip
unzip -q Skia-Linux-Release-x64.zip
SKIA=~/deps/skia
cd -
```

## 4. Build

From the `aseprite` directory (in the same terminal, so `$SKIA` is
still set):

```sh
cmake -S . -B build -G Ninja \
  -DCMAKE_BUILD_TYPE=RelWithDebInfo \
  -DCMAKE_C_COMPILER=clang -DCMAKE_CXX_COMPILER=clang++ \
  -DLAF_BACKEND=skia \
  -DSKIA_DIR="$SKIA" \
  -DSKIA_LIBRARY_DIR="$SKIA/out/Release-x64"
cmake --build build --target aseprite
```

The first build takes a while. When it finishes, run it from the build directory to try it:

```sh
build/bin/aseprite
```

## 5. Install it for your user (optional)

The program is the whole `build/bin` directory (the `aseprite`
executable and its `data` folder). Copy it somewhere and add a menu
entry and an icon:

```sh
rm -rf ~/.local/opt/aseprite
mkdir -p ~/.local/opt ~/.local/bin ~/.local/share/applications \
  ~/.local/share/icons/hicolor/256x256/apps
cp -r build/bin ~/.local/opt/aseprite
ln -sf ~/.local/opt/aseprite/aseprite ~/.local/bin/aseprite
cp build/bin/data/icons/ase256.png ~/.local/share/icons/hicolor/256x256/apps/aseprite.png
sed "s|^Exec=aseprite|Exec=$HOME/.local/bin/aseprite|; s|^TryExec=aseprite|TryExec=$HOME/.local/bin/aseprite|" \
  src/desktop/linux/aseprite.desktop > ~/.local/share/applications/aseprite.desktop
```

Aseprite then appears in your application launcher, and
`aseprite` works in a terminal if `~/.local/bin` is in your `PATH`.
Your settings are kept in `~/.config/aseprite`.

To uninstall, remove `~/.local/opt/aseprite`, `~/.local/bin/aseprite`,
`~/.local/share/applications/aseprite.desktop`, and
`~/.local/share/icons/hicolor/256x256/apps/aseprite.png`.

## Updating

```sh
cd aseprite
git pull
git submodule update --init --recursive
cmake --build build --target aseprite
```

Then repeat step 5 if you installed it. If the build fails after an
update, delete the `build` directory and run step 4 again (and check
whether the Skia version in step 3 changed).

## What's different on Wayland

* **Screen scaling**: Aseprite's *Screen Scaling* (Preferences >
  General) is the only UI scale, and the image is sharp at any desktop
  scale (including fractional scales like 125% or 150%). On the first
  start it defaults to twice your desktop scale.
* **File dialogs**: Aseprite uses your desktop's file dialog through
  [xdg-desktop-portal](https://flatpak.github.io/xdg-desktop-portal/)
  when one is running. Turn off *Use native file dialog*
  (Preferences > General) to use Aseprite's own dialog, which can
  preview `.aseprite` files. Without a portal, Aseprite's dialog is
  used.
* **GPU acceleration** (Vulkan builds): *Enable GPU acceleration* in
  Preferences > General, on by default when a GPU is found. If the
  compositor moves the window to another GPU (e.g. a monitor on an
  external GPU), Aseprite follows it.
* **Multiple windows** (Preferences > Experimental > *Multiple
  windows*): menus and dropdowns are proper popups, and dialogs are
  placed by your compositor (Wayland doesn't let apps choose where
  their windows go).
* **Picking colors outside the window**: drag from the foreground or
  background color and release outside Aseprite; the color is picked
  with the portal's color picker (needs a portal that supports it).
* **Tablets** (tablet-v2), input methods (text-input-v3), touchpad
  pinch to zoom, drag & drop of files and of images from web browsers,
  and the clipboard all work natively.
* **Command line / batch mode** (`aseprite -b ...`) works without any
  compositor, e.g. on servers.

## Compositor support

Required: `xdg-shell` (every Wayland compositor has it). The rest is
optional; without it the related feature is missing or simpler:

| Protocol | Used for |
|---|---|
| `xdg-decoration` | The window title bar. **GNOME doesn't support it**: there the window has no title bar (client-side decorations aren't implemented). |
| `fractional-scale-v1` + `viewporter` | Sharp rendering at fractional scales |
| `cursor-shape-v1` | Your desktop's cursor theme (otherwise loaded with libwayland-cursor) |
| `zwp_tablet_manager_v2` | Pen pressure, eraser, and tablet buttons |
| `zwp_text_input_v3` | Input methods (e.g. fcitx5 for Japanese/Chinese/Korean) |
| `xdg-dialog-v1`, `xdg-foreign-v2` | Modal dialogs and file dialogs attached to the main window |
| `xdg-activation-v1`, `xdg-toplevel-icon-v1` | Focusing the window, the app icon |
| `zwp_pointer_gestures_v1` | Touchpad pinch to zoom |
| `linux-dmabuf` feedback | Following the compositor to another GPU |

It's developed on kosmos (the fork author's private compositor) and tested on sway (the
automated tests run on sway in CI).

## Troubleshooting

* **"Cannot connect to a Wayland compositor"**: Aseprite must run in a
  Wayland session (`WAYLAND_DISPLAY` must be set).
* **Logs**: run `aseprite --verbose`; the log is written to
  `~/.config/aseprite/Aseprite.log`. `WAYLAND_DEBUG=1 aseprite` prints
  every Wayland message (very verbose).
* **Graphics glitches with the GPU**: turn off *Enable GPU
  acceleration* in Preferences > General.
* **Build errors about a missing Wayland protocol**: your
  `wayland-protocols` is too old (see [Requirements](#requirements)).
* **You need X11 instead**: configure with
  `-DLAF_LINUX_BACKEND=x11` to build Aseprite's regular X11 backend
  (then you also need the X11 packages from [INSTALL.md](../../INSTALL.md)).

## Reporting problems

Open an issue in [this fork's tracker](https://github.com/tmathews/aseprite/issues/new/choose)
("Wayland bug" or "Build problem"). Support is **best-effort**: the
fork is maintained in spare time, so answers can take a while, and
problems specific to one desktop (e.g. GNOME) may not be fixed. The
forms ask for your compositor, GPU, and the log from
`aseprite --verbose`; please fill them in, a report without them
usually can't be acted on.

If a problem also happens with the official Aseprite (or with this
fork built for X11), it's an Aseprite bug: report it to the
[official tracker](https://github.com/aseprite/aseprite/issues)
without mentioning this fork.

## More

* [STATUS.md](STATUS.md): what's tested, known gaps, and what's left
  to do.
* [README.md](README.md): how the Wayland support is designed, with
  notes for developers.
