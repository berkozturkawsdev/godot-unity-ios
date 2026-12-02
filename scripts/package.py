#!/usr/bin/env python3
"""Package compiled plugin only; users fetch the vendor dependency separately."""
from pathlib import Path
import shutil
import subprocess
import tempfile
import zipfile

ROOT = Path(__file__).resolve().parents[1]


def package():
    output = ROOT / "dist"
    output.mkdir(exist_ok=True)
    with tempfile.TemporaryDirectory(dir=output) as tmp:
        stage = Path(tmp)
        plugin = stage / "ios/plugins/unity_ads"
        plugin.mkdir(parents=True)
        for target in ("debug", "release"):
            archive = ROOT / f"bin/libGodotUnityAds.{target}.a"
            if not archive.is_file():
                raise FileNotFoundError(f"Build {archive.name} first")
            subprocess.run(["xcodebuild", "-create-xcframework", "-library", str(archive),
                            "-output", str(plugin / f"GodotUnityAds.{target}.xcframework")], check=True)
        shutil.copy2(ROOT / "plugin/UnityAds.gdip", plugin)
        shutil.copy2(ROOT / "scripts/install_sdk.py", plugin)
        shutil.copy2(ROOT / "LICENSE", plugin / "GodotUnityAds-LICENSE.txt")
        (plugin / "INSTALL.txt").write_text(
            "Run from your Godot project root (Python 3.10+):\n"
            "python ios/plugins/unity_ads/install_sdk.py --destination ios/plugins/unity_ads\n"
            "This fetches Unity Ads 4.22.0 directly from Unity.\n", encoding="utf-8")
        shutil.copy2(ROOT / "README.md", plugin / "README.md")
        with zipfile.ZipFile(output / "godot-unity-ios.zip", "w", zipfile.ZIP_DEFLATED) as z:
            for path in sorted(stage.rglob("*")):
                if path.is_file():
                    z.write(path, path.relative_to(stage).as_posix())
    print(output / "godot-unity-ios.zip")


if __name__ == "__main__":
    package()
