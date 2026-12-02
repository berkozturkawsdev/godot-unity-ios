# Unity Ads for Godot iOS

Native `UnityAds` singleton for **Godot 4.6.1-stable**, ARM64 iOS devices,
using **Unity Ads 4.22.0** directly. No Unity Editor or mediation SDK is required.
Game IDs and ad unit IDs are supplied at runtime; one compiled plugin serves
multiple games. Minimum deployment target: **iOS 14.0**, matching Godot 4.6.1
(the selected Unity SDK itself declares iOS 13.0).

**Validation status:** ARM64 debug and release native compilation and XCFramework
package validation have passed on GitHub Actions. Both unsigned iOS demo targets
also link successfully, with SDK resources verified; physical iPhone tests have not run. See
[validation results](docs/validation.md). This is not yet a device-validated release.

## Setup and Windows development

```powershell
git clone --recurse-submodules https://github.com/berkozturkawsdev/godot-unity-ios.git
cd godot-unity-ios
git submodule update --init --recursive
```

The Godot gitlink is pinned to commit
`14d19694e0c88a3f9e82d899a0400f27a24c176e` (`4.6.1-stable`). Open
`demo/project.godot` with Godot 4.6.1 on Windows. The demo safely reports that
the native singleton is unavailable; its buttons never block gameplay.
Native iOS code is built on GitHub's macOS runner, not on Windows.

Source layout: `src/` owns native SDK state and registration; `plugin/` supplies
the GDIP; `scripts/` downloads/builds/packages/validates; `demo/scripts/AdsManager.gd`
is the reusable autoload. `godot/` is engine source, not godot-cpp or GDExtension.

## Build with GitHub Actions

Push the repository to GitHub, then choose **Actions → Build iOS plugin → Run
workflow** on the default branch. The workflow uses `macos-26` and:

1. Checks out submodules and verifies the exact Godot commit.
2. Reports Xcode, iOS SDK and Swift versions; installs pinned SCons 4.8.1.
3. Tests the downloader and fullscreen/reward state policy.
4. Downloads and checksums Unity Ads, generates headers using Godot's SCons
   targets, and compiles ARM64 debug/release static libraries.
5. Creates both XCFrameworks, checks their architecture/archive/symbols, and ZIPs
   the plugin without redistributing the Unity SDK.
6. Runs manager tests with the pinned Godot editor, exports both demo targets,
   and builds each Xcode project with code signing disabled. It verifies SDK
   JavaScript resources and privacy manifest exist in the resulting app.
7. Uploads the `godot-unity-ios` artifact. Version tags (`v*`) publish a GitHub
   Release only after all build/link checks pass.

No Apple certificate, provisioning profile or real team ID is needed for this
unsigned validation. The demo preset's `CIUNSIGNED` team ID is a nonempty export
placeholder, overridden during Xcode's unsigned build. Set your real team ID for
device or App Store exports. A successful CI build does not test SDK network or
device behavior. Artifacts are ZIPs inside GitHub's artifact download ZIP.

On macOS the equivalent commands are:

```sh
python3 -m pip install scons==4.8.1
bash scripts/build.sh
bash scripts/package.sh
python3 scripts/validate_build.py
```

## Install in a game

Extract `godot-unity-ios.zip` into your Godot project root:

```text
ios/plugins/unity_ads/
  UnityAds.gdip
  GodotUnityAds.debug.xcframework/
  GodotUnityAds.release.xcframework/
  install_sdk.py
  INSTALL.txt
```

Install the vendor dependency once, using Python 3.10 or newer:

```powershell
python ios/plugins/unity_ads/install_sdk.py --destination ios/plugins/unity_ads
```

This adds `UnityAds.xcframework`, both SDK JavaScript resources,
`UnityAdsPrivacy.bundle`, and Unity's license. The verified download is cached;
subsequent runs re-extract the verified archive without downloading again.
The checksum is pinned in the installer, not fetched as “latest.” The repository
and release ZIP exclude vendor binaries/resources: Unity's SDK license refers
to Unity's Terms of Service and does not establish a separate unrestricted
redistribution grant. Each developer obtains it directly from Unity.

Install the **Godot 4.6.1 export templates**. Add an iOS export preset and enable
**Plugins → UnityAds**. Godot discovers the GDIP under `res://ios/plugins/`.
Do not enable it as an editor addon. Both debug and release XCFrameworks must
remain alongside the GDIP: its virtual binary name `GodotUnityAds.xcframework`
selects `GodotUnityAds.debug.xcframework` or `.release.xcframework` automatically.

Set a unique bundle identifier, real Apple team, orientations and minimum iOS
version 14.0 or newer for your actual game. Export an Xcode project, open it on
a Mac, select your signing team and run on a physical iPhone. The plugin only
contains device ARM64; **iOS Simulator is not supported** by this build.

