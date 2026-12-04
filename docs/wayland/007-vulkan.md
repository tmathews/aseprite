# 007: GPU acceleration with Vulkan

Status: implemented, tested headless (kosmos (the fork author's private compositor) with its Vulkan renderer,
AMD Radeon 780M / RADV). Not tested on a real session yet.

The fork has no EGL/OpenGL path: GPU acceleration ("Edit >
Preferences > General > GPU acceleration") uses Vulkan, and a Skia
built without OpenGL removes the last X11 libraries (`libGL` →
`libGLX` → `libX11`).

## Building

Aseprite's prebuilt Skia has OpenGL and no Vulkan. Use the fork's
prebuilt package (Linux x64, built by CI from
[tmathews/skia](https://github.com/tmathews/skia) branch
`aseprite-m124-wayland`):

```sh
curl -LO https://github.com/tmathews/skia/releases/download/m124-vulkan-1/Skia-Linux-Release-x64-vulkan.zip
unzip Skia-Linux-Release-x64-vulkan.zip
cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=RelWithDebInfo \
  -DCMAKE_C_COMPILER=clang -DCMAKE_CXX_COMPILER=clang++ \
  -DLAF_BACKEND=skia \
  -DSKIA_DIR=$PWD/Skia-Linux-Release-x64-vulkan \
  -DSKIA_LIBRARY_DIR=$PWD/Skia-Linux-Release-x64-vulkan/out/Release-x64
```

Or build Skia yourself with
[build-skia-vulkan.sh](build-skia-vulkan.sh) (Aseprite's
`aseprite-m124` branch with `skia_use_vulkan=true skia_use_gl=false`,
plus a two-line skcms fix for clang ≥ 20), then point `SKIA_DIR` /
`SKIA_LIBRARY_DIR` at it. laf reads Skia's `args.gn` and enables the
Vulkan path (`LAF_WAYLAND_VULKAN`) when Skia has Vulkan. With the
upstream prebuilt Skia everything builds as before and GPU
acceleration is just not available on Wayland.

Resulting dependencies (`readelf -d`): `libwayland-client`,
`libwayland-cursor`, `libvulkan` (and `libxkbcommon`, `libdbus-1`).
No X11 library at all, even transitively.

## Design

* `os/wayland/vulkan.*`: one shared `VkInstance` (`VK_KHR_surface` +
  `VK_KHR_wayland_surface`), `VkDevice` and Skia `GrDirectContext`.
  Prefers an integrated GPU that can present to Wayland (usually the
  compositor's, avoiding copies between GPUs); `LAF_VULKAN_DEVICE=<n>`
  forces a device.
* Per window, a `VkSwapchainKHR` on the `wl_surface`. Aseprite draws in
  an offscreen Skia GPU surface (size / screen scaling) which is drawn
  scaled with nearest neighbor into the acquired swapchain image.
* `SkiaWindowWayland` overrides `surface()`, `gpuAcceleration()`,
  `setGpuAcceleration()`, `swapBuffers()`, `invalidateRegion()` and
  `sk_grCtx()`, so the shared `SkiaWindowBase` (GL-oriented) only
  needed its GL code guarded (`LAF_SKIA_GL`).
* While the swapchain owns the surface the `wl_shm` presenter is off;
  if Vulkan fails we go back to `wl_shm`. The viewport (fractional
  scales) is set before each present.
* Present mode MAILBOX (or IMMEDIATE): with FIFO, Mesa's Wayland WSI
  blocks in acquire/present until the compositor shows the previous
  frame, which never happens for a hidden window, and the app hung.

## Following the compositor's GPU

Compositors with several GPUs (e.g. kosmos with an external GPU) say
which GPU each window should render on in the `zwp_linux_dmabuf_v1`
feedback (`main_device`, bound at version ≤ 5).

* The default feedback picks the GPU for the first Vulkan device.
* The main window's surface feedback moves all our Vulkan windows to
  another GPU when it changes. The move happens after the batch of
  events: a device is created on the new GPU (matched by DRM primary or
  render node with `VK_EXT_physical_device_drm`), the swapchain and GPU
  surface are created there, and everything is repainted. Textures
  cached by `SkiaSurface` are uploaded again (`SkImage::isValid(ctx)`).
* Each GPU has its own `VkInstance` that loads only that GPU's driver
  (`VK_LOADER_DRIVERS_SELECT`, chosen from
  `/sys/dev/char/MAJ:MIN/device/driver`), and devices no window uses are
  destroyed. Just enumerating a GPU with an instance keeps its device
  files open, which would stop an external GPU from being disconnected.

Tested headless: kosmos named the Radeon, only the AMD driver was
loaded, and the process had only `renderD128` open; turning GPU
acceleration off closed it (the device is destroyed) and turning it on
created a new device and context and repainted correctly. A real move
between two GPUs needs the external GPU.

## Options

"Edit > Preferences > General > Enable GPU acceleration" is shown when
laf has the Vulkan backend (it's a developer-only option upstream) and
is on by default. Without a usable GPU the CPU is used.

## Pitfalls

* **Texture uploads (upstream laf bug, fixed in `[skia] Fix slow and
  leaking GPU texture uploads`)**: `SkiaSurface::uploadBitmapAsTexture()`
  used `GetBackendTextureFromImage()` (`MakeBackendTextureFromImage()`)
  + `BorrowTextureFrom()`: upload, flush, copy, and steal the copy out
  of Skia's management, then wrap it without ownership. On Vulkan the
  steal always fails (`GrVkTexture::onStealBackendTexture()` returns
  false), so `m_image` stayed null, nothing was cached, and every draw
  uploaded again: Aseprite made ~8800 uploads before its first frame,
  and on a real session the window took seconds at 100% CPU to appear
  and everything lagged. On GL (not tested here) the steal succeeds
  but the stolen texture is never deleted (Skia's release proc for GL
  is a no-op; the owner must call `glDeleteTextures()`), so each upload
  would leak a texture (from reading Skia m124, not measured). (The
  commit title says "leaking"; on Vulkan nothing leaked.) With
  `SkImages::TextureFromImage()` startup is ~80 ms of CPU and frames
  take ~1 ms. Debug with `LAF_VK_TIMING=1` (per-frame timings on
  stderr).

* **Cached textures outlive their GPU** (crash moving back from the
  eGPU): each `SkiaSurface` caches its texture (`m_image`), which holds
  a reference to its `GrDirectContext`. When the window moved to
  another GPU, the old `VulkanDevice` was destroyed while ~60 of those
  textures kept its context alive; re-uploading one later released the
  context, whose memory allocator then called into the old device and
  its unloaded driver (segfault in `vmaDestroyAllocator`). Now
  `~VulkanDevice` first calls `SkiaSurface::releaseTextures(ctx)` (a
  registry of surfaces with cached textures), so the context is
  destroyed before its device; if anything else still holds it, the
  device is kept (leaked) instead. `test_gpu_off_and_on` covers the
  same teardown (turning GPU acceleration off and on); the crash
  itself needs two different drivers.

* `SkTypes.h` undefines `SK_GL`/`SK_VULKAN` unless `SK_GANESH` is
  defined, so laf's code can't rely on them: CMake defines
  `LAF_SKIA_GL`/`LAF_SKIA_VULKAN`.
* `GrVkImageInfo::fPartOfSwapchainOrAndroidWindow` only exists in
  Android framework builds.
* First frames are slower (Skia compiles its Vulkan pipelines), so
  input sent right at startup in tests can arrive before the window is
  mapped. Skia's compiled shaders and the `VkPipelineCache` data are
  saved in `$XDG_CACHE_HOME/<app>/vulkan/<pipelineCacheUUID>.cache`
  (`os/wayland/vulkan_cache.cpp`) when the device is destroyed (e.g.
  on exit) and loaded on the next start. On RADV, which has its own
  shader cache, the first five frames take ~0.65 ms instead of ~1.5 ms
  to draw (3.6 ms without any cache).

## To verify on a real session

1. GPU acceleration is on by default: draw and zoom, no glitches.
2. Minimize/hide the window and come back (no hang).
3. Resize, maximize, 150% scale (viewport with Vulkan).
4. With the external GPU: move the main window to its monitor and
   back (it should move between GPUs, see "VK: Using" in the log), and
   Disconnect while Aseprite runs on the internal GPU.
