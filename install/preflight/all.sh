#!/bin/bash

# Guard checks must run on the terminal (not via run_logged) so prompts are visible.
source $R2D2_INSTALL/preflight/guard.sh
# Identity prompts must also run on the real terminal, before begin.sh starts
# the live install monitor. gum is already ensured by presentation.sh.
source $R2D2_INSTALL/preflight/identification.sh
source $R2D2_INSTALL/preflight/begin.sh
run_logged $R2D2_INSTALL/preflight/pacman.sh
run_logged $R2D2_INSTALL/preflight/migrations.sh
run_logged $R2D2_INSTALL/preflight/first-run-mode.sh
run_logged $R2D2_INSTALL/preflight/disable-mkinitcpio.sh
