#!/bin/bash

echo "Remove firmware packages this hardware does not need"

R2D2_PATH="${R2D2_PATH:-$HOME/.local/share/r2-d2}"
export PATH="$R2D2_PATH/bin:$PATH"
export LC_ALL=C

# Only prune the sets the linux-firmware meta package pulled in. Without
# linux-firmware-other this is the old single-package firmware: leave it.
if ! r2-d2-pkg-present linux-firmware linux-firmware-other; then
  exit 0
fi

# Something else depends on the meta package, so it has to stay.
pacman -Rp linux-firmware &>/dev/null || exit 0

firmware="$R2D2_PATH/install/config/hardware/firmware.sh"
wanted=$(bash "$firmware" --list) || exit 1
[[ -n $wanted ]] || exit 1

# Installs and marks the matching sets explicit before anything is removed.
bash "$firmware" || exit 1

remove=(linux-firmware)
for set in amd amdgpu radeon intel nvidia mediatek atheros broadcom realtek; do
  pkg="linux-firmware-$set"
  grep -qx "$pkg" <<<"$wanted" && continue
  # Keep sets the user installed by hand or another package requires.
  pacman -Qdq "$pkg" &>/dev/null || continue
  pacman -Rp linux-firmware "$pkg" &>/dev/null || continue
  remove+=("$pkg")
done

sudo pacman -R --noconfirm "${remove[@]}"
