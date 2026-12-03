# Wayland GUI tests (sourced by run.sh). Each test_* function is run
# with a fresh compositor and Aseprite. Coordinates are relative to the
# window content (see lib.sh).

# Window content size and areas that depend on the compositor
layout() {
  case "$COMPOSITOR" in
    kosmos) CONTENT_W=1278; CONTENT_H=688; OUTSIDE_X=640; OUTSIDE_Y=-18 ;;
    sway)   CONTENT_W=1024; CONTENT_H=640; OUTSIDE_X=1150; OUTSIDE_Y=300 ;;
  esac
  # Center of the sprite editor (with the default layout)
  EDITOR_X=$((CONTENT_W / 2 + 56))
  EDITOR_Y=$((CONTENT_H / 2 + 25))
}

INI_SINGLE="$HERE/data/single.ini"
INI_MULTI="$HERE/data/multi.ini"
INI_GPU="$HERE/data/gpu.ini"

new_sprite() { # 256x256 so drawing near the center always hits it
  inject ctrl n sleep 800 key 2 key 5 key 6 key Tab key 2 key 5 key 6 sleep 100 key Return sleep 1000
}

stroke() {
  inject move $((EDITOR_X - 40)) $((EDITOR_Y - 40)) down \
    move $((EDITOR_X - 20)) $((EDITOR_Y - 20)) move $EDITOR_X $EDITOR_Y \
    move $((EDITOR_X + 20)) $((EDITOR_Y + 20)) move $((EDITOR_X + 40)) $((EDITOR_Y + 40)) \
    up sleep 500
}

# ---------------------------------------------------------------------

test_batch_without_compositor() {
  local out="$RD/batch.png"
  env -u WAYLAND_DISPLAY -u DISPLAY XDG_RUNTIME_DIR=/nonexistent HOME="$RD/home" \
    "$ASE" -b "$ASE_DATA/icons/ase32.png" --scale 2 --save-as "$out" > /dev/null 2>&1
  check "PNG saved in batch mode" test -f "$out"
  local info
  info=$(python3 -I "$HERE/tools/png_diff.py" check "$out" 2> /dev/null)
  check "PNG is 64x64" test "$info" = "ok 64x64"
}

test_gui_without_compositor() {
  # Aseprite aborts after the error (it rethrows to report the crash)
  (env -u WAYLAND_DISPLAY -u DISPLAY XDG_RUNTIME_DIR=/nonexistent HOME="$RD/home" \
    timeout 20 "$ASE" > "$RD/nogui.log" 2>&1) 2> /dev/null
  check "clear error message" grep -q 'Cannot connect to a Wayland compositor' "$RD/nogui.log"
}

test_draw() {
  ase_start "$INI_SINGLE"
  new_sprite
  shot before
  stroke
  shot after
  check "window is drawn" test -s "$RD/before.png"
  local n
  n=$(pixels_changed before after $((EDITOR_X - 60)) $((EDITOR_Y - 60)) 120 120)
  check "stroke drawn ($n px changed)" test "$n" -gt 40
  check "still running" ase_alive
}

test_keyboard_and_menus() {
  ase_start "$INI_MULTI"
  local before
  before=$(ase_log_count 'get_popup\(')
  inject move 22 11 click sleep 600 key Escape sleep 300
  check "File menu is an xdg_popup" test "$(ase_log_count 'get_popup\(')" -gt "$before"

  # A dialog and the Preview window, then menus must still work
  new_sprite
  check "New Sprite dialog was a top-level" test "$(ase_log_count 'get_toplevel\(')" -ge 3
  before=$(ase_log_count 'get_popup\(')
  inject move 22 11 click sleep 600 key Escape sleep 300 move 66 11 click sleep 600 key Escape
  check "menus open after dialogs" test "$(ase_log_count 'get_popup\(')" -ge $((before + 2))
  check "still running" ase_alive
}

