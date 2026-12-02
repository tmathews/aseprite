# 002: Popups and multiple windows

Status: open. Needs decisions before design.

Upstream's "UI with multiple windows" option (`multiple_windows`,
off by default) turns every menu, dialog, and tooltip into its own
native window placed at absolute screen coordinates. Wayland clients
cannot place windows, so this needs a deliberate design. Until then,
the fork runs with the option forced off (see
[001](001-core-backend.md)).

Related issues: #3030, #3255, #2920, and the Sway/niri centered-menu
reports in #3448.
