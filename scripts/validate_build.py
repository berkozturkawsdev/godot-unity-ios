#!/usr/bin/env python3
"""Validate the packaged native libraries; macOS tools must be on PATH."""
from pathlib import Path
import plistlib
import subprocess
import tempfile
import zipfile

ROOT = Path(__file__).resolve().parents[1]


def validate():
    with tempfile.TemporaryDirectory() as tmp:
        with zipfile.ZipFile(ROOT / "dist/godot-unity-ios.zip") as z:
            assert z.testzip() is None
            assert not any("UnityAds.xcframework/" in n for n in z.namelist())
            z.extractall(tmp)
        plugin = Path(tmp) / "ios/plugins/unity_ads"
        assert (plugin / "UnityAds.gdip").is_file()
        assert (plugin / "install_sdk.py").is_file()
        for target in ("debug", "release"):
            framework = plugin / f"GodotUnityAds.{target}.xcframework"
            libraries = plistlib.loads((framework / "Info.plist").read_bytes())["AvailableLibraries"]
            assert len(libraries) == 1
            lib = libraries[0]
            assert lib["SupportedArchitectures"] == ["arm64"]
            assert lib["SupportedPlatform"] == "ios"
            assert "SupportedPlatformVariant" not in lib
            archive = framework / lib["LibraryIdentifier"] / lib["LibraryPath"]
            assert archive.read_bytes().startswith(b"!<arch>\n")
            subprocess.run(["xcrun", "lipo", str(archive), "-verify_arch", "arm64"], check=True)
            symbols = subprocess.check_output(["xcrun", "nm", "-gU", str(archive)], text=True)
            assert "__Z14init_unity_adsv" in symbols and "__Z16deinit_unity_adsv" in symbols
    print("Debug/release XCFramework package validation passed")


if __name__ == "__main__":
    validate()
