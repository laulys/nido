#!/bin/zsh
# Builds Nido.app into ./build.
#   scripts/build-app.sh            build only
#   scripts/build-app.sh --open     build and open from ./build
#   scripts/build-app.sh --install  build, copy to ~/Applications and open from there
set -euo pipefail
cd "$(dirname "$0")/.."

swift build -c release
BIN_DIR="$(swift build -c release --show-bin-path)"

# Assemble and sign outside ~/Documents: iCloud sync adds Finder attributes there,
# and codesign refuses a bundle that has them.
STAGE="$HOME/Library/Caches/NidoBuild"
APP="$STAGE/Nido.app"
mkdir -p "$STAGE"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources/Fonts"
cp "$BIN_DIR/NidoNotch" "$APP/Contents/MacOS/NidoNotch"
cp "$BIN_DIR/nido-mcp" "$APP/Contents/MacOS/nido-mcp"
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp Resources/Fonts/* "$APP/Contents/Resources/Fonts/"
cp Resources/Nido.icns "$APP/Contents/Resources/Nido.icns"

# Extended attributes (Finder info, quarantine) break codesign; clear them first.
xattr -cr "$APP"

# Ad-hoc signature so macOS can run it locally. The designated requirement is the bundle id,
# not the build's hash, so macOS keeps the microphone, calendar and other permissions
# across rebuilds instead of asking again every time.
codesign --force --sign - --identifier app.nido.mcp \
  --requirements '=designated => identifier "app.nido.mcp"' "$APP/Contents/MacOS/nido-mcp"
codesign --force --sign - --identifier app.nido.notch \
  --requirements '=designated => identifier "app.nido.notch"' "$APP"
echo "Built $APP"
mkdir -p build && rm -rf build/Nido.app && ditto --noextattr --noqtn "$APP" build/Nido.app
# File Provider may attach Finder metadata as soon as the bundle reaches Documents.
# Clean only this generated copy, then verify the exact artifact offered for review.
xattr -cr build/Nido.app
codesign --verify --deep --strict build/Nido.app

case "${1:-}" in
  --open)
    pkill -x NidoNotch 2>/dev/null || true
    sleep 0.5
    open "$APP"
    ;;
  --install)
    pkill -x NidoNotch 2>/dev/null || true
    mkdir -p "$HOME/Applications"
    rm -rf "$HOME/Applications/Nido.app"
    ditto --noextattr --noqtn "$APP" "$HOME/Applications/Nido.app"
    sleep 0.5
    open "$HOME/Applications/Nido.app"
    echo "Installed in ~/Applications/Nido.app"
    echo "MCP server: $HOME/Applications/Nido.app/Contents/MacOS/nido-mcp"
    ;;
esac
