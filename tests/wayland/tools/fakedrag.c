// Fake drag source for the Wayland GUI tests: shows a small window
// and, when the pointer is pressed on it, starts a drag like Firefox
// does with an image: an http URL as text/uri-list and the image
// itself as image/png (read from the given file).
//
//   fakedrag image.png
//
// Prints "ready", then "finished" (the target accepted the drop) or
// "cancelled".
#define _GNU_SOURCE
#include "xdg-shell.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <time.h>
#include <unistd.h>
#include <wayland-client.h>

static struct wl_compositor* compositor;
static struct wl_shm* shm;
static struct xdg_wm_base* wm_base;
static struct wl_seat* seat;
static struct wl_data_device_manager* ddm;
static uint32_t ddm_version;
static struct wl_surface* surface;
static struct wl_data_device* device;
static int configured, done, dragging;
static const char* image_path;

static void global(void* d, struct wl_registry* r, uint32_t name, const char* iface, uint32_t v)
{
  if (!strcmp(iface, "wl_compositor"))
    compositor = wl_registry_bind(r, name, &wl_compositor_interface, 4);
  else if (!strcmp(iface, "wl_shm"))
    shm = wl_registry_bind(r, name, &wl_shm_interface, 1);
  else if (!strcmp(iface, "xdg_wm_base"))
    wm_base = wl_registry_bind(r, name, &xdg_wm_base_interface, 1);
  else if (!strcmp(iface, "wl_seat"))
    seat = wl_registry_bind(r, name, &wl_seat_interface, 1);
  else if (!strcmp(iface, "wl_data_device_manager")) {
    ddm_version = v < 3 ? v : 3;
    ddm = wl_registry_bind(r, name, &wl_data_device_manager_interface, ddm_version);
  }
}
static void global_remove(void* d, struct wl_registry* r, uint32_t n) {}
static const struct wl_registry_listener registry_listener = { global, global_remove };

static void wm_ping(void* d, struct xdg_wm_base* b, uint32_t serial) { xdg_wm_base_pong(b, serial); }
static const struct xdg_wm_base_listener wm_listener = { wm_ping };

static void surface_configure(void* d, struct xdg_surface* s, uint32_t serial)
{
  xdg_surface_ack_configure(s, serial);
  configured = 1;
}
static const struct xdg_surface_listener xdg_surface_listener = { surface_configure };

static void toplevel_configure(void* d, struct xdg_toplevel* t, int32_t w, int32_t h, struct wl_array* s) {}
static void toplevel_close(void* d, struct xdg_toplevel* t) { done = 1; }
static const struct xdg_toplevel_listener toplevel_listener = { toplevel_configure, toplevel_close };

// Data source

static void write_all(int fd, const char* data, size_t len)
{
  while (len > 0) {
    ssize_t n = write(fd, data, len);
    if (n <= 0)
      break;
    data += n;
    len -= (size_t)n;
  }
}

static void source_target(void* d, struct wl_data_source* s, const char* mime)
{
  printf("target %s\n", mime ? mime : "(none)");
  fflush(stdout);
}
static void source_send(void* d, struct wl_data_source* s, const char* mime, int32_t fd)
{
  printf("send %s\n", mime);
  fflush(stdout);
  if (!strcmp(mime, "text/uri-list")) {
    const char* uri = "https://example.com/images/picture.png\r\n";
    write_all(fd, uri, strlen(uri));
  }
  else if (!strcmp(mime, "image/png")) {
    FILE* f = fopen(image_path, "rb");
    if (f) {
      char buf[4096];
      size_t n;
      while ((n = fread(buf, 1, sizeof(buf), f)) > 0)
        write_all(fd, buf, n);
      fclose(f);
    }
  }
  close(fd);
}
static void source_cancelled(void* d, struct wl_data_source* s)
{
  printf("cancelled\n");
  fflush(stdout);
  done = 1;
}
static void source_dnd_drop_performed(void* d, struct wl_data_source* s) {}
static void source_dnd_finished(void* d, struct wl_data_source* s)
{
  printf("finished\n");
  fflush(stdout);
  done = 1;
}
static void source_action(void* d, struct wl_data_source* s, uint32_t a) {}
static const struct wl_data_source_listener source_listener = {
  source_target, source_send, source_cancelled, source_dnd_drop_performed, source_dnd_finished,
  source_action,
};

// Pointer: start the drag on the first button press on our window

