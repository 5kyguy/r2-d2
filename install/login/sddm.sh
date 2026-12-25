#!/bin/bash

# Reuse the preflight helper so autologin uses the same LUKS check as guard.sh.
if ! declare -F root_is_encrypted >/dev/null 2>&1; then
  R2D2_GUARD_HELPERS_ONLY=1 source "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/preflight/guard.sh"
  unset R2D2_GUARD_HELPERS_ONLY
fi

# Install r2-d2 SDDM theme
r2-d2-refresh-sddm

# Setup SDDM login service
sudo mkdir -p /etc/sddm.conf.d
if root_is_encrypted; then
  if [[ ! -f /etc/sddm.conf.d/autologin.conf ]] || ! grep -q '^\[Autologin\]' /etc/sddm.conf.d/autologin.conf 2>/dev/null; then
    cat <<EOF | sudo tee /etc/sddm.conf.d/autologin.conf
[Autologin]
User=$USER
Session=hyprland-uwsm

[Theme]
Current=r2-d2
EOF
  fi

  # Prevent SDDM from creating an encrypted login keyring (Default_Keyring) that
  # conflicts with the passwordless Default_keyring used for auto-unlock.
  sudo sed -i '/pam_gnome_keyring\.so/d' /etc/pam.d/sddm
else
  echo "Root is not LUKS-encrypted; skipping SDDM autologin and using a normal login screen."
  cat <<EOF | sudo tee /etc/sddm.conf.d/autologin.conf
[Theme]
Current=r2-d2
EOF
fi

# Don't use --now here; it can cause issues for manual installs
r2-d2-pkg-add sddm
sudo systemctl enable sddm.service
