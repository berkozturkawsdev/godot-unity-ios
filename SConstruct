import os
import subprocess
from SCons.Script import ARGUMENTS, Default, Environment, Exit, Glob

target = ARGUMENTS.get("target", "debug")
if target not in ("debug", "release"):
    Exit("target must be debug or release")
sdk = subprocess.check_output(["xcrun", "--sdk", "iphoneos", "--show-sdk-path"], text=True).strip()
clang = subprocess.check_output(["xcrun", "--find", "clang++"], text=True).strip()
ar = subprocess.check_output(["xcrun", "--find", "ar"], text=True).strip()
env = Environment(ENV=os.environ, CXX=clang, AR=ar, RANLIB="ranlib")
env.Append(CPPPATH=["godot", "godot/platform/ios", "src"])
env.Append(CPPDEFINES=["IOS_ENABLED", "APPLE_EMBEDDED_ENABLED", "UNIX_ENABLED", "COREAUDIO_ENABLED", "THREADS_ENABLED", "NDEBUG"])
if target == "debug":
    env.Append(CPPDEFINES=["DEBUG_ENABLED"])
env.Append(CCFLAGS=["-arch", "arm64", "-isysroot", sdk, "-miphoneos-version-min=14.0",
                    "-fblocks", "-fvisibility=hidden", "-fno-exceptions", "-fno-rtti",
                    "-Wall", "-Werror=return-type", "-Werror=deprecated-declarations",
                    "-O0" if target == "debug" else "-O2"])
env.Append(CXXFLAGS=["-std=gnu++17", "-stdlib=libc++"])
env.Append(CCFLAGS=["-fobjc-arc", "-fmodules", "-fcxx-modules"])
env.Append(CCFLAGS=["-Fthirdparty/UnityAds.xcframework/ios-arm64"])
sources = Glob("src/*.cpp") + Glob("src/*.mm")
objects = [env.StaticObject(target=f"build/{target}/{os.path.basename(str(source))}.o", source=source) for source in sources]
Default(env.StaticLibrary(f"bin/GodotUnityAds.{target}", objects))
