// Fake input method (input-method-v2) for tests: when a text field is
// activated, sends a preedit string (again each time the app commits
// its state, as fcitx5 does), waits, then commits a string.
// usage: fakeime PREEDIT COMMIT [delay_ms]
#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <wayland-client.h>

#include "input-method-unstable-v2.h"

static struct wl_seat* seat;
static struct zwp_input_method_manager_v2* imm;
static uint32_t serial = 0;
static int active = 0, done_count = 0;

static void global(void* d, struct wl_registry* r, uint32_t name, const char* iface, uint32_t v)
{
  if (!strcmp(iface, wl_seat_interface.name) && !seat)
    seat = wl_registry_bind(r, name, &wl_seat_interface, 1);
  else if (!strcmp(iface, zwp_input_method_manager_v2_interface.name))
    imm = wl_registry_bind(r, name, &zwp_input_method_manager_v2_interface, 1);
}
static void global_remove(void* d, struct wl_registry* r, uint32_t n) {}
static const struct wl_registry_listener reg_listener = { global, global_remove };

static void im_activate(void* d, struct zwp_input_method_v2* im) { active = 1; }
static void im_deactivate(void* d, struct zwp_input_method_v2* im) { active = 0; }
static void im_surrounding(void* d, struct zwp_input_method_v2* im, const char* t, uint32_t c, uint32_t a) {}
static void im_cause(void* d, struct zwp_input_method_v2* im, uint32_t c) {}
static void im_content(void* d, struct zwp_input_method_v2* im, uint32_t h, uint32_t p) {}
static void im_done(void* d, struct zwp_input_method_v2* im) { ++serial; ++done_count; }
static void im_unavailable(void* d, struct zwp_input_method_v2* im)
{
  fprintf(stderr, "input method unavailable\n");
  exit(1);
}
static const struct zwp_input_method_v2_listener im_listener = {
  im_activate, im_deactivate, im_surrounding, im_cause, im_content, im_done, im_unavailable,
};

static void msleep(int ms)
{
  struct timespec ts = { ms / 1000, (ms % 1000) * 1000000L };
  nanosleep(&ts, NULL);
}

int main(int argc, char** argv)
{
  if (argc < 3)
    return 2;
  int delay = argc > 3 ? atoi(argv[3]) : 1500;
  struct wl_display* dpy = wl_display_connect(NULL);
  if (!dpy)
    return 1;
  struct wl_registry* reg = wl_display_get_registry(dpy);
  wl_registry_add_listener(reg, &reg_listener, NULL);
  wl_display_roundtrip(dpy);
  if (!seat || !imm) {
    fprintf(stderr, "no input-method-v2\n");
    return 1;
  }
  struct zwp_input_method_v2* im = zwp_input_method_manager_v2_get_input_method(imm, seat);
  zwp_input_method_v2_add_listener(im, &im_listener, NULL);

  // Wait (up to 20 s) for a text field to be activated
  for (int i = 0; i < 200 && !(active && done_count > 0); ++i) {
    wl_display_roundtrip(dpy);
    msleep(100);
  }
  if (!active) {
    fprintf(stderr, "never activated\n");
    return 1;
  }
  printf("activated\n");
  fflush(stdout);

  zwp_input_method_v2_set_preedit_string(im, argv[1], 0, (int)strlen(argv[1]));
  zwp_input_method_v2_commit(im, serial);
  wl_display_roundtrip(dpy);
  printf("preedit sent\n");
  fflush(stdout);

  // Like fcitx5, send the preedit again each time the app commits its
  // state (e.g. a new cursor rectangle). An app that commits in
  // response to that loops forever.
  int resent = 0, seen = done_count;
  for (int t = 0; t < delay; t += 10) {
    wl_display_roundtrip(dpy);
    if (done_count != seen && resent < 1000) {
      seen = done_count;
      zwp_input_method_v2_set_preedit_string(im, argv[1], 0, (int)strlen(argv[1]));
      zwp_input_method_v2_commit(im, serial);
      ++resent;
    }
    msleep(10);
  }
  printf("preedit resent %d times\n", resent);
  fflush(stdout);

  zwp_input_method_v2_set_preedit_string(im, "", 0, 0);
  zwp_input_method_v2_commit_string(im, argv[2]);
  zwp_input_method_v2_commit(im, serial);
  wl_display_roundtrip(dpy);
  printf("committed\n");
  fflush(stdout);
  msleep(500);
  return 0;
}
