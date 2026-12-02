import hashlib
import importlib.util
import tempfile
import unittest
import zipfile
from pathlib import Path

spec = importlib.util.spec_from_file_location("installer", Path(__file__).parents[1] / "scripts/install_sdk.py")
installer = importlib.util.module_from_spec(spec)
spec.loader.exec_module(installer)


class InstallerTests(unittest.TestCase):
    def test_checksum_and_zip_traversal(self):
        with tempfile.TemporaryDirectory() as tmp:
            archive = Path(tmp) / "sdk.zip"
            with zipfile.ZipFile(archive, "w") as z:
                z.writestr("../escape", "unsafe")
            digest = hashlib.sha256(archive.read_bytes()).hexdigest()
            self.assertTrue(installer.verify(archive, digest))
            self.assertFalse(installer.verify(archive, "0" * 64))
            with self.assertRaises(ValueError):
                installer.extract(archive, Path(tmp) / "out")
            self.assertFalse((Path(tmp).parent / "escape").exists())

    def test_rejects_symlinks(self):
        with tempfile.TemporaryDirectory() as tmp:
            archive = Path(tmp) / "sdk.zip"
            with zipfile.ZipFile(archive, "w") as z:
                info = zipfile.ZipInfo("link")
                info.external_attr = 0o120777 << 16
                z.writestr(info, "outside")
            with self.assertRaises(ValueError):
                installer.extract(archive, Path(tmp) / "out")


if __name__ == "__main__":
    unittest.main()
