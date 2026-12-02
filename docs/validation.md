# Validation record — 2026-12-02

| Layer | Result |
| --- | --- |
| Repository and implementation | Created; independent review found C/C++ entry-point mismatch, corrected and regression-tested |
| Godot source pin | `14d19694e0c88a3f9e82d899a0400f27a24c176e`, verified from tag and checkout |
| Unity Ads download | 4.22.0, SHA-256 `2fa07953b2a35a041b80b581174425f06fb3cd91af8d1f50117717bf652e40ad` verified |
| Actual SDK header inspection | Typed initialization/load/show builders, delegates, privacy API and finish enum inspected |
| SDK linkage | ARM64 vendor binary is a fat-wrapped static ar archive; no dynamic embedding |
| Minimum OS | SDK plist/Swift interface: 13.0; Godot iOS compile flags: 14.0; plugin targets 14.0 |
| SDK privacy/resources | Vendor privacy manifest and both OM SDK JavaScript files present |
| Python installer tests | Checksum mismatch, path traversal and symlink rejection passed |
| Native state policy | C++17 test compiled for Windows with Zig and ran successfully |
| Registration entry-point linkage | Reproduced C-linkage failure against exporter declarations, fixed and passed C++ host link test |
| Godot manager tests | Passed with official Godot 4.6.1 Windows console executable |
| Windows demo | Headless editor import and runtime smoke test passed after correcting a method-name collision |
| Shell scripts | Bash syntax validation passed |
| GitHub Actions workflow | actionlint 1.7.12 passed |
| Native iOS debug/release compilation | PASSED on macos-26, Xcode 26.6 / iPhoneOS 26.5 SDK |
| XCFramework packaging | PASSED for both targets; ARM64 archives and C++ initialization/deinitialization symbols verified |
| Installed GDIP detection and unsigned iOS demo linking | PASSED for debug and release; generated plugin initialization and SDK framework references verified |
| SDK resources in linked apps | PASSED: both JavaScript files and UnityAdsPrivacy.bundle/PrivacyInfo.xcprivacy present |
| Physical iPhone initialization/load/show | NOT RUN — physical device required |
| App Store archive/privacy report | NOT RUN — game-specific signing and disclosures required |

## Required physical iPhone checks before a production release

Use your own iOS Game ID/ad units in test mode. For debug and release exports:

1. Launch and initialize only after the consent/ATT flow; verify SDK version.
2. Confirm rewarded and interstitial preloads and readiness signals.
3. Complete a rewarded ad: exactly one reward, then reload.
4. Skip/cancel a rewarded ad: zero reward, then reload.
5. Complete/skip an interstitial: closed signal and cooldown, then reload.
6. Repeated load/show taps and alternating formats must never overlap fullscreen ads.
7. Background during load/show, open an ad click-through, return to foreground:
   no synthetic completion, no crash, normal gameplay resumes.
8. Airplane mode, disconnect/reconnect, no fill and invalid IDs: failures/retries
   do not block gameplay or generate duplicate requests.
9. Expired loaded ads reload. App shutdown during in-flight SDK callbacks does not crash.
10. Verify both JavaScript resources, Unity privacy resource bundle and app/Godot
    manifest in the final archive. Review network IDs and App Store privacy report.
11. Copy the same binaries into a second 4.6.1 game with different runtime IDs;
    verify initialization and ads without recompiling.

CI does not substitute for these checks. No device results are claimed.

## Native build configuration audit

The first macOS run exposed the missing platform include directory. Verified
`godot/platform/ios/platform_config.h` and `platform_thread.h` in the pinned tree.
SConstruct now emits `-Igodot -Igodot/platform/ios -Isrc`, matching the platform
include convention in the official Godot iOS plugin SConstruct and the engine's
`platform/ios/detect.py`. The next run exposed `-fno-rtti`, incompatible with
`typeid` in `core/templates/paged_allocator.h`; removed it to match the engine's
default RTTI behavior. No Godot source modifications or error suppression.

Both targets use C++17/libc++, ARC, blocks/modules, ARM64/iphoneos, iOS 14.0,
`IOS_ENABLED`, `APPLE_EMBEDDED_ENABLED`, `UNIX_ENABLED`, `COREAUDIO_ENABLED`,
`THREADS_ENABLED` and `NDEBUG`. Only debug defines `DEBUG_ENABLED`; neither is a
developer build (`DEV_ENABLED`). Historical plugin flags such as
`DEBUG_MEMORY_ALLOC` are not copied from older engine configurations: the pinned
4.6.1 SConstruct is the authority for template definitions.

Godot SCons generates these headers for each corresponding template target;
the build checks each is nonempty before compiling:

- `core/disabled_classes.gen.h`
- `core/version_generated.gen.h`
- `core/object/gdvirtual.gen.inc`
- `core/extension/gdextension_interface.gen.h`

`tests/test_build_config.py` exercises both target configurations without Xcode
and guards the platform include paths, ABI definitions, ARC/modules and RTTI.
Unity Ads remains 4.22.0; the runner remains macos-26.

Both static-library output names now explicitly end in `.a`, and the package
validator places the archive before `lipo -verify_arch arm64` as required by the
tool's command syntax. Native build and XCFramework validation passed in
[Actions run 46870376673](https://github.com/berkozturkawsdev/godot-unity-ios/actions/runs/46870376673).
The same build job passed both unsigned iOS application links and resource checks.
The ZIP is available as its `godot-unity-ios` artifact; it has also been downloaded
locally to `dist/godot-unity-ios.zip` and its outer artifact SHA-256 and inner
ARM64 archive metadata verified. No compiled binaries are committed.

The demo now explicitly enables ETC2/ASTC texture import and supplies an application
icon, both required by the pinned iOS exporter. Native artifacts upload immediately
after validation; later integration failures still fail the workflow and release gate.
