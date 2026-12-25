#!/bin/bash

# Set default XCompose that is triggered with CapsLock

escape_xcompose() {
  local value=$1
  value=${value//$'\r'/}
  value=${value//$'\n'/}
  value=${value//\\/\\\\}
  value=${value//\"/\\\"}
  printf '%s' "$value"
}

name="${R2D2_USER_NAME:-}"
email="${R2D2_USER_EMAIL:-}"

if [[ -z $name ]]; then
  name=$(git config --file "$HOME/.config/git/user" --get user.name 2>/dev/null || true)
fi
if [[ -z $email ]]; then
  email=$(git config --file "$HOME/.config/git/user" --get user.email 2>/dev/null || true)
fi

{
  echo "# Run r2-d2-restart-xcompose to apply changes"
  echo
  echo "# Include fast emoji access"
  echo 'include "%H/.config/xcompose"'

  if [[ -n ${name//[[:space:]]/} || -n ${email//[[:space:]]/} ]]; then
    echo
    echo "# Identification"
    if [[ -n ${name//[[:space:]]/} ]]; then
      printf '<Multi_key> <space> <n> : "%s"\n' "$(escape_xcompose "$name")"
    fi
    if [[ -n ${email//[[:space:]]/} ]]; then
      printf '<Multi_key> <space> <e> : "%s"\n' "$(escape_xcompose "$email")"
    fi
  fi
} >~/.XCompose

unset -f escape_xcompose
