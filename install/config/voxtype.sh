#!/bin/bash

# Voxtype is optional from Install > Dictation. If it is already installed,
# download small.en and start the user service. A failed or slow model
# download must not abort the install — r2-d2-update-sync-pkgs retries
# provisioning on the next update.
r2-d2-voxtype-setup || true
