#!/bin/bash

# Reuse the preflight helper so keyring setup uses the same LUKS check as guard.sh.
if ! declare -F root_is_encrypted >/dev/null 2>&1; then
  R2D2_GUARD_HELPERS_ONLY=1 source "$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/preflight/guard.sh"
  unset R2D2_GUARD_HELPERS_ONLY
fi

if ! root_is_encrypted; then
  echo "Root is not LUKS-encrypted; keeping the existing login keyring untouched."
  exit 0
fi

KEYRING_DIR="$HOME/.local/share/keyrings"
KEYRING_FILE="$KEYRING_DIR/Default_keyring.keyring"
WRONG_KEYRING="$KEYRING_DIR/Default_Keyring.keyring"
DEFAULT_FILE="$KEYRING_DIR/default"

mkdir -p "$KEYRING_DIR"
chmod 700 "$KEYRING_DIR"

backup_keyring_file() {
  local src=$1 ts dest n=0
  ts=$(date +%s)
  dest="$src.bak.$ts"
  while [[ -e $dest || -L $dest ]]; do
    n=$((n + 1))
    dest="$src.bak.$ts.$n"
  done
  mv "$src" "$dest"
  BACKUP_PATH=$dest
}

# pam_gnome_keyring creates an encrypted login keyring with different casing;
# it cannot auto-unlock under SDDM autologin and breaks Chromium password stores.
# Keep any existing secrets by moving that file aside instead of deleting it.
if [[ -f $DEFAULT_FILE ]]; then
  default_keyring=$(tr -d '[:space:]' <"$DEFAULT_FILE")
else
  default_keyring=""
fi

BACKUP_PATH=""
if [[ -f $WRONG_KEYRING ]]; then
  # Same inode means a case-insensitive filesystem already has Default_keyring.
  if [[ -f $KEYRING_FILE ]] && [[ $WRONG_KEYRING -ef $KEYRING_FILE ]]; then
    :
  else
    backup_keyring_file "$WRONG_KEYRING"
  fi
fi

# Keep an existing custom default keyring active instead of switching away from it.
if [[ -n $default_keyring ]] && [[ $default_keyring != "Default_keyring" ]] && [[ $default_keyring != "Default_Keyring" ]]; then
  other_keyring="$KEYRING_DIR/${default_keyring}.keyring"
  if [[ -f $other_keyring ]]; then
    if [[ -n $BACKUP_PATH ]]; then
      echo "Backed up existing keyring to $BACKUP_PATH; keeping custom default keyring $default_keyring."
    else
      echo "Keeping custom default keyring $default_keyring at $other_keyring."
    fi
    exit 0
  fi
fi

if [[ ! -f $KEYRING_FILE ]]; then
  cat <<EOF >"$KEYRING_FILE"
[keyring]
display-name=Default keyring
ctime=$(date +%s)
mtime=0
lock-on-idle=false
lock-after=false
EOF
  chmod 600 "$KEYRING_FILE"
fi

printf 'Default_keyring\n' >"$DEFAULT_FILE"
chmod 644 "$DEFAULT_FILE"

if [[ -n $BACKUP_PATH ]]; then
  echo "Backed up existing keyring to $BACKUP_PATH; switched default keyring to Default_keyring."
fi
