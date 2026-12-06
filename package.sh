#!/bin/sh
# Build the plugin zip: plugin.json + sidecar/ + SHA256SUMS
set -eu
cd "$(dirname "$0")"

OUT="dist"
NAME="community.reimsctl.linux"
VER=$(python3 -c "import json;print(json.load(open('plugin.json'))['version'])")
ZIP="$OUT/$NAME-$VER.zip"

rm -rf "$OUT" build
mkdir -p "$OUT" build

# stage exactly what ships
cp plugin.json build/
mkdir -p build/sidecar
cp sidecar/reims-ctl-driver build/sidecar/
chmod +x build/sidecar/reims-ctl-driver

# SHA256SUMS over the staged tree (forward-slash relative paths)
( cd build && find . -type f ! -name SHA256SUMS | sed 's|^\./||' | sort | \
  while read -r f; do printf '%s  %s\n' "$(sha256sum "$f" | cut -d' ' -f1)" "$f"; done > SHA256SUMS )

( cd build && zip -qr "../$ZIP" . )
echo "built $ZIP"
( cd "$OUT" && sha256sum "$(basename "$ZIP")" | tee "$(basename "$ZIP").sha256" )
