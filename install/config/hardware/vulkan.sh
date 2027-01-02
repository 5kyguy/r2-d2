#!/bin/bash

# Install Vulkan and VA-API drivers matching detected GPU hardware.
# Reads sysfs so only display devices (PCI class 0x03) count.

SYSFS="${R2D2_SYSFS:-/sys}"
PACKAGES=()
amd=0 intel=0 nvidia=0

shopt -s nullglob
for dev in "$SYSFS"/bus/pci/devices/*; do
  [[ $(<"$dev/class") == 0x03* ]] || continue
  case $(<"$dev/vendor") in
  0x1002) amd=1 ;;
  0x8086) intel=1 ;;
  0x10de)
    # nvidia-open supports Turing (0x1e00) and newer.
    if (($(<"$dev/device") >= 0x1e00)); then
      nvidia=1
    else
      echo "NVIDIA GPU is too old for nvidia-open-dkms; skipping its driver."
    fi
    ;;
  esac
done

((amd)) && PACKAGES+=(vulkan-radeon libva-mesa-driver libva-utils)
((intel)) && PACKAGES+=(vulkan-intel intel-media-driver libva-utils)

# Keep whichever NVIDIA kernel module is already installed (e.g. nvidia-open).
if ((nvidia)) && ! r2-d2-pkg-present NVIDIA-MODULE && ! pacman -Qq | grep -E '^nvidia-.*dkms$' >/dev/null; then
  PACKAGES+=(nvidia-open-dkms nvidia-utils)
fi

if ((${#PACKAGES[@]} > 0)); then
  r2-d2-pkg-add "${PACKAGES[@]}"
fi
