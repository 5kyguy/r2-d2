#!/bin/bash

# Ask for sudo credentials before the layout is drawn: a cold-ticket prompt
# prints lines that would shift the monitor's rows and wreck the display.
# The drop-in keeps that one ticket valid until reboot, and the keeper
# refreshes it in case something clears the cache mid-install.
restore_tty
if ! sudo -n true && ! sudo -v; then
  R2D2_SUDO_AUTH_FAILED=1
  echo "sudo authentication failed."
  echo "If the password is correct, the account may be locked after repeated failures."
  echo "Wait two minutes, or from a root shell run: faillock --user $USER --reset"
  exit 1
fi
enable_install_sudo_timestamp || exit 1

clear_logo
echo
# The live monitor paints the status bar and log lines below the logo
start_install_log
# Start the keeper after the log exists so a failed refresh is recorded.
start_sudo_keeper
