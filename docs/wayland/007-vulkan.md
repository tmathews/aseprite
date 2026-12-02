# 007: GPU acceleration with Vulkan

Status: implemented, tested headless (kosmos with its Vulkan renderer,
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

## Pitfalls

* `SkTypes.h` undefines `SK_GL`/`SK_VULKAN` unless `SK_GANESH` is
  defined, so laf's code can't rely on them: CMake defines
  `LAF_SKIA_GL`/`LAF_SKIA_VULKAN`.
* `GrVkImageInfo::fPartOfSwapchainOrAndroidWindow` only exists in
  Android framework builds.
* First frames are slower (Skia compiles its Vulkan pipelines), so
  input sent right at startup in tests can arrive before the window is
  mapped.

## To verify on a real session

1. Enable GPU acceleration, restart, draw and zoom: no glitches.
2. Minimize/hide the window and come back (no hang).
3. Resize, maximize, 150% scale (viewport with Vulkan).
4. `LAF_VULKAN_DEVICE` with the NVIDIA GPU.
