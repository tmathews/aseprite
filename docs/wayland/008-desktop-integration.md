# 008: Eyedropper, app icon, activation, gestures, touch

Status: implemented. Eyedropper tested headless against a fake portal
and live with kosmos's own picker (its Screenshot portal backend);
icon, activation and the pinch gesture object verified in the protocol
log; pinch needs a real touchpad; touch is untested (no touch screen,
and kosmos (the fork author's private compositor) doesn't expose `wl_touch` yet).

## Eyedropper outside our windows

Wayland apps can't read the screen, and don't know where their windows
are. The color button's eyedropper (drag from the foreground/background
color) keeps working inside our windows; when it's released outside
them, Aseprite asks the user to pick a color with the
`org.freedesktop.portal.Screenshot.PickColor` portal (the compositor
shows its own picker). `dlgs::pick_color_from_screen()` shares the
portal request code with the file dialog (`PortalRequest`).

## File dialogs keep the window alive

While waiting for a portal response, laf-dlgs polls the Wayland
connection too, so the compositor's pings are answered and the window
can be resized/repainted (it used to freeze while the dialog was open).

## App icon

`setIcons()` uses `xdg-toplevel-icon-v1` (Aseprite passes 32/64/128 px
icons). Without it the compositor uses the `.desktop` file for the
`aseprite` app_id.

## Activation

`activate()` uses `xdg-activation-v1` with the serial of the last input
event. Compositors focus a window when it's mapped, and Aseprite
activates its main window right after opening a floating one (the
Preview), so the request waits until all our windows are on screen.

## Touchpad pinch and touch screens

* `zwp_pointer_gestures_v1` pinch → `TouchMagnify` events with the
  change of scale since the previous event (as on macOS); Aseprite zooms
  the editor. Two-finger scrolling already worked (precise wheel).
* `wl_touch`: the first touch point acts as the mouse
  (`PointerType::Touch`).

## Not done

* Color management (`color-management-v1`): kosmos doesn't support it.
* Pen tilt/rotation: `os::Event` has no fields for them and Aseprite
  doesn't use them. Tablet pads are still ignored.
