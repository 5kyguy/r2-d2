#!/bin/bash

# Install CPU microcode matching the running processor.
# amd-ucode and intel-ucode drop /boot/*-ucode.img; Limine/mkinitcpio pick those
# up on the later limine-update (mkinitcpio hooks stay disabled until then).

if r2-d2-hw-cpu-amd; then
  r2-d2-pkg-add amd-ucode
elif r2-d2-hw-cpu-intel; then
  r2-d2-pkg-add intel-ucode
else
  echo "Unknown CPU vendor; skipping microcode package install."
fi
