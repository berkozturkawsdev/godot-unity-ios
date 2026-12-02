#!/usr/bin/env python3
"""Download the pinned vendor SDK without a package manager (Python 3.10+)."""
import argparse
import hashlib
import os
import plistlib
from pathlib import Path
import shutil
import stat
import tempfile
import urllib.request
import zipfile

VERSION = "4.22.0"
SHA256 = "2fa07953b2a35a041b80b581174425f06fb3cd91af8d1f50117717bf652e40ad"
URL = f"https://github.com/Unity-Technologies/unity-ads-ios/releases/download/{VERSION}/UnityAds.zip"


def verify(path, digest=SHA256):
    return path.is_file() and hashlib.sha256(path.read_bytes()).hexdigest() == digest


def extract(archive, destination):
    destination = destination.resolve()
    with zipfile.ZipFile(archive) as z:
        for info in z.infolist():
            target = (destination / info.filename).resolve()
            if not target.is_relative_to(destination) or "\\" in info.filename:
                raise ValueError(f"Unsafe SDK ZIP entry: {info.filename}")
            if stat.S_ISLNK(info.external_attr >> 16):
                raise ValueError(f"Unexpected SDK symlink: {info.filename}")
        z.extractall(destination)


def install(destination):
    destination.mkdir(parents=True, exist_ok=True)
    archive = destination / f"UnityAds-{VERSION}.zip"
    if not verify(archive):
        partial = archive.with_suffix(".part")
        try:
            with urllib.request.urlopen(URL, timeout=120) as source, partial.open("wb") as out:
                shutil.copyfileobj(source, out)
            if not verify(partial):
                raise ValueError("Unity Ads SDK SHA-256 mismatch")
            os.replace(partial, archive)
        finally:
            partial.unlink(missing_ok=True)
    # Re-extract the verified archive: an existing extracted tree is not trusted.
    with tempfile.TemporaryDirectory(dir=destination) as tmp:
        unpacked = Path(tmp)
        extract(archive, unpacked)
        framework = unpacked / "UnityAds.xcframework"
        if not (framework / "Info.plist").is_file() or not (unpacked / "LICENSE").is_file():
            raise ValueError("Unity Ads archive missing XCFramework or license")
        target = destination / "UnityAds.xcframework"
        if target.exists():
            shutil.rmtree(target)
        shutil.move(str(framework), target)
        shutil.copy2(unpacked / "LICENSE", destination / "UnityAds-LICENSE.txt")
        resources = target / "ios-arm64/UnityAds.framework"
        for name in ("omsdk-v1.js", "omid-session-client-v1.js"):
            shutil.copy2(resources / name, destination / name)
        privacy = destination / "UnityAdsPrivacy.bundle"
        privacy.mkdir(exist_ok=True)
        shutil.copy2(resources / "PrivacyInfo.xcprivacy", privacy)
        (privacy / "Info.plist").write_bytes(plistlib.dumps({
            "CFBundleIdentifier": "org.godotengine.unityads.privacy",
            "CFBundleName": "UnityAdsPrivacy", "CFBundlePackageType": "BNDL",
            "CFBundleVersion": "1", "CFBundleShortVersionString": VERSION,
        }))
    print(f"Unity Ads {VERSION} verified and installed in {destination}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--destination", type=Path, default=Path(__file__).resolve().parents[1] / "thirdparty")
    args = parser.parse_args()
    try:
        install(args.destination.resolve())
    except (OSError, ValueError, zipfile.BadZipFile) as error:
        parser.exit(1, f"SDK installation failed: {error}\n")
