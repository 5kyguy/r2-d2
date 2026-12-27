#!/bin/bash

echo "Remove the den-den-mushi settings menu entry left over from v0.2.0"

# v0.2.0 shipped a .desktop entry that opened a settings page inside the GTK
# notification panel. Later releases dropped that page. A current entry opens
# the history panel instead, so only the old Exec is removed. The leftover
# SVG goes either way.

desktop="$HOME/.local/share/applications/den-den-mushi.desktop"
if [[ -f $desktop ]] && grep -q 'den-den-mushi settings' "$desktop"; then
  rm -f "$desktop"
fi
rm -f "$HOME/.local/share/icons/hicolor/scalable/apps/den-den-mushi.svg"
update-desktop-database "$HOME/.local/share/applications" 2>/dev/null || true
echo "  removed"
