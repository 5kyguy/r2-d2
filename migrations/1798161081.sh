#!/bin/bash

echo "Install the lock screen PAM file if it is missing"

# Fresh installs after the v0.1.0 migration wipe never ran r2-d2-apply-lock,
# so Super+L and lock-before-sleep refuse with missing-pam. Repair and reset
# re-run the installer; this covers machines that only take r2-d2-update.
if [[ ! -f /etc/pam.d/r2-d2-lock-password ]]; then
  r2-d2-apply-lock
fi
