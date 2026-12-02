#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
unzip -q -o dist/godot-unity-ios.zip -d demo
python3 demo/ios/plugins/unity_ads/install_sdk.py --destination demo/ios/plugins/unity_ads
Godot --headless --path demo --editor --quit
for target in debug release; do
  mkdir -p "build/export-$target"
  Godot --headless --path demo "--export-$target" iOS "$ROOT/build/export-$target/UnityAdsDemo.zip"
  project="$ROOT/build/export-$target/UnityAdsDemo.xcodeproj"
  [[ -d "$project" ]] || { echo "Godot did not generate $project" >&2; exit 1; }
  grep -q init_unity_ads "build/export-$target/UnityAdsDemo/dummy.cpp"
  grep -q UnityAds.xcframework "$project/project.pbxproj"
  xcodebuild -project "$project" -scheme UnityAdsDemo -configuration "$( [[ "$target" == debug ]] && echo Debug || echo Release )" \
    -sdk iphoneos -destination 'generic/platform=iOS' -derivedDataPath "$ROOT/build/derived-$target" \
    CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY= DEVELOPMENT_TEAM= \
    IPHONEOS_DEPLOYMENT_TARGET=14.0 build
  app="$ROOT/build/derived-$target/Build/Products/$( [[ "$target" == debug ]] && echo Debug || echo Release )-iphoneos/UnityAdsDemo.app"
  test -f "$app/UnityAdsDemo"
  test -f "$app/omsdk-v1.js"
  test -f "$app/omid-session-client-v1.js"
  test -f "$app/UnityAdsPrivacy.bundle/PrivacyInfo.xcprivacy"
done
