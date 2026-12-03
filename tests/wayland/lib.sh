# Helpers for the Wayland GUI tests (sourced by run.sh).
#
# Each test starts a headless compositor in its own XDG_RUNTIME_DIR and
# a private D-Bus session bus (with no service activation, so nothing
# can open on the user's desktop), runs Aseprite inside, drives it with
# virtual pointer/keyboard input, and checks protocol logs, files and
# screenshots.

# Output size of the headless compositor
OUT_W=1280
OUT_H=720

ASE_PID= PORTAL_PID= COMP_PID= DBUS_PID= RD=

die() { echo "error: $*" >&2; exit 2; }

# Builds the test clients (input injector, fake input method).
build_tools() {
  mkdir -p "$TOOLS"
  local scanner
  scanner=$(pkg-config --variable=wayland_scanner wayland-scanner)
  for p in wlr-virtual-pointer-unstable-v1 virtual-keyboard-unstable-v1 input-method-unstable-v2; do
    "$scanner" client-header "$HERE/protocols/$p.xml" "$TOOLS/$p.h"
    "$scanner" private-code "$HERE/protocols/$p.xml" "$TOOLS/$p.c"
  done
  local flags
  flags=$(pkg-config --cflags --libs wayland-client xkbcommon)
  cc -O1 -I"$TOOLS" -o "$TOOLS/inject" "$HERE/tools/inject.c" \
    "$TOOLS/virtual-keyboard-unstable-v1.c" "$TOOLS/wlr-virtual-pointer-unstable-v1.c" $flags \
    || die "cannot build inject"
  cc -O1 -I"$TOOLS" -o "$TOOLS/fakeime" "$HERE/tools/fakeime.c" \
    "$TOOLS/input-method-unstable-v2.c" $flags \
    || die "cannot build fakeime"
  local xdg_shell
  xdg_shell="$(pkg-config --variable=pkgdatadir wayland-protocols)/stable/xdg-shell/xdg-shell.xml"
  "$scanner" client-header "$xdg_shell" "$TOOLS/xdg-shell.h"
  "$scanner" private-code "$xdg_shell" "$TOOLS/xdg-shell.c"
  cc -O1 -I"$TOOLS" -o "$TOOLS/fakedrag" "$HERE/tools/fakedrag.c" "$TOOLS/xdg-shell.c" \
    $(pkg-config --cflags --libs wayland-client) \
    || die "cannot build fakedrag"
}

# ---------------------------------------------------------------------
# Compositor

comp_start() {
  RD=$(mktemp -d /tmp/aw.XXXXXX) # Short path (sun_path limit)
  export XDG_RUNTIME_DIR=$RD
  unset WAYLAND_DISPLAY DISPLAY
  mkdir -p "$RD/home"

  # Private session bus without service activation
  local bus
  bus=$(dbus-daemon --config-file="$HERE/tools/bus.conf" --fork --print-address=1 --print-pid=1)
  DBUS_SESSION_BUS_ADDRESS=$(echo "$bus" | sed -n 1p)
  DBUS_PID=$(echo "$bus" | sed -n 2p)
  export DBUS_SESSION_BUS_ADDRESS

  case "$COMPOSITOR" in
    kosmos)
      ORIGIN_X=0; ORIGIN_Y=30 # Server-side title bar
      env KALLOS_LOG_TARGET=stderr KWM_NO_DAEMON=1 WLR_BACKENDS=headless \
        WLR_RENDERER=${RENDERER:-pixman} WLR_HEADLESS_OUTPUTS=1 HOME=$RD \
        kosmos > "$RD/comp.log" 2>&1 < /dev/null &
      COMP_PID=$!
      disown
      for _ in $(seq 1 100); do grep -q 'WAYLAND_DISPLAY=' "$RD/comp.log" && break; sleep 0.1; done
      WAYLAND_DISPLAY=$(sed -n 's/.*running on WAYLAND_DISPLAY=\(.*\)/\1/p' "$RD/comp.log" | head -1)
      ;;
    sway)
      ORIGIN_X=0; ORIGIN_Y=0 # Floating window at 0,0 without borders
      env WLR_BACKENDS=headless WLR_LIBINPUT_NO_DEVICES=1 \
        WLR_RENDERER=${RENDERER:-pixman} HOME=$RD \
        sway -c "$HERE/sway.conf" > "$RD/comp.log" 2>&1 < /dev/null &
      COMP_PID=$!
      disown
      for _ in $(seq 1 100); do ls "$RD"/wayland-* > /dev/null 2>&1 && break; sleep 0.1; done
      WAYLAND_DISPLAY=$(cd "$RD" && ls wayland-* 2>/dev/null | grep -v lock | head -1)
      ;;
    *) die "unknown COMPOSITOR=$COMPOSITOR" ;;
  esac
  [ -n "$WAYLAND_DISPLAY" ] || { cat "$RD/comp.log" >&2; die "compositor didn't start"; }
  export WAYLAND_DISPLAY
}

