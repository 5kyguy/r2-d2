#!/bin/bash

# Write the install-time git identity to ~/.config/git/user. The shipped
# config/git/config includes that file. Skip without touching an existing
# user file when both values are blank.

if [[ -z ${R2D2_USER_NAME+x} || -z ${R2D2_USER_EMAIL+x} ]] && [[ -t 0 && -t 1 ]]; then
  # shellcheck source=../preflight/identification.sh
  source "${R2D2_INSTALL:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}/preflight/identification.sh"
fi

name="${R2D2_USER_NAME:-}"
email="${R2D2_USER_EMAIL:-}"

if [[ -n ${name//[[:space:]]/} || -n ${email//[[:space:]]/} ]]; then
  target="$HOME/.config/git/user"
  mkdir -p "$HOME/.config/git"
  tmp=$(mktemp "$HOME/.config/git/user.XXXXXX")

  if [[ -f $target ]]; then
    cp -p "$target" "$tmp"
  else
    chmod 600 "$tmp"
  fi

  write_ok=1
  if [[ -n ${name//[[:space:]]/} ]]; then
    git config --file "$tmp" user.name "$name" || write_ok=0
  fi
  if ((write_ok)) && [[ -n ${email//[[:space:]]/} ]]; then
    git config --file "$tmp" user.email "$email" || write_ok=0
  fi
  if ((write_ok)) && mv -f "$tmp" "$target"; then
    :
  else
    rm -f "$tmp"
    return 1 2>/dev/null || exit 1
  fi
fi
