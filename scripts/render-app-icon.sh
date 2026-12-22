#!/bin/zsh
# Regenerate the icon from the same SwiftUI character that appears beside the notch.
# This exports assets only; it does not install or open the app.
set -euo pipefail
cd "$(dirname "$0")/.."

swift build -c release
BIN_DIR="$(swift build -c release --show-bin-path)"
ICON_STAGE="$(mktemp -d "${TMPDIR:-/tmp}/nido-icon.XXXXXX")"
trap 'rm -rf "$ICON_STAGE"' EXIT

"$BIN_DIR/NidoNotch" --app-icon "$ICON_STAGE"
iconutil -c icns "$ICON_STAGE/Nido.iconset" -o "$ICON_STAGE/Nido.icns"
mkdir -p Resources/Icon
cp "$ICON_STAGE/nido-1024.png" Resources/Icon/nido-1024.png
cp "$ICON_STAGE/nido-1024-fullbleed.png" Resources/Icon/nido-1024-fullbleed.png
cp "$ICON_STAGE/Nido.icns" Resources/Nido.icns
echo "Updated Resources/Icon and Resources/Nido.icns"
