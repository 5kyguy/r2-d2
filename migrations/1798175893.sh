#!/bin/bash

# Gate hardware-specific defaults on existing installs:
# matching CPU microcode, and the HP ZBook keyd Copilot remap.

echo "Apply CPU microcode and ZBook keyd gating"

R2D2_PATH="${R2D2_PATH:-$HOME/.local/share/r2-d2}"
export PATH="$R2D2_PATH/bin:$PATH"

bash "$R2D2_PATH/install/config/hardware/microcode.sh"

# Redeploy keyd so non-ZBook machines drop leftshift+leftmeta → Right Ctrl.
bash "$R2D2_PATH/install/config/keyd.sh"
