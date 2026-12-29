#!/bin/bash

set -e

ansi_art='     ▄▄▄▄▄▄▄▄    ▄▄▄▄▄▄▄▄        ▄▄▄▄▄▄▄▄▄▄      ▄▄▄▄▄▄▄▄
   ▄██▀▀▀▀███  ▄██▀▀▀▀▀▀██▄       ▀███▀▀▀▀██▄  ▄██▀▀▀▀▀▀██▄
   ███    ███  ███      ███        ███    ███  ███      ███
   ███    ███         ▄███▀        ███    ███         ▄███▀
 ▄█████████▀        ▄███▀   ████   ███    ███       ▄███▀
 ▄▄███▄▄▄▄▄▄▄     ▄███▀            ███    ███     ▄███▀
  ▀███▀▀▀▀███   ▄███▀              ███    ███   ▄███▀
   ███    ███  ████▄▄▄▄▄▄▄▄       ▄███▄▄▄▄██▀  ████▄▄▄▄▄▄▄▄
   ▀▀▀    ███  ▀▀▀▀▀▀▀▀▀▀▀▀      ▀▀▀▀▀▀▀▀▀▀    ▀▀▀▀▀▀▀▀▀▀▀▀'

clear || true
echo -e "\n$ansi_art\n"

r2d2_boot_json_escape() {
  local value=$1
  value=${value//\\/\\\\}
  value=${value//\"/\\\"}
  value=${value//$'\n'/ }
  printf '%s' "$value"
}

r2d2_boot_cpu_name() {
  local name
  name=$(grep -m1 '^model name' /proc/cpuinfo 2>/dev/null | sed 's/^model name[[:space:]]*:[[:space:]]*//' || true)
  name=${name:-unknown}
  if ((${#name} > 120)); then
    name="${name:0:117}..."
  fi
  printf '%s' "$name"
}

r2d2_boot_telemetry_fail() {
  local reason=$1
  [[ ${R2D2_TELEMETRY:-1} == 0 ]] && return 0
  if [[ -n ${HOME:-} ]]; then
    reason=${reason//$HOME/\$HOME}
  fi
  if ((${#reason} > 200)); then
    reason="${reason:0:197}..."
  fi
  command -v curl &>/dev/null || return 0
  local cpu payload
  cpu=$(r2d2_boot_cpu_name)
  payload=$(printf '{"cpu_name":"%s","fail_reason":"%s"}' "$(r2d2_boot_json_escape "$cpu")" "$(r2d2_boot_json_escape "$reason")")
  curl -fsS --max-time 5 -X POST \
    -H 'Content-Type: application/json' \
    -d "$payload" \
    https://skyguy.dev/api/r2d2/fail >/dev/null 2>&1 || true
}

r2d2_boot_die() {
  local reason=$1
  echo "$reason" >&2
  r2d2_boot_telemetry_fail "$reason"
  trap - ERR
  exit 1
}

r2d2_boot_on_err() {
  local exit_code=$?
  local cmd=$BASH_COMMAND
  ((exit_code == 0)) && return 0
  local reason="boot.sh: $cmd (exit $exit_code)"
  r2d2_boot_telemetry_fail "$reason"
  trap - ERR
  exit "$exit_code"
}
trap r2d2_boot_on_err ERR

# Seed a working mirrorlist up front; on failure refresh from Arch's mirror status API and retry.
set_initial_mirror() {
  # Keep the mirrorlist the machine had before R2-D2 touched it, once.
  if [[ -f /etc/pacman.d/mirrorlist && ! -e /etc/pacman.d/mirrorlist.pre-r2d2 ]]; then
    sudo cp -a /etc/pacman.d/mirrorlist /etc/pacman.d/mirrorlist.pre-r2d2
  fi

  # Arch's official geoIP CDN mirror — reliable single-line default.
  echo 'Server = https://geo.mirror.pkgbuild.com/$repo/os/$arch' | sudo tee /etc/pacman.d/mirrorlist >/dev/null
}

refresh_mirrorlist_fallback() {
  echo "Initial mirror failed. Refreshing mirrorlist from Arch Linux mirrors..."
  if curl -fsSL 'https://archlinux.org/mirrorlist/?country=all&protocol=https&use_mirror_status=on' |
    sed 's/^#Server/Server/' | sudo tee /etc/pacman.d/mirrorlist >/dev/null; then
    echo "Mirrorlist updated. Retrying..."
    return 0
  fi
  echo "Could not refresh mirrorlist." >&2
  return 1
}

set_initial_mirror
max_attempts=2
attempt=1
while ! sudo pacman -Syu --noconfirm --needed git; do
  if ((attempt >= max_attempts)); then
    r2d2_boot_die "Failed to sync and install git after $max_attempts attempt(s)."
  fi
  refresh_mirrorlist_fallback || r2d2_boot_die "Could not refresh mirrorlist."
  attempt=$((attempt + 1))
done

# Fresh installs land on the newest published R2-D2 release (the GitHub
# "latest" release). The inherited Omarchy v2/v3 tags sort
# higher, so never pick a tag by version order. R2D2_REF=master opts in to
# the master branch; any other R2D2_REF checks out that branch or tag.
repo_url="https://github.com/5kyguy/r2-d2.git"
dest="$HOME/.local/share/r2-d2"
ref="${R2D2_REF:-}"

if [[ -z $ref ]]; then
  latest_url=$(curl -fsSL -o /dev/null -w '%{url_effective}' https://github.com/5kyguy/r2-d2/releases/latest || true)
  if [[ $latest_url == */releases/tag/* ]]; then
    ref="${latest_url##*/releases/tag/}"
  else
    ref=master
    echo "Could not find the latest R2-D2 release; using master."
  fi
fi

echo -e "\nCloning from: $repo_url (ref: $ref)"

# Clone beside the destination and swap it in only once the clone and
# checkout succeed, so a failed download leaves an existing checkout alone.
mkdir -p ~/.local/share
clone_dir=$(mktemp -d ~/.local/share/r2-d2.clone.XXXXXX)
trap 'rm -rf "$clone_dir"' EXIT

git clone --depth 1 "$repo_url" "$clone_dir/r2-d2" >/dev/null
if [[ $ref == master ]]; then
  git -C "$clone_dir/r2-d2" checkout -q -B master origin/master
else
  git -C "$clone_dir/r2-d2" fetch -q --depth 1 origin "+refs/heads/$ref:refs/remotes/origin/$ref" 2>/dev/null ||
    git -C "$clone_dir/r2-d2" fetch -q --depth 1 origin "refs/tags/$ref:refs/tags/$ref"
  if git -C "$clone_dir/r2-d2" show-ref --verify --quiet "refs/remotes/origin/$ref"; then
    git -C "$clone_dir/r2-d2" checkout -q -B "$ref" "origin/$ref"
  else
    git -C "$clone_dir/r2-d2" checkout -q --detach "refs/tags/$ref"
  fi
fi

if [[ -e $dest || -L $dest ]]; then
  backup="$dest.pre-boot.$(date +%s)"
  mv "$dest" "$backup"
  echo "Moved the previous checkout to $backup"
fi
mv "$clone_dir/r2-d2" "$dest"

echo -e "\nInstallation starting..."
# install.sh owns failure reporting from here. Leaving the boot ERR trap in
# place would count the same failed install twice.
trap - ERR
# shellcheck source=install.sh
source "$dest/install.sh"
