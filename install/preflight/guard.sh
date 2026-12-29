#!/bin/bash

abort() {
  local tty=/dev/tty
  if [[ ! -e $tty ]]; then
    echo -e "\e[31mR2-D2 install requires: $1\e[0m" >&2
    exit 1
  fi

  echo -e "\e[31mR2-D2 install requires: $1\e[0m" >"$tty"
  echo >"$tty"
  read -r -p "Proceed anyway on your own accord and without assistance? [y/N] " answer <"$tty"
  [[ ${answer,,} == y ]] || {
    export R2D2_GUARD_DECLINED=1
    exit 1
  }
}

# True when / sits on a crypt (LUKS) device. Walks parents so LUKS, LVM-on-LUKS,
# and btrfs subvolume SOURCE values such as /dev/mapper/root[/@] all match.
root_is_encrypted() {
  local src types type
  src=$(findmnt -no SOURCE / 2>/dev/null) || return 1
  src=${src%%\[*}
  [[ -n $src ]] || return 1
  types=$(lsblk -s -nro TYPE -- "$src" 2>/dev/null) || return 1
  while IFS= read -r type; do
    [[ $type == "crypt" ]] && return 0
  done <<<"$types"
  return 1
}

export -f root_is_encrypted

# Login scripts source this file only for the helper above.
if [[ ${R2D2_GUARD_HELPERS_ONLY:-} == 1 ]]; then
  return 0 2>/dev/null || exit 0
fi

# Must be an Arch distro
if [[ ! -f /etc/arch-release ]]; then
  abort "Vanilla Arch"
fi

# Must not be an Arch derivative distro
for marker in /etc/cachyos-release /etc/eos-release /etc/garuda-release /etc/manjaro-release; do
  if [[ -f $marker ]]; then
    abort "Vanilla Arch"
  fi
done

# Must not be running as root
if ((EUID == 0)); then
  abort "Running as root (not user)"
fi

# Must be x86 only to fully work
if [[ $(uname -m) != "x86_64" ]]; then
  abort "x86_64 CPU"
fi

# Must have secure boot disabled
if bootctl status 2>/dev/null | grep -q 'Secure Boot: enabled'; then
  abort "Secure Boot disabled"
fi

# Must not have Gnome or KDE already install
if pacman -Qe gnome-shell &>/dev/null || pacman -Qe plasma-desktop &>/dev/null; then
  abort "Fresh + Vanilla Arch"
fi

# Must have limine installed
command -v limine &>/dev/null || abort "Limine bootloader"

# Must have btrfs root filesystem
[[ $(findmnt -n -o FSTYPE /) == "btrfs" ]] || abort "Btrfs root filesystem"

# Must have LUKS-encrypted root filesystem
root_is_encrypted || abort "LUKS-encrypted root filesystem; continuing skips SDDM autologin and the passwordless keyring"

# Untested hardware: warn only. Primary tested machine is HP ZBook Ultra G1a / AMD.
if ! r2-d2-hw-tested; then
  echo -e "\e[33mWarning: R2-D2 is primarily tested on HP ZBook Ultra G1a (AMD). Other hardware may need extra setup.\e[0m" >&2
fi

# Cleared all guards
echo "Guards: OK"