The SDK is a static framework, so the GDIP **links** it and does not embed it.
The plugin itself uses Foundation/UIKit. SDK system dependencies are recorded
in its archive's autolink directives; the exported Godot template includes a
Swift source file and therefore supports Swift linking/runtime handling.
`-ObjC` retains Objective-C categories from static archives. The installer copies
SDK JavaScript as app resources and the unmodified SDK privacy manifest into a
dedicated resource bundle so it does not overwrite Godot's own app manifest.

## Unity dashboard and IDs

Create/select your project in Unity's Monetization dashboard and enable iOS
monetization. Copy the **iOS Game ID**, create separate rewarded, interstitial and banner
ad units, and copy their exact case-sensitive IDs. Match the dashboard format to
the API you call. Do not use Android IDs. Configure store details, age designation,
ad filters and your developer website. Start with test mode enabled.

## AdsManager autoload

Copy `demo/scripts/AdsManager.gd` into your game and add it under **Project Settings
→ Globals → Autoload** as `AdsManager`. Supply IDs and privacy decisions before
calling `initialize()`, for example after your consent flow:

```gdscript
func start_ads(game_id: String, rewarded_id: String, interstitial_id: String,
        consent_granted: bool) -> void:
    AdsManager.game_id = game_id
    AdsManager.rewarded_ad_unit_id = rewarded_id
    AdsManager.interstitial_ad_unit_id = interstitial_id
    AdsManager.test_mode = true
    AdsManager.privacy_settings = {
        "consent_framework": "opt_in",
        "user_consent": consent_granted,
        "non_behavioral": false,
    }
    AdsManager.reward_completed.connect(_grant_reward)
    AdsManager.initialize()

func _grant_reward() -> void:
    # Update your game's reward data here, once per confirmed completion.
    pass

func on_reward_button_pressed() -> void:
    if not AdsManager.show_rewarded():
        # Offer normal gameplay or explain that the optional reward is unavailable.
        return

func between_levels() -> void:
    AdsManager.show_interstitial() # Returns false if unavailable or in cooldown.
    # Continue gameplay independently of ad availability.
```

`initialize()` returns whether an initialization request was accepted, not whether
the network initialization finished. Listen to `initialized` and
`initialization_failed(message)`. Missing native support returns false safely.
Ads preload after initialization, reload after completion/skips/closure, and retry
failed loads at 2, 4, 8…60 seconds (configurable `retry_base_seconds` and
`retry_max_seconds`). Retries continue while offline; no connectivity permission
or reachability probe is required. One pending load/retry per format prevents
request storms. Initialization failures allow an explicit retry via `initialize()`.

Check `is_rewarded_ready()` / `is_interstitial_ready()` before enabling buttons.
Show methods return acceptance; show failures are still asynchronous. Default
interstitial cooldown is 60 seconds after close. Set
`interstitial_cooldown_seconds` as needed. Never wait indefinitely for an ad to
continue gameplay. The autoload's signals include `reward_completed`,
`rewarded_skipped`, `interstitial_closed`, `readiness_changed`, and
`log_message(message)`. Debug console output is off by default.

## Direct native API and signals

### Banner ads

Set `AdsManager.banner_ad_unit_id` before initialization to preload an optional
banner. Leave it empty to make no banner requests. Call `load_banner()` to load
again after destroying it. Loading never automatically displays a banner.

```gdscript
if AdsManager.is_banner_ready():
    AdsManager.show_banner("bottom") # Or "top"; bottom is the default.
AdsManager.hide_banner() # Retains the loaded banner for reuse.
AdsManager.destroy_banner() # Releases it and cancels pending loads/retries.
```

One 320×50-point banner overlays the game, centered inside the iOS window's
safe area. Reserve space in your game UI; the plugin does not resize the Godot
viewport. Safe-area constraints follow rotation. Banner loading failures and
expiration use the manager's existing retry policy; retrying loads a hidden ad,
so call show again after readiness changes. Banners do not acquire the fullscreen
ad lock. Manager signals `banner_impression` and `banner_clicked` have no arguments.

