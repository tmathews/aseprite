// Tiny input injector for testing: drives a compositor through
// zwlr_virtual_pointer_v1 + zwp_virtual_keyboard_v1.
//
// usage: inject OUT_W OUT_H cmd...
//   move X Y        absolute pointer motion
//   down / up       left button press / release
//   click           left click
//   rclick          right click
//   wheel N         N wheel clicks (positive = down)
//   key NAME        press+release keysym NAME (e.g. Escape, n, Return)
//   ctrl NAME       Ctrl+NAME
//   hold NAME MS    press NAME, wait MS, release (key repeat test)
//   sleep MS
#define _GNU_SOURCE
#include <linux/input-event-codes.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <time.h>
#include <unistd.h>
#include <wayland-client.h>
#include <xkbcommon/xkbcommon.h>

#include "virtual-keyboard-unstable-v1.h"
#include "wlr-virtual-pointer-unstable-v1.h"

static struct wl_seat* seat;
static struct zwlr_virtual_pointer_manager_v1* vpm;
static struct zwp_virtual_keyboard_manager_v1* vkm;
static struct xkb_keymap* keymap;
static uint32_t t = 1;

static void global(void* d, struct wl_registry* r, uint32_t name, const char* iface, uint32_t v)
{
  if (!strcmp(iface, wl_seat_interface.name) && !seat)
    seat = wl_registry_bind(r, name, &wl_seat_interface, 1);
  else if (!strcmp(iface, zwlr_virtual_pointer_manager_v1_interface.name))
    vpm = wl_registry_bind(r, name, &zwlr_virtual_pointer_manager_v1_interface, 1);
  else if (!strcmp(iface, zwp_virtual_keyboard_manager_v1_interface.name))
    vkm = wl_registry_bind(r, name, &zwp_virtual_keyboard_manager_v1_interface, 1);
}
static void global_remove(void* d, struct wl_registry* r, uint32_t n) {}
static const struct wl_registry_listener reg_listener = { global, global_remove };

static void msleep(int ms)
{
  struct timespec ts = { ms / 1000, (ms % 1000) * 1000000L };
  nanosleep(&ts, NULL);
}

static int keycode_for(const char* name)
{
  xkb_keysym_t sym = xkb_keysym_from_name(name, XKB_KEYSYM_CASE_INSENSITIVE);
  if (sym == XKB_KEY_NoSymbol)
    return -1;
  xkb_keycode_t min = xkb_keymap_min_keycode(keymap), max = xkb_keymap_max_keycode(keymap);
  for (xkb_keycode_t kc = min; kc <= max; ++kc) {
    const xkb_keysym_t* syms;
    int n = xkb_keymap_key_get_syms_by_level(keymap, kc, 0, 0, &syms);
    for (int i = 0; i < n; ++i)
      if (syms[i] == sym)
        return (int)kc - 8;
  }
  return -1;
}

