#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
[[ "$(uname -s)" == Darwin ]] || { echo 'Native iOS builds require macOS/Xcode' >&2; exit 1; }
[[ "$(git -C godot rev-parse HEAD)" == 14d19694e0c88a3f9e82d899a0400f27a24c176e ]] || {
  echo 'Godot submodule must be 4.6.1-stable' >&2; exit 1;
}
bash scripts/download_sdk.sh
headers=(core/disabled_classes.gen.h core/version_generated.gen.h core/object/gdvirtual.gen.inc
  core/extension/gdextension_interface.gen.h)
for target in debug release; do
  scons -C godot platform=ios arch=arm64 target="template_$target" "${headers[@]}"
  for header in "${headers[@]}"; do
    [[ -s "godot/$header" ]] || { echo "Missing generated Godot header: $header" >&2; exit 1; }
  done
  scons target="$target" -j "$(sysctl -n hw.logicalcpu)"
done
