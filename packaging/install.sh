#!/bin/sh
# Installs the desktop entry + icon for the current user.
# The app itself stays where you extracted it; the .desktop file is
# patched to point at this directory's launcher.
set -e
DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)

APPS_DIR="$HOME/.local/share/applications"
ICON_DIR="$HOME/.local/share/icons/hicolor/512x512/apps"
mkdir -p "$APPS_DIR" "$ICON_DIR"

cp "$DIR/icon.png" "$ICON_DIR/screenbox-expressive.png"
sed "s|^Exec=.*|Exec=$DIR/screenbox-expressive %F|" \
    "$DIR/screenbox-expressive.desktop" > "$APPS_DIR/screenbox-expressive.desktop"

echo "Installed: $APPS_DIR/screenbox-expressive.desktop"
echo "Launcher:  $DIR/screenbox-expressive"
