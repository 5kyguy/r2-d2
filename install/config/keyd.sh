#!/bin/bash

# Map Caps Lock → Left Super via keyd; Caps Lock lock state disabled (see default/keyd/default.conf).
# HP ZBook Copilot firmware sends Shift+Meta with no F23. That chord is remapped
# only when r2-d2-hw-zbook matches, so Super+Shift stays usable on other keyboards.
# r2-d2-config-sync-live copies repo config/ into ~/.config and does not touch
# default/keyd or /etc/keyd.

R2D2_PATH="${R2D2_PATH:-$HOME/.local/share/r2-d2}"

sudo mkdir -p /etc/keyd
sudo cp "$R2D2_PATH/default/keyd/default.conf" /etc/keyd/default.conf
sudo rm -f /etc/keyd/zbook-copilot /etc/keyd/zbook-copilot.conf

if r2-d2-hw-zbook; then
  sudo cp "$R2D2_PATH/default/keyd/zbook-copilot" /etc/keyd/zbook-copilot
  printf '\ninclude zbook-copilot\n' | sudo tee -a /etc/keyd/default.conf >/dev/null
fi

if declare -F chrootable_systemctl_enable >/dev/null; then
  chrootable_systemctl_enable keyd.service keyd
else
  sudo systemctl enable --now keyd.service
fi
sudo systemctl restart keyd
