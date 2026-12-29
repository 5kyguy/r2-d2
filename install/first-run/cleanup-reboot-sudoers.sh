#!/bin/bash

if sudo test -f /etc/sudoers.d/99-r2-d2-installer-reboot; then
  sudo rm -f /etc/sudoers.d/99-r2-d2-installer-reboot
fi

# A crashed install can leave the never-expire sudo ticket drop-in behind.
if sudo test -f /etc/sudoers.d/r2-d2-install-timestamp; then
  sudo rm -f /etc/sudoers.d/r2-d2-install-timestamp
fi
