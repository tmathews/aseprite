# 003: Clipboard and file drag & drop

Status: implemented. Clipboard tested headless against `wl-copy` /
`wl-paste`; drag & drop untested (needs a file manager).

Addresses: #1854, #2382 (X11 clipboard crashes/freezes), #5669 (drag
& drop from Nautilus), #3609 (stuck DnD thumbnail on X11), #5300.

## Why clip can't do it alone

clip's Linux backend opens its own X11 connection and serves the
selection from a thread. On Wayland only the client with the
keyboard focus can set the clipboard, using the serial of one of its
own input events, so the clipboard has to go through the toolkit's
connection. Drag & drop uses the same `wl_data_device`.

## Design

* **clip**: new `CLIP_EXTERNAL` backend (`clip_external.h/.cpp`).
  clip still does format conversion (text MIME types, images as
  `image/png` with the existing libpng code, custom formats as their
  name, e.g. `org.aseprite.Image`), and an application-provided
  `clip::external::transport` moves bytes by MIME type. Data is
  published when the `clip::lock` is released and produced on demand
  (PNG encoding only happens if someone pastes it).
* **laf**: `os/wayland/data_device.*` implements the transport with
  `wl_data_source` / `wl_data_offer`, and is set as the transport when
  the compositor connection is opened. clip is built with
  `CLIP_EXTERNAL=ON` on Wayland, so it no longer links libxcb.
* Reading our own selection is answered locally (going through the
  compositor would deadlock: we'd have to serve the `send` request
  while blocked reading).
* Drag & drop accepts `text/uri-list`, generates the same
  `DragTarget` notifications as X11 and falls back to the
  `DropFiles` event.

## Results

| Check | Result |
|---|---|
| `wl-copy --type image/png` → Ctrl+V in Aseprite | Pastes the image |
| Copy in Aseprite → `wl-paste --list-types` | `org.aseprite.Image`, `image/png` |
| `wl-paste --type image/png` | Correct PNG |
| Text both ways (entry fields) | Works, five text MIME types offered |

## Images from web browsers

Firefox offers a dragged image as its `https://` URL (`text/uri-list`,
not a local file) and as `image/png`. When the URI list has no local
files, the drop uses the first of `image/png`, `image/jpeg`,
`image/gif`, `image/bmp` (decoded with Skia's codecs,
`os::default_decode_*()` in `os/wayland/decode.cpp`), and Aseprite
opens it as a new sprite (or a new layer when dropped on the
timeline), as it does on Windows and macOS. The offered types are
logged with `--verbose` ("WL: Drop offered as: ..."). Tested with
`tools/fakedrag.c` on sway (`test_drop_image_from_browser`).

## Pitfalls

* Copying an empty `clip::image` allocates a zero-sized buffer and
  makes the copy "valid". `clip_external.cpp` avoids copying invalid
  images (otherwise `image/png` was still offered after copying text).
* `clip_x11_png.h` needs `<cstdint>` included before it.
