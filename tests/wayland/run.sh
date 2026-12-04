#!/usr/bin/env bash
# Headless GUI tests for the Wayland backend.
#
#   tests/wayland/run.sh [-c kosmos|sway] [-a path/to/aseprite] [test-name...]
#
# Needs: a headless compositor (kosmos or sway), grim, wl-clipboard,
# dbus-daemon, python3 with GObject introspection (for the fake portal),
# a C compiler, and wayland/xkbcommon development files.
set -u
HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
ROOT=$(cd "$HERE/../.." && pwd)

# kosmos is the fork author's private compositor; others use sway
if [ -z "${COMPOSITOR:-}" ]; then
  if command -v kosmos > /dev/null; then COMPOSITOR=kosmos; else COMPOSITOR=sway; fi
fi
ASE=${ASE:-$ROOT/build/bin/aseprite}
while getopts "c:a:k" opt; do
  case $opt in
    c) COMPOSITOR=$OPTARG ;;
    a) ASE=$OPTARG ;;
    k) KEEP=1 ;; # Keep each test's runtime directory (logs, screenshots)
    *) exit 2 ;;
  esac
done
shift $((OPTIND - 1))
KEEP=${KEEP:-}

source "$HERE/lib.sh"
source "$HERE/tests.sh"

[ -x "$ASE" ] || die "Aseprite not found: $ASE (use -a)"
ASE=$(realpath "$ASE")
ASE_DATA=$(dirname "$ASE")/data
ASE_VULKAN=
readelf -d "$ASE" 2> /dev/null | grep -q libvulkan && ASE_VULKAN=1
TOOLS=$(mktemp -d /tmp/aw-tools.XXXXXX)
build_tools
layout

if [ $# -gt 0 ]; then
  TESTS=("$@")
else
  mapfile -t TESTS < <(declare -F | awk '{print $3}' | grep '^test_')
fi

echo "Compositor: $COMPOSITOR, Aseprite: $ASE${ASE_VULKAN:+ (Vulkan)}"
for t in "${TESTS[@]}"; do
  CURRENT_TEST=$t
  echo "$t"
  comp_start
  "$t"
  [ -n "$KEEP" ] && echo "  (logs in $RD)"
  comp_stop
done
rm -rf "$TOOLS"

echo
echo "$PASSED passed, $FAILED failed"
for n in "${FAILED_NAMES[@]}"; do echo "  FAILED: $n"; done
[ "$FAILED" -eq 0 ]
