#!/bin/bash

# Turn the idle lock (hypridle) on once, on a fresh install. Autostart starts
# hypridle only while ~/.local/state/r2-d2/toggles/idle-lock exists, and
# r2-d2-toggle-idle removes that file to opt out. The marker records that the
# default was applied, so re-running this step (a reinstall) never turns the
# idle lock back on after the user opted out.

STATE_DIR="$HOME/.local/state/r2-d2"
SEEDED="$STATE_DIR/idle-lock-defaulted"

if [[ ! -f $SEEDED ]]; then
  mkdir -p "$STATE_DIR/toggles"
  touch "$STATE_DIR/toggles/idle-lock" "$SEEDED"
fi
