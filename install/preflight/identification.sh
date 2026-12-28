#!/bin/bash

# Collect git and XCompose identity on a real terminal. Safe to source more
# than once: values already present in R2D2_USER_NAME / R2D2_USER_EMAIL are
# kept, including blanks from a skipped prompt.

r2d2_identification_default() {
  local key=$1
  local value=""

  if [[ -f $HOME/.config/git/user ]]; then
    value=$(git config --file "$HOME/.config/git/user" --get "$key" 2>/dev/null || true)
  fi
  if [[ -z $value ]]; then
    value=$(git config --global --get "$key" 2>/dev/null || true)
  fi
  printf '%s' "$value"
}

r2d2_identification_have_gum() {
  if command -v r2-d2-cmd-present &>/dev/null && r2-d2-cmd-present gum; then
    return 0
  fi
  command -v gum &>/dev/null
}

r2d2_identification_prompt() {
  local label=$1
  local default=$2
  local value=""

  if r2d2_identification_have_gum; then
    value=$(gum input --value "$default" --placeholder "$label" --prompt "$label> " || true)
  elif [[ -n $default ]]; then
    read -r -p "$label [$default]> " value || true
    [[ -z $value ]] && value=$default
  else
    read -r -p "$label> " value || true
  fi
  printf '%s' "$value"
}

r2d2_need_name=0
r2d2_need_email=0
[[ -z ${R2D2_USER_NAME+x} ]] && r2d2_need_name=1
[[ -z ${R2D2_USER_EMAIL+x} ]] && r2d2_need_email=1

if ((r2d2_need_name)); then
  R2D2_USER_NAME=$(r2d2_identification_default user.name)
fi
if ((r2d2_need_email)); then
  R2D2_USER_EMAIL=$(r2d2_identification_default user.email)
fi

if [[ -t 0 && -t 1 ]] && ((r2d2_need_name || r2d2_need_email)); then
  echo "Enter identification for git and autocomplete (leave blank to skip)..."
  if ((r2d2_need_name)); then
    R2D2_USER_NAME=$(r2d2_identification_prompt "Name" "$R2D2_USER_NAME")
  fi
  if ((r2d2_need_email)); then
    R2D2_USER_EMAIL=$(r2d2_identification_prompt "Email" "$R2D2_USER_EMAIL")
  fi
  restore_tty
fi

export R2D2_USER_NAME R2D2_USER_EMAIL

unset r2d2_need_name r2d2_need_email
unset -f r2d2_identification_default r2d2_identification_have_gum r2d2_identification_prompt
