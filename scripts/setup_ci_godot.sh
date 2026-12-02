#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT/thirdparty"
base=https://github.com/godotengine/godot-builds/releases/download/4.6.1-stable
curl --fail --location --retry 3 "$base/Godot_v4.6.1-stable_macos.universal.zip" -o godot-macos.zip
echo 'f43613ad72ab1cc9ef14383545f4de344844451a5c9c5f4ea4a923f1f34f91e4  godot-macos.zip' | shasum -a 256 -c -
unzip -q -o godot-macos.zip
curl --fail --location --retry 3 "$base/Godot_v4.6.1-stable_export_templates.tpz" -o templates.tpz
echo 'e6d372afd4fdfaae9571eb5e3568afcd96ce6db9a569244034154faf0ac69875  templates.tpz' | shasum -a 256 -c -
unzip -q -o templates.tpz
mkdir -p "$HOME/Library/Application Support/Godot/export_templates/4.6.1.stable"
cp templates/ios.zip "$HOME/Library/Application Support/Godot/export_templates/4.6.1.stable/ios.zip"
echo "$ROOT/thirdparty/Godot.app/Contents/MacOS" >> "$GITHUB_PATH"
