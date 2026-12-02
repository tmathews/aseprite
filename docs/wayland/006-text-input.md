# 006: Dead keys, Compose and input methods

Status: dead keys/Compose implemented and tested headless (us-intl
layout). Input methods (text-input-v3) implemented, untested (needs an
IME such as fcitx5 running on the compositor).

Addresses: #4538 (Wayland IME), dead keys in text fields (not handled
at all in step one).

## Design

* Only while a text field has the focus (`System::setTextInput(true)`),
  so keys stay plain shortcuts everywhere else.
* **Dead keys and the Compose key**: `xkb_compose` with the table for
  the user's locale (`LC_ALL`/`LC_CTYPE`/`LANG`, plus `~/.XCompose`).
  While composing, a dead key generates a KeyDown with
  `setDeadKey(true)` and its spacing character (e.g. `´`), which
  Aseprite's entry shows selected (same as Windows/macOS); the
  composed text is sent as KeyDown events with the characters.
  Cancelled sequences are dropped. The state is reset when the text
  field or the keyboard focus changes.
* **Input methods**: `zwp_text_input_v3` (bound at version 1). Enabled
  while a text field in the focused window is active, with
  `set_cursor_rectangle` at the caret so the candidates window is
  placed there. Committed strings become KeyDown events with unicode
  characters (as the Windows IME does). Preedit text is not drawn yet.

## Results (headless, us-intl keymap from the virtual keyboard)

| Keys | Result |
|---|---|
| `dead_acute` | `´` shown selected |
| `dead_acute`, `e` | `é` |
| `dead_acute`, `space` | `'` |
