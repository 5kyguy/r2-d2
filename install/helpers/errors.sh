#!/bin/bash

# Track if we're already handling an error to prevent double-trapping
ERROR_HANDLING=false

# Cursor is usually hidden while we install
show_cursor() {
  printf "\033[?25h"
}

# gum and a failed sudo prompt can leave the terminal in raw mode. The next
# password read then does not match what was typed, and each miss counts
# toward pam_faillock. Restore a normal line mode before any sudo prompt.
restore_tty() {
  if [[ -e /dev/tty ]]; then
    stty sane </dev/tty 2>/dev/null || true
  fi
  show_cursor
}

sudo_lockout_hint() {
  gum style "If the password is correct, the account may be locked after repeated failures."
  gum style "Wait two minutes, or from a root shell run: faillock --user $USER --reset"
}

# Display signal lines from the install log (failures, errors, warnings),
# preferring them over the raw tail so the cause isn't buried under package
# noise. Falls back to the raw tail when nothing matches.
show_log_tail() {
  if [[ ! -f ${R2D2_INSTALL_LOG_FILE:-} ]]; then
    return 0
  fi

  local log_lines=$((TERM_HEIGHT - LOGO_HEIGHT - 8))
  ((log_lines < 1)) && log_lines=20
  local max_line_width=${LOG_LINE_WIDTH:-$((LOGO_WIDTH - 4))}

  local recent lines
  recent=$(tail -n 50 "$R2D2_INSTALL_LOG_FILE" 2>/dev/null | sanitize_log_lines)

  # Tool error/warning lines first (pacman, makepkg, helpers). The Failed:
  # marker is skipped on purpose — the failed script is shown separately below
  lines=$(grep -E '^(ERROR:|Error:|error:|WARNING:|warning:|==> (ERROR:|error:))' <<<"$recent" | tail -n "$log_lines")
  if [[ -z $lines ]]; then
    lines=$(tail -n "$log_lines" <<<"$recent")
  fi

  if [[ -n $lines ]]; then
    while IFS= read -r line; do
      if ((${#line} > max_line_width)); then
        local truncated_line="${line:0:max_line_width-3}..."
      else
        local truncated_line="$line"
      fi

      gum style "$truncated_line"
    done <<<"$lines"
  fi

  gum style "Full log: $R2D2_INSTALL_LOG_FILE"
  echo
}

# Display the failed command or script name
show_failed_script_or_command() {
  if [[ -n ${CURRENT_SCRIPT:-} ]]; then
    gum style "Failed script: $CURRENT_SCRIPT"
  else
    # Truncate long command lines to fit the display
    local cmd="${FAILED_COMMAND:-$BASH_COMMAND}"
    local max_cmd_width=${LOG_LINE_WIDTH:-$((LOGO_WIDTH - 4))}

    if ((${#cmd} > max_cmd_width)); then
      cmd="${cmd:0:max_cmd_width-3}..."
    fi

    gum style "$cmd"
  fi
}

# Save original stdout and stderr for trap to use
save_original_outputs() {
  exec 3>&1 4>&2
}

# Restore stdout and stderr to original (saved in FD 3 and 4)
# This ensures output goes to screen, not log file
restore_outputs() {
  if [[ -e /proc/self/fd/3 ]] && [[ -e /proc/self/fd/4 ]]; then
    exec 1>&3 2>&4
  fi
}

# Error handler. The exit status and failed command must be saved before any
# other command runs: the guard below used to overwrite $?, so the menu always
# reported exit code 0.
catch_errors() {
  local saved_status=$?
  local saved_command=$BASH_COMMAND
  local exit_code=${1:-$saved_status}
  local failed_command=${2:-${FAILED_COMMAND:-$saved_command}}

  # Prevent recursive error handling
  if [[ $ERROR_HANDLING == "true" ]]; then
    return
  fi
  ERROR_HANDLING=true
  FAILED_COMMAND=$failed_command

  set +e
  set +o pipefail

  stop_log_output
  # Nothing from the install may touch sudo while the menu owns the tty in
  # raw mode: a background sudo prompt would race the menu's key reader and
  # eat the typed password. Retries re-authenticate visibly via begin.sh.
  stop_sudo_keeper
  restore_outputs
  restore_tty

  clear_logo

  gum style --foreground 1 --padding "1 0 1 $PADDING_LEFT" "R2-D2 installation stopped!"
  show_log_tail

  gum style "This command halted with exit code $exit_code:"
  show_failed_script_or_command

  if ((exit_code == 130 || exit_code == 143)); then
    r2d2_telemetry_report_fail "$exit_code"
  fi

  if [[ ${R2D2_SUDO_AUTH_FAILED:-} == 1 || $failed_command == "sudo -v" ]] || grep -q 'sudo credentials expired' "$R2D2_INSTALL_LOG_FILE" 2>/dev/null; then
    echo
    sudo_lockout_hint
  fi

  # Offer options menu
  while true; do
    options=()
    options+=("Retry installation")
    options+=("View full log")
    options+=("Exit")

    choice=$(gum choose "${options[@]}" --header "What would you like to do?" --height 5 --padding "1 $PADDING_LEFT")
    restore_tty

    case "$choice" in
    "Retry installation")
      r2d2_telemetry_report_fail "$exit_code"
      # Replace this process. Returning used to resume the failed install
      # with errexit off, so every later script could fail and still continue.
      exec bash "$HOME/.local/share/r2-d2/install.sh"
      exit 1
      ;;
    "View full log")
      if command -v less &>/dev/null; then
        less "$R2D2_INSTALL_LOG_FILE"
      else
        tail "$R2D2_INSTALL_LOG_FILE"
      fi
      restore_tty
      ;;
    "Exit" | "")
      r2d2_telemetry_report_fail "$exit_code"
      exit 1
      ;;
    esac
  done
}

# One password at the start has to last until the install finishes. The default
# sudo ticket expires after 5 minutes, and logged steps redirect output away
# from the screen, so a later prompt times out unseen. timestamp_timeout=-1
# keeps the ticket until reboot. timestamp_type=global lets logged children
# and makepkg use that same ticket. The drop-in is removed when install ends.
INSTALL_SUDO_TIMESTAMP_DROPIN=/etc/sudoers.d/r2-d2-install-timestamp

enable_install_sudo_timestamp() {
  local tmp
  tmp=$(mktemp)
  cat >"$tmp" <<'EOF'
Defaults timestamp_timeout=-1
Defaults timestamp_type=global
EOF
  if ! sudo visudo -cf "$tmp" >/dev/null; then
    rm -f "$tmp"
    echo "ERROR: invalid install sudo timestamp drop-in" >&2
    return 1
  fi
  sudo install -m 440 "$tmp" "$INSTALL_SUDO_TIMESTAMP_DROPIN"
  rm -f "$tmp"
  # The password prompt created a per-terminal ticket. Refresh it now that
  # the drop-in makes the ticket global and valid until reboot.
  # sudo -v asks for a password even when NOPASSWD is set, so refresh with a command.
  sudo -n true || sudo -v
}

disable_install_sudo_timestamp() {
  sudo -n rm -f "$INSTALL_SUDO_TIMESTAMP_DROPIN" >/dev/null 2>&1 || true
}

# Keep sudo credentials warm for the whole install. Long phases (AUR builds
# and their downloads, the whisper model fetch) outlast sudo's timestamp; the
# run_logged children read stdin from /dev/null and the live monitor owns the
# screen, so a mid-install sudo prompt is invisible and times out — which
# kills yay's internal 'sudo pacman' dependency installs. -n never prompts.
SUDO_KEEPER_PID=""

start_sudo_keeper() {
  if [[ -n $SUDO_KEEPER_PID ]]; then
    return 0
  fi

  (
    while true; do
      # sudo -n -v asks for a password even when NOPASSWD is set.
      if ! sudo -n true >/dev/null 2>&1; then
        echo "ERROR: sudo keeper could not refresh credentials" >>"${R2D2_INSTALL_LOG_FILE:-/dev/null}"
      fi
      sleep 60
    done
  ) &
  SUDO_KEEPER_PID=$!
}

stop_sudo_keeper() {
  if [[ -n ${SUDO_KEEPER_PID:-} ]]; then
    kill $SUDO_KEEPER_PID 2>/dev/null || true
    wait $SUDO_KEEPER_PID 2>/dev/null || true
    unset SUDO_KEEPER_PID
  fi
}

# Exit handler - ensures cleanup happens on any exit
exit_handler() {
  local exit_code=$?
  local failed_command=$BASH_COMMAND

  stop_sudo_keeper
  disable_install_sudo_timestamp
  restore_tty

  # Only run if we're exiting with an error and haven't already handled it
  if ((exit_code != 0)) && [[ $ERROR_HANDLING != "true" ]]; then
    catch_errors "$exit_code" "$failed_command"
  else
    stop_log_output
    show_cursor
  fi
}

# Set up traps
trap catch_errors ERR
trap 'catch_errors 130' INT
trap 'catch_errors 143' TERM
trap exit_handler EXIT

# Save original outputs in case we trap
save_original_outputs