comp_stop() {
  [ -n "$ASE_PID" ] && kill -9 "$ASE_PID" 2> /dev/null
  [ -n "$PORTAL_PID" ] && kill "$PORTAL_PID" 2> /dev/null
  [ -n "$COMP_PID" ] && kill "$COMP_PID" 2> /dev/null
  [ -n "$DBUS_PID" ] && kill "$DBUS_PID" 2> /dev/null
  sleep 0.3
  ASE_PID= PORTAL_PID= COMP_PID= DBUS_PID=
  [ -n "$KEEP" ] || rm -rf "$RD"
}

# ---------------------------------------------------------------------
# Aseprite

# ase_start [ini-file] [args...]: starts Aseprite and waits for its first frame.
ase_start() {
  local ini=$1
  shift
  mkdir -p "$RD/home/.config/aseprite"
  [ -n "$ini" ] && cp "$ini" "$RD/home/.config/aseprite/aseprite.ini"
  env HOME="$RD/home" XDG_CONFIG_HOME="$RD/home/.config" WAYLAND_DEBUG=1 \
    "$ASE" "$@" > "$RD/ase.log" 2>&1 < /dev/null &
  ASE_PID=$!
  disown # Don't report its death when we kill it
  # Wait for the first buffer (wl_shm or the Vulkan swapchain)
  for _ in $(seq 1 200); do grep -q 'wl_surface#[0-9]*\.attach(wl_buffer' "$RD/ase.log" && break; sleep 0.1; done
  sleep 1.5 # Let the first frames settle
}

ase_alive() { kill -0 "$ASE_PID" 2> /dev/null; }

# Number of lines of the Wayland debug log matching a pattern
ase_log_count() { grep -c -E "$1" "$RD/ase.log"; }

# ---------------------------------------------------------------------
# Input and screenshots. Coordinates are relative to the window content.

inject() {
  # Translate "move X Y" content coordinates to output coordinates
  local args=()
  while [ $# -gt 0 ]; do
    if [ "$1" = move ]; then
      args+=(move $((ORIGIN_X + $2)) $((ORIGIN_Y + $3)))
      shift 3
    else
      args+=("$1")
      shift
    fi
  done
  "$TOOLS/inject" $OUT_W $OUT_H "${args[@]}"
}

shot() { grim "$RD/$1.png"; }

pixels_changed() { # pixels_changed A B [x y w h] (content coordinates)
  local a=$1 b=$2
  shift 2
  if [ $# -eq 4 ]; then
    python3 -I "$HERE/tools/png_diff.py" diff "$RD/$a.png" "$RD/$b.png" \
      $((ORIGIN_X + $1)) $((ORIGIN_Y + $2)) "$3" "$4"
  else
    python3 -I "$HERE/tools/png_diff.py" diff "$RD/$a.png" "$RD/$b.png"
  fi
}

# ---------------------------------------------------------------------
# Fake desktop portal (FileChooser, Screenshot.PickColor)

portal_start() { # portal_start [uri]
  FAKE_PORTAL_LOG=$RD/portal.log FAKE_PORTAL_URI=${1:-file:///tmp/none} \
    python3 -I "$HERE/tools/fake_portal.py" &
  PORTAL_PID=$!
  disown
  sleep 1
}

# ---------------------------------------------------------------------
# Results

PASSED=0
FAILED=0
FAILED_NAMES=()

check() { # check NAME CONDITION-COMMAND...
  local name=$1
  shift
  if "$@"; then
    echo "  PASS $name"
    PASSED=$((PASSED + 1))
  else
    echo "  FAIL $name"
    FAILED=$((FAILED + 1))
    FAILED_NAMES+=("$CURRENT_TEST: $name")
  fi
}
