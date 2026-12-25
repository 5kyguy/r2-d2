#!/bin/bash

# Remap Copilot key (Super+Shift+F23) to Super+Alt+Space (R2-D2 menu) using makima.
# Trigger: r2-d2-hw-copilot — a keyboard reports KEY_F23 (standard Copilot chord
# on kernel 6.14+). HP ZBook firmware sends Shift+Meta with no F23, so those
# machines use the keyd ZBook remap instead and skip makima's keyboard grab.

R2D2_PATH="${R2D2_PATH:-$HOME/.local/share/r2-d2}"

if ! r2-d2-hw-copilot; then
  echo "No Copilot F23 key detected; skipping makima."
  exit 0
fi

r2-d2-pkg-aur-add makima-bin

mkdir -p "$HOME/.config/makima"
cp "$R2D2_PATH/default/makima/AT Translated Set 2 Keyboard.toml" "$HOME/.config/makima/"

# Create systemd override with correct user and config path
sudo mkdir -p /etc/systemd/system/makima.service.d
sudo tee /etc/systemd/system/makima.service.d/override.conf >/dev/null <<EOF
[Service]
User=$USER
Environment="MAKIMA_CONFIG=/home/$USER/.config/makima"
EOF

sudo systemctl daemon-reload
if declare -F chrootable_systemctl_enable >/dev/null; then
  chrootable_systemctl_enable makima.service
else
  sudo systemctl enable --now makima.service
fi
