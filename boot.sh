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
    echo "Failed to sync and install git after $max_attempts attempt(s)." >&2
    exit 1
  fi
  refresh_mirrorlist_fallback || exit 1
  attempt=$((attempt + 1))
done

# Fresh installs land on the newest published R2-D2 release (the GitHub
# "latest" release, currently v0.1.0). The inherited Omarchy v2/v3 tags sort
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
# shellcheck source=install.sh
source "$dest/install.sh"
