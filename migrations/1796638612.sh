#!/bin/bash

echo "Remove the den-den-mushi settings menu entry left over from v0.2.0"

# v0.2.0 shipped a .desktop entry that opened a settings page inside the GTK
# notification panel. The settings GUI is the shell panel now
# (r2-d2.den-den-mushi) and later releases drop the page, but den-den-mushi's
# own installer wrote the entry, so nothing in this repo prunes it: left
# alone it goes on opening the old page. Take it and its icon out.

rm -f "$HOME/.local/share/applications/den-den-mushi.desktop" \
  "$HOME/.local/share/icons/hicolor/scalable/apps/den-den-mushi.svg"
update-desktop-database "$HOME/.local/share/applications" 2>/dev/null || true
echo "  removed"
