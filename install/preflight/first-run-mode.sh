#!/bin/bash

# Set first-run mode marker so we can install stuff post-installation
mkdir -p ~/.local/state/r2-d2
touch ~/.local/state/r2-d2/first-run.mode

# Passwordless sudo for the exact commands first-run needs after login.
# visudo rejects a bad draft before it is installed.
tmp=$(mktemp)
cat >"$tmp" <<EOF
Cmnd_Alias FIRST_RUN_CLEANUP = /usr/bin/rm -f /etc/sudoers.d/first-run, /bin/rm -f /etc/sudoers.d/first-run
Cmnd_Alias SYMLINK_RESOLVED = /usr/bin/ln -sf /run/systemd/resolve/stub-resolv.conf /etc/resolv.conf
$USER ALL=(ALL) NOPASSWD: /usr/bin/test -f /etc/sudoers.d/99-r2-d2-installer-reboot
$USER ALL=(ALL) NOPASSWD: /usr/bin/rm -f /etc/sudoers.d/99-r2-d2-installer-reboot
$USER ALL=(ALL) NOPASSWD: /bin/rm -f /etc/sudoers.d/99-r2-d2-installer-reboot
$USER ALL=(ALL) NOPASSWD: /usr/bin/test -f /etc/sudoers.d/r2-d2-install-timestamp
$USER ALL=(ALL) NOPASSWD: /usr/bin/rm -f /etc/sudoers.d/r2-d2-install-timestamp
$USER ALL=(ALL) NOPASSWD: /bin/rm -f /etc/sudoers.d/r2-d2-install-timestamp
$USER ALL=(ALL) NOPASSWD: /usr/bin/ufw default deny incoming
$USER ALL=(ALL) NOPASSWD: /usr/bin/ufw default allow outgoing
$USER ALL=(ALL) NOPASSWD: /usr/bin/ufw allow 53317/udp
$USER ALL=(ALL) NOPASSWD: /usr/bin/ufw allow 53317/tcp
$USER ALL=(ALL) NOPASSWD: /usr/bin/ufw allow in proto udp from 172.16.0.0/12 to 172.17.0.1 port 53 comment allow-docker-dns
$USER ALL=(ALL) NOPASSWD: /usr/bin/ufw --force enable
$USER ALL=(ALL) NOPASSWD: /usr/bin/ufw reload
$USER ALL=(ALL) NOPASSWD: /usr/bin/ufw-docker install
$USER ALL=(ALL) NOPASSWD: /usr/bin/systemctl enable ufw
$USER ALL=(ALL) NOPASSWD: /usr/bin/systemctl enable --now systemd-resolved
$USER ALL=(ALL) NOPASSWD: /usr/bin/systemctl enable --now power-profiles-daemon
$USER ALL=(ALL) NOPASSWD: /usr/bin/gtk-update-icon-cache /usr/share/icons/Yaru
$USER ALL=(ALL) NOPASSWD: /usr/bin/rm -f /etc/udev/rules.d/99-power-profile.rules
$USER ALL=(ALL) NOPASSWD: /bin/rm -f /etc/udev/rules.d/99-power-profile.rules
$USER ALL=(ALL) NOPASSWD: /usr/bin/tee /etc/udev/rules.d/99-power-profile.rules
$USER ALL=(ALL) NOPASSWD: /usr/bin/udevadm control --reload
$USER ALL=(ALL) NOPASSWD: /usr/bin/udevadm trigger --subsystem-match=power_supply
$USER ALL=(ALL) NOPASSWD: SYMLINK_RESOLVED
$USER ALL=(ALL) NOPASSWD: FIRST_RUN_CLEANUP
EOF

if ! visudo -cf "$tmp" >/dev/null 2>&1; then
  echo "Invalid first-run sudoers; refusing to install" >&2
  rm -f "$tmp"
  exit 1
fi

sudo install -Dm440 -o root -g root "$tmp" /etc/sudoers.d/first-run
rm -f "$tmp"