The native singleton exposes `load_banner(id)`, `show_banner(id, position="bottom")`,
`is_banner_ready(id)`, `hide_banner()` and `destroy_banner()`. Native signals
`banner_loaded(id)`, `banner_impression(id)`, `banner_clicked(id)`,
`banner_load_failed(id, message)` and `banner_show_failed(id, message)` report
asynchronous outcomes. Loading another ID replaces the single current banner;
destroying invalidates late SDK callbacks. Banner support follows the
[Unity 4.22 banner API](https://docs.unity.com/en-us/ads-ios/4.22.0/sdk-integration/banner-ads).
Banner native compilation and physical-device behavior still need validation;
the earlier build results above predate this addition.

### Fullscreen ads and initialization

```gdscript
if Engine.has_singleton("UnityAds"):
    var ads = Engine.get_singleton("UnityAds")
    ads.configure_privacy({"consent_framework": "opt_out",
        "user_opt_out": true, "non_behavioral": true})
    ads.set_debug_enabled(true)
    ads.initialize(game_id, true)
```

The native API exposes `initialize(game_id, test_mode)`, `is_initialized()`,
`load_rewarded(id)`, `show_rewarded(id)`, `is_rewarded_ready(id)`,
`load_interstitial(id)`, `show_interstitial(id)`, `is_interstitial_ready(id)`,
`set_debug_enabled(enabled)`, `get_sdk_version()`, and
`configure_privacy(settings)`. Native command methods return void and complete
through signals; queries return bool/String. SDK initialization is process-wide;
do not try to change its Game ID or test mode during a session.

Native signals:

| Signal | Arguments |
| --- | --- |
| `initialized` | none |
| `initialization_failed`, `privacy_configuration_failed` | `message: String` |
| `rewarded_loaded`, `rewarded_started`, `rewarded_completed`, `rewarded_skipped` | `ad_unit_id: String` |
| `rewarded_load_failed`, `rewarded_show_failed` | `ad_unit_id: String, message: String` |
| `interstitial_loaded`, `interstitial_started`, `interstitial_closed` | `ad_unit_id: String` |
| `interstitial_load_failed`, `interstitial_show_failed` | `ad_unit_id: String, message: String` |

Each format/ad unit has IDLE/LOADING/READY/SHOWING/FAILED state. Native duplicate
loads are ignored, unready/overlapping/background shows fail by signal, and only
one fullscreen ad may show. Expired READY ads produce `*_load_failed` so they
can reload. Backgrounding never fabricates a completion or releases the active
show lock; the SDK owns presentation lifecycle. All SDK/UI/state access runs on
the iOS main queue; Godot signals go through its thread-safe MessageQueue by
ObjectID. Teardown invalidates the native context and stale callbacks are ignored.

Rewards are emitted only for `showDidComplete:with:UADSShowFinishStateCompleted`.
`Skipped` emits `rewarded_skipped`; failures emit `rewarded_show_failed`. The
separate `showDidReceiveReward:` callback does not also grant a reward. State and
ad-object identity reject duplicate/stale terminal callbacks. This guards one
live process, not durable payment/reward reconciliation after a crash; persist
your game's rewards appropriately.

## Privacy and App Store configuration

Collect the required decisions in the game **before** calling `initialize`.
The plugin refuses initialization without explicit privacy configuration. It calls
the SDK's typed privacy API before initialization and reapplies the saved choices
after successful initialization, before emitting `initialized`/loading ads, as
Unity also recommends applying them after SDK initialization.

`configure_privacy` requires `non_behavioral: bool` and one `consent_framework`:

| Framework | Required additional value | SDK call |
| --- | --- | --- |
| `opt_in` | `user_consent: bool` | `setUserConsent:` |
| `opt_out` | `user_opt_out: bool` | `setUserOptOut:` |
| `none` | neither | neither consent call |

`non_behavioral` always maps to `setNonBehavioral:`. Do not submit contradictory
framework signals. Choose the applicable framework with your consent solution;
`none` is an explicit developer decision, not a substitute for required consent.
Call the native method again to apply changed user decisions. If advertising is
not permitted for a user, do not initialize or request ads at all.

- **GDPR and applicable US frameworks:** use the opt-in or opt-out signal required
  by the user's applicable framework. Unity's API supports one authoritative
  signal per framework. The demo only demonstrates denied/opted-out contextual
  test ads; it is not a consent management platform.
- **Age settings:** set the correct dashboard age designation and filters. Use
  `non_behavioral=true` for age-restricted/contextual users as applicable. It does
  not replace the dashboard setting or your obligations for child-directed apps.
- **ATT:** the plugin never requests ATT permission. Your game controls its timing
  through your chosen ATT integration and `ATTrackingManager`; wait for its result
  before initializing ads when tracking is intended. ATT permission and advertising
  consent are separate decisions. Add a truthful localized
  `NSUserTrackingUsageDescription` only when requesting ATT.
- **SKAdNetwork:** obtain Unity's current recommended `SKAdNetworkItems` list from
  its dashboard/docs. Add the full array to the iOS export preset's additional
  plist content. Do not assume a single network ID covers current demand partners.
- **Privacy manifests:** preserve `UnityAdsPrivacy.bundle/PrivacyInfo.xcprivacy`
  and Godot's own privacy settings. Inspect the final Xcode archive privacy report.
- **App Store Connect:** answer the App Privacy survey for your app and Unity's
  actual data use; review tracking, linked identifiers, diagnostics, advertising
  and analytics declarations. A manifest does not complete the survey for you.
- **app-ads.txt:** publish the exact authorized seller entries supplied by Unity
  at `https://your-developer-domain/app-ads.txt`; use that developer domain in the
  store listing and verify its status in Unity's dashboard.

Example additional plist content for an app that explicitly requests ATT:

```xml
<key>NSUserTrackingUsageDescription</key>
<string>YOUR accurate explanation of how this app uses tracking.</string>
```

Put the current `SKAdNetworkItems` array alongside it. In Godot use the iOS
export preset's `application/additional_plist_content` field. For reusable plugin
customization the GDIP `[plist]` supports `:string`, `:string_input`, `:boolean`,
`:integer`, and `:raw` values; the supplied GDIP intentionally contains no
game-specific tracking disclosure or frozen ad network list. Do not add blanket
ATS exceptions; the SDK uses network access without a general iOS permission prompt.

## Tests and troubleshooting

```sh
python3 -m unittest discover -s tests -p 'test_*.py'
clang++ -std=c++17 tests/ad_state_test.cpp -o bin/ad_state_test
bin/ad_state_test
python3 scripts/test_godot.py Godot
```

On Windows use your Godot console executable and an available C++17 compiler.
CI checks logs as well as process status because Godot can report script errors
without a failing exit code.

| Symptom | Check |
| --- | --- |
| Singleton absent on Windows | Expected; iOS native code only exists in exported apps. |
| Plugin missing in iOS preset | GDIP path, both target XCFramework directories, Godot 4.6.1; restart editor. |
| Export missing SDK files | Run the packaged installer with `--destination ios/plugins/unity_ads`. |
| Initialization rejected | Nonempty iOS Game ID and valid privacy dictionary, applied before initialize. |
| Load fails/no fill | Test mode, network, exact case-sensitive iOS ad unit and dashboard format; inspect signals. |
| Show unavailable | Wait for READY; only one show; foreground app; check cooldown in manager. |
| Undefined Swift symbols | Use Xcode 26.x with the exported Godot Swift source, SDK search paths and original linker settings. |
| Native undefined Godot symbols | Match the 4.6.1 headers, template build type and default single-precision ABI. |
| Missing SDK privacy report/resources | Check resource copy phase and final app contents; do not embed the static framework as a dylib. |
| Simulator link fails | This package builds device ARM64 only. |

## Updates and releases

For Godot upgrades, move the gitlink to the exact intended release, update the
commit check, editor/template URLs/checksums and README, inspect generated header
targets and ABI flags again, then run both build/link paths and the device matrix.
Custom/double-precision export templates require a matching plugin build.

For Unity SDK upgrades, choose a release deliberately; inspect its actual headers,
minimum OS, static/dynamic format, Swift toolchain, resources and license. Update
`VERSION`, `SHA256` and URL logic in `scripts/install_sdk.py` from the verified
release asset, update any typed APIs/resources, and repeat validation. Never
replace the pinned SDK with an automatic latest-version download.

After validation, commit and push the source, then create and push a version tag,
for example `v0.1.0`. The workflow uploads the ZIP and publishes release notes only
after the build/link gates pass. Do not include downloaded SDKs, build output,
credentials, provisioning profiles or device IDs in Git.

## Official references and provenance

- [Godot 4.6 iOS plugin guide](https://docs.godotengine.org/en/4.6/tutorials/platform/ios/ios_plugin.html)
- [Godot 4.6.1 source](https://github.com/godotengine/godot/tree/4.6.1-stable), particularly
  `platform/ios/detect.py`, `editor/export/plugin_config_apple_embedded.cpp`, and
  `editor/export/editor_export_platform_apple_embedded.cpp`.
- [Official Godot iOS plugin SCons conventions](https://github.com/godot-sdk-integrations/godot-ios-plugins)
- [Unity Ads 4.22.0 release](https://github.com/Unity-Technologies/unity-ads-ios/releases/tag/4.22.0)
- [Typed Objective-C API](https://docs.unity.com/en-us/ads-ios/4.22.0/sdk-integration/api/ios-api-objc)
- [Privacy API and consent frameworks](https://docs.unity.com/en-us/ads-ios/4.22.0/privacy/developer-consent/solution/custom-consent)
- [Age-related settings](https://docs.unity.com/en-us/ads-ios/4.22.0/privacy/developer-consent/frameworks/child-data-laws)
- [ATT and SKAdNetwork guides](https://docs.unity.com/en-us/ads-ios/4.22.0/privacy/ios14/update-sdk-for-ios14)
- [Unity SDK license](https://github.com/Unity-Technologies/unity-ads-ios/blob/4.22.0/LICENSE)

The plugin source is MIT licensed. Unity Ads remains subject to Unity's license
and service terms; Godot remains subject to its own MIT license.