test_context_menu_flips() {
  # A context menu near the bottom of the screen opens above the
  # clicked point (xdg_positioner flip) instead of sliding over it.
  ase_start "$INI_MULTI"
  new_sprite
  local x=270 y=$((CONTENT_H - 91)) # "Layer 1" in the timeline
  inject key Tab sleep 800 move $x $y rclick sleep 1000
  local anchor popup
  anchor=$(grep -oE 'set_anchor_rect\([0-9]+, [0-9]+, 1, 1\)' "$RD/ase.log" | tail -1 | grep -oE '[0-9]+' | sed -n 2p)
  popup=$(grep -oE 'xdg_popup#[0-9]+\.configure\(-?[0-9]+, -?[0-9]+, [0-9]+, [0-9]+\)' "$RD/ase.log" | tail -1 |
            grep -oE '\-?[0-9]+' | tail -4 | tr '\n' ' ')
  set -- $popup # x y w h
  check "context menu anchored at the clicked point (y=${anchor:-?})" test -n "$anchor"
  check "context menu flipped above it (y=${2:-?} h=${4:-?})" \
    test -n "$anchor" -a "${2:-0}" -lt "$anchor" -a $((${2:-0} + ${4:-0})) -le $((anchor + 1))
  inject key Escape
  check "still running" ase_alive
}

test_clipboard() {
  ase_start "$INI_SINGLE"
  wl-copy --type image/png < "$ASE_DATA/icons/ase128.png"
  new_sprite
  shot before
  inject ctrl v sleep 800 key Return sleep 300
  shot after
  local n
  n=$(pixels_changed before after)
  check "image pasted ($n px changed)" test "$n" -gt 1000
  inject ctrl a ctrl c sleep 500
  wl-paste --list-types > "$RD/types.txt" 2>&1
  check "image/png offered" grep -q image/png "$RD/types.txt"
  check "Aseprite format offered" grep -q org.aseprite.Image "$RD/types.txt"
  timeout 10 wl-paste --type image/png > "$RD/copied.png"
  info=$(python3 -I "$HERE/tools/png_diff.py" check "$RD/copied.png" 2> /dev/null)
  check "copied PNG is valid" test "${info%% *}" = "ok"
  check "still running" ase_alive
}

test_portal_file_dialogs() {
  mkdir -p "$RD/files"
  cp "$ASE_DATA/icons/ase32.png" "$RD/files/a b.png"
  portal_start "file://$RD/files/a%20b.png"
  ase_start "$INI_SINGLE"
  inject ctrl o sleep 2000
  check "OpenFile called" grep -q '"OpenFile"' "$RD/portal.log"
  check "starting folder sent" grep -q 'current_folder' "$RD/portal.log"
  kill "$PORTAL_PID"
  sleep 0.3
  portal_start "file://$RD/files/saved.aseprite"
  inject ctrlshift s sleep 2500
  check "SaveFile called" grep -q '"SaveFile"' "$RD/portal.log"
  check "file saved" test -f "$RD/files/saved.aseprite"
  check "still running" ase_alive
}

test_portal_eyedropper() {
  portal_start
  ase_start "$INI_SINGLE"
  new_sprite
  # Drag from the foreground color button and release outside the window
  inject move 78 $((CONTENT_H - 84)) down move 300 300 \
    move $OUTSIDE_X $((OUTSIDE_Y + 30)) move $OUTSIDE_X $OUTSIDE_Y sleep 300 up sleep 1500
  check "PickColor called" grep -q '"PickColor"' "$RD/portal.log"
  check "still running" ase_alive
}

test_input_method() {
  ase_start "$INI_SINGLE"
  inject ctrl n sleep 800
  "$TOOLS/fakeime" "にほんご" "日本語" 1000 > "$RD/ime.log" 2>&1
  check "text-input enabled in a text field" grep -q activated "$RD/ime.log"
  check "preedit and commit sent" grep -q committed "$RD/ime.log"
  # Each app commit makes the input method resend the preedit; the
  # app must not commit again in response (endless loop, see 006).
  local resent
  resent=$(sed -n 's/^preedit resent \([0-9]*\) times/\1/p' "$RD/ime.log")
  check "no commit loop with the input method (${resent:-?} resends)" test "${resent:-1000}" -lt 30
  inject key Escape
  check "still running" ase_alive
}

