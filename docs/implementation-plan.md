# Godot Unity Ads iOS implementation plan

Goal: implement the supplied development task in this empty repository.
Architecture: Godot 4.6.1 native singleton, Objective-C++ ARC bridge to the
Unity Ads 4.22.0 typed APIs, all SDK state serialized on the main queue.
Tech: C++17, Objective-C++, SCons, GDScript, Python standard library, Actions.
Specification: user's attached Development Task, approved for direct execution.

## Scope and constraints
Create native registration/API/signals, SDK installer, SCons/build/package scripts,
GDIP, CI workflow, reusable manager, editor-safe demo, tests and documentation.
No existing callers or user data. No game identifiers in native code. ARM64 device
debug/release; Godot exact tag. SDK privacy decisions before initialization.
No Unity engine, mediation, banners or signing. SDK downloaded separately because
standalone redistribution permission has not been established.

## Tasks and verification
1. Pin Godot gitlink and SDK version/checksum. Inspect SDK headers and engine
   exporter, generate engine headers with the official build. Validate downloads,
   reject checksum mismatch and unsafe zip paths; test installer using local zips.
2. Test a C++ ad-state policy: duplicate load/show, global fullscreen exclusion,
   stale callbacks, skipped completion and exactly-once reward. Implement policy
   and bridge. Bind every requested method/signal and privacy configuration.
3. Compile both native targets in macOS Actions. Package XCFrameworks with GDIP;
   validate archives, symbols, resources and extracted install layout.
4. Test manager with a fake singleton: editor fallback, privacy gate, preloading,
   cooldown, retries and completion. Implement manager and interactive demo.
5. Document installation/export/privacy/release procedures and provenance.
   Run available local tests and parser checks. Record compiled/linked/device
   results separately; never infer device success from compilation.

## Review focus
Callbacks after teardown; duplicate completion/reward; background presentation;
expired ad reload; contradictory privacy signals. Native callback identity and
state tests cover the first two, bridge guards the next two, privacy API accepts
one applicable consent framework. Device behavior still requires an iPhone.

## Execution record
2026-12-02: user approved direct execution and routine implementation choices.
Empty unborn repository: work in place; no existing branch contents to isolate.
SDK zip SHA-256 verified against release metadata. Binary is fat-wrapped static ar,
not a dynamic dylib. Device framework MinimumOSVersion=13.0. Typed APIs inspected.
Local implementation and independent review completed. Review found the exporter
uses C++ linkage for entry points; a host link test reproduced the failure and
passed after correction. Native state tests, registration link, installer tests,
Godot 4.6.1 manager tests and demo smoke, Bash syntax and actionlint passed.
Remaining gates: first macOS CI native build/package/export/link, then iPhone tests.
