#!/bin/bash

# Copy repo-managed support assets into their live ~/.config locations.

R2D2_PATH="${R2D2_PATH:-$HOME/.local/share/r2-d2}"
DEFAULT_CONFIG_DIR="$R2D2_PATH/default/config"

mkdir -p ~/.config/systemd/user
cp "$DEFAULT_CONFIG_DIR"/systemd/user/* ~/.config/systemd/user/

# Enable the WatchCat and Screen Time user services on fresh installs.
# Preflight marks every shipped migration as done, so the WatchCat migration
# never runs here. Enable only (no --now): the install has no graphical
# session yet, and both units start with graphical-session.target. When the
# user bus is unreachable, link the wants symlink the way the migration does.
for unit in r2-d2-watchcat.service r2-d2-screentime.service; do
  if ! systemctl --user enable "$unit" >/dev/null 2>&1; then
    wants_dir=~/.config/systemd/user/graphical-session.target.wants
    mkdir -p "$wants_dir"
    ln -sfn "$HOME/.config/systemd/user/$unit" "$wants_dir/$unit"
  fi
done

mkdir -p ~/.config/walker
cp "$DEFAULT_CONFIG_DIR"/walker/walker.desktop ~/.config/walker/
cp "$DEFAULT_CONFIG_DIR"/walker/restart.conf ~/.config/walker/
mkdir -p ~/.config/walker/themes
cp -R "$DEFAULT_CONFIG_DIR"/walker/themes/. ~/.config/walker/themes/

mkdir -p ~/.config/elephant/menus
cp "$DEFAULT_CONFIG_DIR"/elephant/menus/background_selector.lua ~/.config/elephant/menus/

mkdir -p ~/.config/hyprland-preview-share-picker
cp "$DEFAULT_CONFIG_DIR"/hyprland-preview-share-picker/* ~/.config/hyprland-preview-share-picker/

mkdir -p ~/.config/chromium/extensions/copy-url
cp "$DEFAULT_CONFIG_DIR"/chromium/extensions/copy-url/* ~/.config/chromium/extensions/copy-url/

cp "$DEFAULT_CONFIG_DIR"/xdg-terminals.list ~/.config/
