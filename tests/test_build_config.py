"""Inspect SConstruct without requiring xcrun on the Windows development host."""
from pathlib import Path
import runpy
import sys
import types
import unittest
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]


class BuildConfigTests(unittest.TestCase):
    def configuration(self, target):
        class Environment:
            def __init__(self, **kwargs):
                self.values = kwargs

            def Append(self, **kwargs):
                for key, values in kwargs.items():
                    self.values.setdefault(key, []).extend(values)

            def StaticObject(self, **kwargs):
                return kwargs["target"]

            def StaticLibrary(self, *args):
                self.values["library"] = args[0]
                return args

        env = Environment()
        script = types.ModuleType("SCons.Script")
        script.ARGUMENTS = {"target": target}
        script.Environment = lambda **kwargs: env
        script.Default = lambda library: None
        script.Glob = lambda pattern: sorted(ROOT.glob(pattern))
        script.Exit = lambda message: self.fail(message)
        with patch.dict(sys.modules, {"SCons": types.ModuleType("SCons"), "SCons.Script": script}), \
                patch("subprocess.check_output", return_value="/mock/xcode\n"):
            runpy.run_path(str(ROOT / "SConstruct"))
        return env.values

    def test_ios_platform_include_and_export_template_definitions(self):
        for target in ("debug", "release"):
            with self.subTest(target=target):
                config = self.configuration(target)
                self.assertEqual(config["library"], f"bin/GodotUnityAds.{target}.a")
                self.assertEqual(config["CPPPATH"], ["godot", "godot/platform/ios", "src"])
                self.assertTrue((ROOT / "godot/platform/ios/platform_config.h").is_file())
                definitions = config["CPPDEFINES"]
                for definition in ("IOS_ENABLED", "APPLE_EMBEDDED_ENABLED", "UNIX_ENABLED", "THREADS_ENABLED", "NDEBUG"):
                    self.assertIn(definition, definitions)
                self.assertEqual("DEBUG_ENABLED" in definitions, target == "debug")
                self.assertNotIn("DEV_ENABLED", definitions)
                self.assertNotIn("DEBUG_MEMORY_ALLOC", definitions)
                self.assertNotIn("-fno-rtti", config["CCFLAGS"])
                for flag in ("-fobjc-arc", "-fblocks", "-fmodules", "-fcxx-modules", "-miphoneos-version-min=14.0"):
                    self.assertIn(flag, config["CCFLAGS"])


if __name__ == "__main__":
    unittest.main()
