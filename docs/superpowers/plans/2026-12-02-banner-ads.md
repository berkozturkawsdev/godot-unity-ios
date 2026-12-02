# Banner ads implementation plan

Goal: expose one 320x50 banner through the native singleton and AdsManager.
Architecture: use the pinned SDK banner view, independent of fullscreen state; center in the window safe area at top/bottom. Hide retains; destroy invalidates outstanding callbacks. No automatic showing or game viewport resizing.

- Add manager regression coverage for optional preload, readiness, show/hide/destroy, retry cancellation and fullscreen independence.
- Add native load/show/hide/destroy/query methods and banner signals, main-queue lifecycle and stale callback guards.
- Wire AdsManager, demo controls and README; run Python and headless Godot checks.
- Native compilation and device layout require macOS/iPhone validation.