static void p_enter(void* d, struct wl_pointer* p, uint32_t serial, struct wl_surface* s, wl_fixed_t x, wl_fixed_t y) {}
static void p_leave(void* d, struct wl_pointer* p, uint32_t serial, struct wl_surface* s) {}
static void p_motion(void* d, struct wl_pointer* p, uint32_t t, wl_fixed_t x, wl_fixed_t y) {}
static void p_button(void* d, struct wl_pointer* p, uint32_t serial, uint32_t t, uint32_t b, uint32_t state)
{
  if (state != WL_POINTER_BUTTON_STATE_PRESSED || dragging)
    return;
  struct wl_data_source* source = wl_data_device_manager_create_data_source(ddm);
  wl_data_source_add_listener(source, &source_listener, NULL);
  wl_data_source_offer(source, "text/x-moz-url");
  wl_data_source_offer(source, "text/uri-list");
  wl_data_source_offer(source, "image/png");
  if (ddm_version >= 3)
    wl_data_source_set_actions(source,
                               WL_DATA_DEVICE_MANAGER_DND_ACTION_COPY |
                                 WL_DATA_DEVICE_MANAGER_DND_ACTION_MOVE);
  wl_data_device_start_drag(device, source, surface, NULL, serial);
  dragging = 1;
  printf("drag started\n");
  fflush(stdout);
}
static void p_axis(void* d, struct wl_pointer* p, uint32_t t, uint32_t a, wl_fixed_t v) {}
static const struct wl_pointer_listener pointer_listener = { p_enter, p_leave, p_motion, p_button, p_axis };

// The test's virtual pointer appears later (get_pointer() before the
// seat has a pointer is a protocol error).
static struct wl_pointer* pointer;
static void seat_capabilities(void* d, struct wl_seat* s, uint32_t caps)
{
  if ((caps & WL_SEAT_CAPABILITY_POINTER) && !pointer) {
    pointer = wl_seat_get_pointer(s);
    wl_pointer_add_listener(pointer, &pointer_listener, NULL);
  }
}
static const struct wl_seat_listener seat_listener = { seat_capabilities };

static struct wl_buffer* make_buffer(int w, int h)
{
  const int stride = w * 4, size = stride * h;
  int fd = memfd_create("fakedrag", MFD_CLOEXEC);
  if (fd < 0 || ftruncate(fd, size) < 0)
    return NULL;
  uint32_t* px = mmap(NULL, size, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0);
  for (int i = 0; i < w * h; ++i)
    px[i] = 0xff3366cc;
  munmap(px, size);
  struct wl_shm_pool* pool = wl_shm_create_pool(shm, fd, size);
  struct wl_buffer* buf = wl_shm_pool_create_buffer(pool, 0, w, h, stride, WL_SHM_FORMAT_ARGB8888);
  wl_shm_pool_destroy(pool);
  close(fd);
  return buf;
}

int main(int argc, char** argv)
{
  if (argc < 2) {
    fprintf(stderr, "usage: fakedrag image.png\n");
    return 2;
  }
  image_path = argv[1];

  struct wl_display* dpy = wl_display_connect(NULL);
  if (!dpy)
    return 1;
  struct wl_registry* reg = wl_display_get_registry(dpy);
  wl_registry_add_listener(reg, &registry_listener, NULL);
  wl_display_roundtrip(dpy);
  if (!compositor || !shm || !wm_base || !seat || !ddm) {
    fprintf(stderr, "missing globals\n");
    return 1;
  }
  xdg_wm_base_add_listener(wm_base, &wm_listener, NULL);

  device = wl_data_device_manager_get_data_device(ddm, seat);
  wl_seat_add_listener(seat, &seat_listener, NULL);

  surface = wl_compositor_create_surface(compositor);
  struct xdg_surface* xs = xdg_wm_base_get_xdg_surface(wm_base, surface);
  xdg_surface_add_listener(xs, &xdg_surface_listener, NULL);
  struct xdg_toplevel* tl = xdg_surface_get_toplevel(xs);
  xdg_toplevel_add_listener(tl, &toplevel_listener, NULL);
  xdg_toplevel_set_app_id(tl, "fakedrag");
  xdg_toplevel_set_title(tl, "fakedrag");
  wl_surface_commit(surface);
  while (!configured && wl_display_dispatch(dpy) >= 0) {}

  wl_surface_attach(surface, make_buffer(100, 100), 0, 0);
  wl_surface_damage_buffer(surface, 0, 0, 100, 100);
  wl_surface_commit(surface);
  wl_display_roundtrip(dpy);
  printf("ready\n");
  fflush(stdout);

  // Up to 30 s
  const time_t start = time(NULL);
  while (!done && time(NULL) - start < 30) {
    if (wl_display_dispatch(dpy) < 0)
      break;
  }
  return 0;
}
