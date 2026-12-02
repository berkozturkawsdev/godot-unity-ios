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
| Native iOS debug/release compilation | NOT RUN — requires macOS GitHub Actions |
| XCFramework packaging and installed GDIP detection | NOT RUN — requires compiled libraries |
| Unsigned iOS demo linking | NOT RUN — CI gate provided for both targets |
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

The first macOS CI run requires committing/pushing this new repository and
dispatching its workflow. No remote branch, tag or GitHub Release has been created
by this implementation session.