int main(int argc, char** argv)
{
  if (argc < 3)
    return 2;
  int ow = atoi(argv[1]), oh = atoi(argv[2]);

  struct wl_display* dpy = wl_display_connect(NULL);
  if (!dpy) {
    fprintf(stderr, "no display\n");
    return 1;
  }
  struct wl_registry* reg = wl_display_get_registry(dpy);
  wl_registry_add_listener(reg, &reg_listener, NULL);
  wl_display_roundtrip(dpy);
  if (!seat || !vpm || !vkm) {
    fprintf(stderr, "missing globals\n");
    return 1;
  }

  struct zwlr_virtual_pointer_v1* vp = zwlr_virtual_pointer_manager_v1_create_virtual_pointer(vpm, seat);
  struct zwp_virtual_keyboard_v1* vk = zwp_virtual_keyboard_manager_v1_create_virtual_keyboard(vkm, seat);

  struct xkb_context* ctx = xkb_context_new(XKB_CONTEXT_NO_FLAGS);
  keymap = xkb_keymap_new_from_names(ctx, NULL, XKB_KEYMAP_COMPILE_NO_FLAGS);
  char* km = xkb_keymap_get_as_string(keymap, XKB_KEYMAP_FORMAT_TEXT_V1);
  size_t len = strlen(km) + 1;
  int fd = memfd_create("keymap", MFD_CLOEXEC);
  ftruncate(fd, len);
  write(fd, km, len);
  zwp_virtual_keyboard_v1_keymap(vk, WL_KEYBOARD_KEYMAP_FORMAT_XKB_V1, fd, len);
  close(fd);
  free(km);
  wl_display_roundtrip(dpy);
  msleep(300);

  const uint32_t ctrlMask = 1u << xkb_keymap_mod_get_index(keymap, XKB_MOD_NAME_CTRL);
  const uint32_t shiftMask = 1u << xkb_keymap_mod_get_index(keymap, XKB_MOD_NAME_SHIFT);

  for (int i = 3; i < argc; ++i) {
    const char* c = argv[i];
    if (!strcmp(c, "move")) {
      int x = atoi(argv[++i]), y = atoi(argv[++i]);
      zwlr_virtual_pointer_v1_motion_absolute(vp, t++, x, y, ow, oh);
      zwlr_virtual_pointer_v1_frame(vp);
    }
    else if (!strcmp(c, "down") || !strcmp(c, "up")) {
      zwlr_virtual_pointer_v1_button(vp, t++, BTN_LEFT, !strcmp(c, "down"));
      zwlr_virtual_pointer_v1_frame(vp);
    }
    else if (!strcmp(c, "click") || !strcmp(c, "rclick")) {
      uint32_t b = !strcmp(c, "click") ? BTN_LEFT : BTN_RIGHT;
      zwlr_virtual_pointer_v1_button(vp, t++, b, 1);
      zwlr_virtual_pointer_v1_frame(vp);
      wl_display_roundtrip(dpy);
      msleep(30);
      zwlr_virtual_pointer_v1_button(vp, t++, b, 0);
      zwlr_virtual_pointer_v1_frame(vp);
    }
    else if (!strcmp(c, "wheel")) {
      int n = atoi(argv[++i]);
      zwlr_virtual_pointer_v1_axis_source(vp, WL_POINTER_AXIS_SOURCE_WHEEL);
      zwlr_virtual_pointer_v1_axis_discrete(vp, t++, WL_POINTER_AXIS_VERTICAL_SCROLL,
                                            wl_fixed_from_int(15 * n), n);
      zwlr_virtual_pointer_v1_frame(vp);
    }
    else if (!strcmp(c, "key") || !strcmp(c, "ctrl") || !strcmp(c, "ctrlshift") || !strcmp(c, "hold")) {
      const char* name = argv[++i];
      int holdMs = !strcmp(c, "hold") ? atoi(argv[++i]) : 30;
      int kc = keycode_for(name);
      if (kc < 0) {
        fprintf(stderr, "unknown key %s\n", name);
        continue;
      }
      int ctrl = !strcmp(c, "ctrl") || !strcmp(c, "ctrlshift");
      int shift = !strcmp(c, "ctrlshift");
      uint32_t mods = (ctrl ? ctrlMask : 0) | (shift ? shiftMask : 0);
      if (ctrl)
        zwp_virtual_keyboard_v1_key(vk, t++, KEY_LEFTCTRL, 1);
      if (shift)
        zwp_virtual_keyboard_v1_key(vk, t++, KEY_LEFTSHIFT, 1);
      if (mods)
        zwp_virtual_keyboard_v1_modifiers(vk, mods, 0, 0, 0);
      zwp_virtual_keyboard_v1_key(vk, t++, kc, 1);
      wl_display_roundtrip(dpy);
      msleep(holdMs);
      zwp_virtual_keyboard_v1_key(vk, t++, kc, 0);
      if (mods)
        zwp_virtual_keyboard_v1_modifiers(vk, 0, 0, 0, 0);
      if (shift)
        zwp_virtual_keyboard_v1_key(vk, t++, KEY_LEFTSHIFT, 0);
      if (ctrl)
        zwp_virtual_keyboard_v1_key(vk, t++, KEY_LEFTCTRL, 0);
    }
    else if (!strcmp(c, "sleep")) {
      wl_display_roundtrip(dpy);
      msleep(atoi(argv[++i]));
    }
    wl_display_roundtrip(dpy);
    msleep(40);
  }
  wl_display_roundtrip(dpy);
  return 0;
}
