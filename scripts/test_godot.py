#!/usr/bin/env python3
"""Run editor/import, manager tests and demo smoke; reject Godot script errors."""
import argparse
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parents[1]


def check(executable, args):
    result = subprocess.run([executable, "--headless", "--path", str(ROOT / "demo"), *args],
                            text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=90)
    print(result.stdout, end="")
    if result.returncode or "SCRIPT ERROR:" in result.stdout or "ERROR:" in result.stdout:
        raise RuntimeError(f"Godot validation failed: {args}")
    if "--script" in args and "AdsManager tests passed" not in result.stdout:
        raise RuntimeError("Manager test did not finish")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("executable", nargs="?", default="Godot")
    args = parser.parse_args()
    check(args.executable, ["--editor", "--quit"])
    check(args.executable, ["--script", "res://tests/test_ads_manager.gd", "--quit-after", "300"])
    check(args.executable, ["--quit-after", "5"])
