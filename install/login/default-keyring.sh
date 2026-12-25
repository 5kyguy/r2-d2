#!/bin/bash

KEYRING_DIR="$HOME/.local/share/keyrings"
KEYRING_FILE="$KEYRING_DIR/Default_keyring.keyring"
WRONG_KEYRING="$KEYRING_DIR/Default_Keyring.keyring"
DEFAULT_FILE="$KEYRING_DIR/default"

mkdir -p "$KEYRING_DIR"

backup_keyring_file() {
  local src=$1 ts dest n=0
  ts=$(date +%s)
  dest="$src.bak.$ts"
  while [[ -e $dest ]]; do
    n=$((n + 1))
    dest="$src.bak.$ts.$n"
  done
  mv "$src" "$dest"
  echo "Backed up existing keyring to $dest"
}

# pam_gnome_keyring creates an encrypted login keyring with different casing;
# it cannot auto-unlock under SDDM autologin and breaks Chromium password stores.
# Keep any existing secrets by moving that file aside instead of deleting it.
if [[ -f $DEFAULT_FILE ]]; then
  default_keyring=$(tr -d '[:space:]' <"$DEFAULT_FILE")
else
  default_keyring=""
fi

if [[ -f $WRONG_KEYRING ]]; then
  # Same inode means a case-insensitive filesystem already has Default_keyring.
  if [[ -f $KEYRING_FILE ]] && [[ $WRONG_KEYRING -ef $KEYRING_FILE ]]; then
    :
  else
    backup_keyring_file "$WRONG_KEYRING"
  fi
fi

# If default still names another keyring file, leave that file in place.
if [[ -n $default_keyring ]] && [[ $default_keyring != "Default_keyring" ]] && [[ $default_keyring != "Default_Keyring" ]]; then
  other_keyring="$KEYRING_DIR/${default_keyring}.keyring"
  if [[ -f $other_keyring ]]; then
    echo "Leaving existing keyring in place: $other_keyring"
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

chmod 700 "$KEYRING_DIR"
chmod 644 "$DEFAULT_FILE"
