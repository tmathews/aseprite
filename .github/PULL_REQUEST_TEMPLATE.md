<!-- This is an unofficial fork that adds native Wayland support to
     Aseprite. Pull requests here are for that work (Wayland, Vulkan,
     and Linux desktop integration) only; anything else belongs in the
     official Aseprite: https://github.com/aseprite/aseprite -->

## What and why

<!-- What does this change, and which issue does it fix (e.g. "Fixes #12")? -->

## How it was tested

- Compositor(s):
- GPU and Skia build (with Vulkan or without):
- [ ] `tests/wayland/run.sh -a build/bin/aseprite` passes (or explain why not)
- [ ] Added or updated a test in `tests/wayland` (if it can be tested headless)

## Checklist

- [ ] Small, focused commits. Backend changes go to the laf fork
      (tmathews/laf) and the `laf` submodule is updated here.
- [ ] A design note in `docs/wayland/` explains anything non-obvious,
      and `docs/wayland/STATUS.md` is updated.
- [ ] AI disclosure: this change was / wasn't written with an AI
      assistant (either is fine here, just say which, and mark
      AI-assisted commits with a `Co-Authored-By:` trailer).

<!-- Upstream Aseprite requires a CLA and doesn't accept AI-written
     code, so nothing from this fork is submitted upstream. The design
     notes in docs/wayland are how it could be reimplemented there. -->