test_gpu_off_and_on() {
  # Destroys the Vulkan device while surfaces have cached textures (as
  # moving to another GPU does): the textures must be released before
  # the device, or re-uploading them later crashes.
  [ -n "$ASE_VULKAN" ] || { echo "  SKIP (Aseprite built without Vulkan)"; return; }
  ase_start "$INI_GPU" --verbose
  new_sprite
  # Preferences > General > Enable GPU acceleration (positions relative
  # to the center of the window, where the dialog is)
  local cx=$((CONTENT_W / 2)) cy=$((CONTENT_H / 2))
  local gpu_x=$((cx - 233)) gpu_y=$((cy - 77)) apply_x=$((cx + 232)) apply_y=$((cy + 301))
  inject ctrl k sleep 1500 move $gpu_x $gpu_y click sleep 300 move $apply_x $apply_y click sleep 1500
  shot gpu_off
  inject move $gpu_x $gpu_y click sleep 300 move $apply_x $apply_y click sleep 1500 key Escape sleep 800
  shot before
  stroke
  shot after
  local log="$RD/home/.config/aseprite/Aseprite.log"
  check "Vulkan started again" test "$(grep -c 'VK: Swapchain' "$log")" -ge 2
  # Textures cached by surfaces held the old context (the crash when
  # moving between GPUs); they must be released with it.
  check "cached textures released with the device" grep -qE 'Released [1-9][0-9]* cached textures' "$log"
  check "context destroyed before its device" sh -c "! grep -q 'still in use' '$log'"
  local n
  n=$(pixels_changed before after $((EDITOR_X - 60)) $((EDITOR_Y - 60)) 120 120)
  check "stroke drawn after GPU off/on ($n px changed)" test "$n" -gt 40
  check "still running" ase_alive
}

test_drop_image_from_browser() {
  # Like dragging an image from Firefox: an http URL (not a local file)
  # and the image itself. sway only (we need to place the source window).
  [ "$COMPOSITOR" = sway ] || { echo "  SKIP (needs sway)"; return; }
  ase_start "$INI_SINGLE" --verbose
  "$TOOLS/fakedrag" "$ASE_DATA/icons/ase64.png" > "$RD/drag.log" 2>&1 &
  local drag_pid=$!
  for _ in $(seq 1 50); do grep -q ready "$RD/drag.log" && break; sleep 0.1; done
  sleep 0.5
  inject move 1150 650 down sleep 200 move 1100 600 sleep 100 move 800 400 sleep 100 \
    move 500 300 sleep 100 move 480 310 sleep 300 up sleep 1500
  wait "$drag_pid" 2> /dev/null
  check "drag accepted (finished)" grep -q finished "$RD/drag.log"
  check "image received" grep -q 'send image/png' "$RD/drag.log"
  check "new sprite from the image" grep -q 'set_title("Sprite-0001' "$RD/ase.log"
  check "still running" ase_alive
}

test_gpu_vulkan() {
  [ -n "$ASE_VULKAN" ] || { echo "  SKIP (Aseprite built without Vulkan)"; return; }
  ase_start "$INI_GPU" --verbose
  new_sprite
  shot before
  stroke
  shot after
  check "Vulkan swapchain created" grep -q 'VK: Swapchain' "$RD/home/.config/aseprite/Aseprite.log"
  local n
  n=$(pixels_changed before after $((EDITOR_X - 60)) $((EDITOR_Y - 60)) 120 120)
  check "stroke drawn with Vulkan ($n px changed)" test "$n" -gt 40
  check "still running" ase_alive
}
