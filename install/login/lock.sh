#!/bin/bash

# Write the Quickshell lock-screen PAM files. Fresh installs mark every
# migration as done, so this has to run from the installer. Idempotent:
# r2-d2-apply-lock rewrites the password file on every run.
r2-d2-apply-lock
