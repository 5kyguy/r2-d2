#!/bin/bash

# Install the linux-firmware splits for hardware present on this machine.
# The linux-firmware meta package pulls in every vendor.
# Usage: firmware.sh [--list]   --list prints the matching packages only.

SYSFS="${R2D2_SYSFS:-/sys}"

declare -A seen=()
PACKAGES=()
unknown=0

add_pkg() {
  local pkg="linux-firmware-$1"
  [[ -n ${seen[$pkg]+x} ]] && return 0
  seen[$pkg]=1
  PACKAGES+=("$pkg")
}

add_pkg other

# Cirrus and TI speaker amps often hide behind the HD audio codec, and both
# sets are small, so keep them everywhere.
add_pkg cirrus
add_pkg ti

if r2-d2-hw-cpu-amd; then
  add_pkg amd
elif r2-d2-hw-cpu-intel; then
  add_pkg intel
fi

shopt -s nullglob
pci_devices=("$SYSFS"/bus/pci/devices/*)
if ((${#pci_devices[@]} == 0)); then
  echo "Could not read PCI devices; skipping firmware detection." >&2
  exit 1
fi

for dev in "${pci_devices[@]}"; do
  vendor=$(<"$dev/vendor") || exit 1
  class=$(<"$dev/class") || exit 1
  case $vendor in
  0x1002)
    # Early amdgpu chips still load files from the radeon set.
    if [[ $class == 0x03* ]]; then
      add_pkg amdgpu
      add_pkg radeon
    fi
    ;;
  0x1022) add_pkg amd ;;
  0x8086) add_pkg intel ;;
  0x10de) add_pkg nvidia ;;
  0x14c3 | 0x1814 | 0x0e8d) add_pkg mediatek ;;
  0x168c | 0x17cb | 0x1969 | 0x1ae9) add_pkg atheros ;;
  0x14e4) add_pkg broadcom ;;
  0x10ec) add_pkg realtek ;;
  *)
    # An unrecognized wireless card may need any of the sets.
    [[ $class == 0x0280* ]] && unknown=1
    ;;
  esac
done

for dev in "$SYSFS"/bus/usb/devices/*; do
  [[ -r $dev/idVendor ]] || continue
  case $(<"$dev/idVendor") in
  8087) add_pkg intel ;;
  0e8d | 148f | 0db0) add_pkg mediatek ;;
  0cf3) add_pkg atheros ;;
  0a5c | 04b4) add_pkg broadcom ;;
  0bda) add_pkg realtek ;;
  esac
done

# Rebranded USB adapters carry another vendor ID, so also follow the
# firmware their bound kernel drivers ask for.
while read -r module; do
  while read -r fw; do
    case $fw in
    mediatek/* | mt7* | rt2* | rt3*) add_pkg mediatek ;;
    ath* | ar3k/* | ar7* | ar9* | htc_* | carl9170* | qca/*) add_pkg atheros ;;
    brcm/* | cypress/*) add_pkg broadcom ;;
    rtlwifi/* | rtw8* | rtw9* | rtl_bt/* | rtl_nic/* | realtek/*) add_pkg realtek ;;
    intel/*) add_pkg intel ;;
    esac
  done < <(modinfo -F firmware "$module" 2>/dev/null)
done < <(for link in "$SYSFS"/bus/usb/devices/*/driver/module; do basename "$(readlink "$link")"; done | sort -u)

if ((unknown)); then
  for set in intel mediatek atheros broadcom realtek; do
    add_pkg "$set"
  done
fi

if [[ ${1:-} == "--list" ]]; then
  printf '%s\n' "${PACKAGES[@]}"
  exit 0
fi

r2-d2-pkg-add "${PACKAGES[@]}" || exit 1

# Splits pulled in by the meta package are marked as dependencies. Mark them
# explicit so the orphan cleanup never offers firmware this machine needs.
mapfile -t deps < <(pacman -Qdq "${PACKAGES[@]}" 2>/dev/null)
if ((${#deps[@]} > 0)); then
  sudo pacman -D --asexplicit "${deps[@]}" >/dev/null || exit 1
fi
