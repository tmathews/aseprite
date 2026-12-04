# 006: Dead keys, Compose and input methods

Status: implemented. Dead keys tested headless (us-intl layout); input
methods tested on a real session and headless with a fake
input-method-v2 client.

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
  characters (as the Windows IME does).
* **Preedit**: laf has no preedit API, so the text being composed is
  inserted as regular characters (the last one as a dead key, which the
  entry shows selected) and removed with backspaces when it changes or
  when the text is committed. When the field loses the focus mid-
  composition the inserted preedit stays as regular text, like
  "commit on focus out" of the Windows IMEs (we can't remove it: the
  backspaces would go to the next field). Verified with fcitx5 + mozc:
  the input method discards its composition when the text input is
  disabled, so the text isn't inserted again in the next field. An
  input method that commits its composition on deactivation (ibus can)
  might insert it again in the next field (untested).
* **No commit loop**: input methods answer each `commit` (fcitx5 sends
  the preedit again), and showing that preedit moves the caret. So we
  only commit when the caret rectangle or the enabled state changes,
  and an identical preedit isn't inserted again. Before this, fcitx5 +
  mozc made ~1,750 commits in a few seconds and kosmos (the fork author's private compositor, based on Smithay)
  disconnected Aseprite when its event buffer filled up ("Broken
  pipe"). The fake input method of `tests/wayland` resends the preedit
  on each commit to catch this.

## Results (headless, us-intl keymap from the virtual keyboard)

| Keys | Result |
|---|---|
| `dead_acute` | `´` shown selected |
| `dead_acute`, `e` | `é` |
| `dead_acute`, `space` | `'` |
