#include "unity_ads_plugin.h"
#include "ad_state.h"
#include "core/object/class_db.h"
#include "core/object/message_queue.h"
#import <UIKit/UIKit.h>
#import <UnityAds/UnityAds.h>
#import <UnityAds/UnityAds-Swift.h>

static String gd_string(NSString *value) {
    return value ? String::utf8(value.UTF8String) : String();
}
static NSString *ns_string(const String &value) {
    return [NSString stringWithUTF8String:value.utf8().get_data()];
}
static void on_main_sync(dispatch_block_t block) {
    if (NSThread.isMainThread) block();
    else dispatch_sync(dispatch_get_main_queue(), block);
}

@class UAContext;
@interface UAEntry : NSObject {
@public
    AdState policy;
}
@property(nonatomic, copy) NSString *unit;
@property(nonatomic) BOOL rewarded;
@property(nonatomic, strong) UnityAd *ad;
@property(nonatomic, strong) id delegate;
@end
@implementation UAEntry
@end

@interface UAContext : NSObject <UADSBannerAdDelegate> {
@public
    ObjectID owner;
    bool fullscreen;
}
@property(nonatomic) BOOL alive;
@property(nonatomic) BOOL debug;
@property(nonatomic) BOOL privacyConfigured;
@property(nonatomic, copy) NSString *privacyFramework;
@property(nonatomic) BOOL consentValue;
@property(nonatomic) BOOL nonBehavioral;
@property(nonatomic) BOOL initializing;
@property(nonatomic) BOOL initialized;
@property(nonatomic, copy) NSString *gameId;
@property(nonatomic) BOOL testMode;
@property(nonatomic, strong) NSMutableDictionary<NSString *, UAEntry *> *entries;
@property(nonatomic, strong) UAEntry *bannerEntry;
@property(nonatomic, strong) UADSBannerAd *banner;
- (void)loadBanner:(NSString *)unit;
- (void)showBanner:(NSString *)unit position:(NSString *)position;
- (void)destroyBanner;
- (void)event:(NSString *)name entry:(UAEntry *)entry message:(NSString *)message;
- (void)applyPrivacy;
- (void)load:(NSString *)unit rewarded:(BOOL)rewarded;
- (void)show:(NSString *)unit rewarded:(BOOL)rewarded;
- (void)started:(UAEntry *)entry ad:(UnityAd *)ad;
- (void)finished:(UAEntry *)entry ad:(UnityAd *)ad state:(UADSShowFinishState)state;
- (void)failed:(UAEntry *)entry ad:(UnityAd *)ad error:(id<UnityAdsError>)error;
@end

@interface UARewardDelegate : NSObject <UADSRewardedShowDelegate>
@property(nonatomic, weak) UAContext *context;
@property(nonatomic, weak) UAEntry *entry;
@end
@implementation UARewardDelegate
- (void)showDidStart:(UADSRewardedAd *)ad {
    dispatch_async(dispatch_get_main_queue(), ^{ [self.context started:self.entry ad:ad]; });
}
- (void)showDidClick:(UADSRewardedAd *)ad {}
- (void)showDidReceiveReward:(UADSRewardedAd *)ad {
    // Completion state is the sole reward authority; never grant from two callbacks.
}
- (void)showDidComplete:(UADSRewardedAd *)ad with:(UADSShowFinishState)state {
    dispatch_async(dispatch_get_main_queue(), ^{ [self.context finished:self.entry ad:ad state:state]; });
}
- (void)showDidFail:(UADSRewardedAd *)ad error:(id<UnityAdsError>)error {
    dispatch_async(dispatch_get_main_queue(), ^{ [self.context failed:self.entry ad:ad error:error]; });
}
@end

@interface UAInterstitialDelegate : NSObject <UADSInterstitialShowDelegate>
@property(nonatomic, weak) UAContext *context;
@property(nonatomic, weak) UAEntry *entry;
@end
@implementation UAInterstitialDelegate
- (void)showDidStart:(UADSInterstitialAd *)ad {
    dispatch_async(dispatch_get_main_queue(), ^{ [self.context started:self.entry ad:ad]; });
}
- (void)showDidClick:(UADSInterstitialAd *)ad {}
- (void)showDidComplete:(UADSInterstitialAd *)ad with:(UADSShowFinishState)state {
    dispatch_async(dispatch_get_main_queue(), ^{ [self.context finished:self.entry ad:ad state:state]; });
}
- (void)showDidFail:(UADSInterstitialAd *)ad error:(id<UnityAdsError>)error {
    dispatch_async(dispatch_get_main_queue(), ^{ [self.context failed:self.entry ad:ad error:error]; });
}
@end

static UIViewController *active_controller() {
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (scene.activationState != UISceneActivationStateForegroundActive ||
                ![scene isKindOfClass:UIWindowScene.class]) continue;
        for (UIWindow *window in ((UIWindowScene *)scene).windows) {
            if (!window.isKeyWindow) continue;
            UIViewController *controller = window.rootViewController;
            while (controller) {
                if (controller.presentedViewController && !controller.presentedViewController.isBeingDismissed)
                    controller = controller.presentedViewController;
                else if ([controller isKindOfClass:UINavigationController.class])
                    controller = ((UINavigationController *)controller).visibleViewController;
                else if ([controller isKindOfClass:UITabBarController.class])
                    controller = ((UITabBarController *)controller).selectedViewController;
                else break;
            }
            if (controller.view.window && !controller.isBeingDismissed) return controller;
        }
    }
    return nil;
}

@implementation UAContext
- (void)destroyBanner {
    [self.banner.view removeFromSuperview];
    self.banner.onAdExpired = nil;
    self.banner = nil;
    self.bannerEntry = nil;
}
- (void)loadBanner:(NSString *)unit {
    if (!self.alive) return;
    UAEntry *entry = [UAEntry new];
    entry.unit = unit;
    if (!self.initialized || !self.privacyConfigured || !unit.length) {
        [self event:@"banner_load_failed" entry:entry message:@"SDK not initialized or ad unit ID empty"];
        return;
    }
    if ([self.bannerEntry.unit isEqualToString:unit]) return;
    [self destroyBanner];
    self.bannerEntry = entry;
    UADSBannerLoadConfiguration *config = [[[UADSBannerLoadConfigurationBuilder alloc]
            initWithPlacementId:unit bannerSize:CGSizeMake(320, 50) delegate:self] build];
    __weak UAContext *weakSelf = self;
    [UADSBannerAd load:config completion:^(UADSBannerAd *ad, id<UnityAdsError> error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            UAContext *live = weakSelf;
            if (!live.alive || live.bannerEntry != entry) return;
            if (error || !ad) {
                [live destroyBanner];
                [live event:@"banner_load_failed" entry:entry message:error ? error.message : @"SDK returned no banner"];
                return;
            }
            live.banner = ad;
            [NSLayoutConstraint activateConstraints:@[
                [ad.view.widthAnchor constraintEqualToConstant:320],
                [ad.view.heightAnchor constraintEqualToConstant:50]
            ]];
            ad.onAdExpired = ^(UADSBannerAd *expired) {
                dispatch_async(dispatch_get_main_queue(), ^{
                    UAContext *context = weakSelf;
                    if (!context.alive || context.banner != expired) return;
                    [context destroyBanner];
                    [context event:@"banner_load_failed" entry:entry message:@"Banner expired; load again"];
                });
            };
            [live event:@"banner_loaded" entry:entry message:nil];
        });
    }];
}
- (void)showBanner:(NSString *)unit position:(NSString *)position {
    if (!self.alive) return;
    UIViewController *controller = active_controller();
    UIWindow *window = controller.view.window;
    UAEntry *entry = [UAEntry new];
    entry.unit = unit;
    if (!self.initialized || !self.privacyConfigured || !self.banner ||
            ![self.bannerEntry.unit isEqualToString:unit] || !window ||
            UIApplication.sharedApplication.applicationState != UIApplicationStateActive ||
            (![position isEqualToString:@"top"] && ![position isEqualToString:@"bottom"])) {
        [self event:@"banner_show_failed" entry:entry message:@"Banner unavailable, position invalid, or application inactive"];
        return;
    }
    UIView *view = self.banner.view;
    [view removeFromSuperview];
    view.translatesAutoresizingMaskIntoConstraints = NO;
    [window addSubview:view];
    UILayoutGuide *safe = window.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [view.centerXAnchor constraintEqualToAnchor:safe.centerXAnchor],
        [position isEqualToString:@"top"] ? [view.topAnchor constraintEqualToAnchor:safe.topAnchor] :
            [view.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor]
    ]];
}
- (void)bannerImpression:(UADSBannerAd *)banner {
    dispatch_async(dispatch_get_main_queue(), ^{
        if (self.alive && self.banner == banner) [self event:@"banner_impression" entry:self.bannerEntry message:nil];
    });
}
- (void)bannerDidClick:(UADSBannerAd *)banner {
    dispatch_async(dispatch_get_main_queue(), ^{
        if (self.alive && self.banner == banner) [self event:@"banner_clicked" entry:self.bannerEntry message:nil];
    });
}
- (void)bannerDidFailShow:(UADSBannerAd *)banner error:(id<UnityAdsError>)error {
    dispatch_async(dispatch_get_main_queue(), ^{
        if (!self.alive || self.banner != banner) return;
        UAEntry *entry = self.bannerEntry;
        [self destroyBanner];
        [self event:@"banner_show_failed" entry:entry message:error.message];
    });
}
- (instancetype)init {
    self = [super init];
    if (self) {
        self.alive = YES;
        self.entries = [NSMutableDictionary dictionary];
    }
    return self;
}
- (void)applyPrivacy {
    if ([self.privacyFramework isEqualToString:@"opt_in"]) [UnityAds setUserConsent:self.consentValue];
    if ([self.privacyFramework isEqualToString:@"opt_out"]) [UnityAds setUserOptOut:self.consentValue];
    [UnityAds setNonBehavioral:self.nonBehavioral];
}
- (void)event:(NSString *)name entry:(UAEntry *)entry message:(NSString *)message {
    if (!self.alive) return;
    // MessageQueue resolves ObjectID on the Godot thread, safely dropping deleted owners.
    if (message && entry) MessageQueue::get_singleton()->push_call(owner, "emit_signal", gd_string(name), gd_string(entry.unit), gd_string(message));
    else if (message) MessageQueue::get_singleton()->push_call(owner, "emit_signal", gd_string(name), gd_string(message));
    else if (entry) MessageQueue::get_singleton()->push_call(owner, "emit_signal", gd_string(name), gd_string(entry.unit));
    else MessageQueue::get_singleton()->push_call(owner, "emit_signal", gd_string(name));
    if (self.debug) NSLog(@"[UnityAds] %@", name);
}
- (NSString *)signal:(NSString *)suffix entry:(UAEntry *)entry {
    return [NSString stringWithFormat:@"%@_%@", entry.rewarded ? @"rewarded" : @"interstitial", suffix];
}
- (UAEntry *)entry:(NSString *)unit rewarded:(BOOL)rewarded {
    NSString *key = [NSString stringWithFormat:@"%d:%@", rewarded, unit];
    UAEntry *entry = self.entries[key];
    if (!entry) {
        entry = [UAEntry new];
        entry.unit = unit;
        entry.rewarded = rewarded;
        self.entries[key] = entry;
    }
    return entry;
}
- (void)load:(NSString *)unit rewarded:(BOOL)rewarded {
    if (!self.alive) return;
    UAEntry *entry = [self entry:unit rewarded:rewarded];
    if (!self.initialized || !self.privacyConfigured || unit.length == 0) {
        [self event:[self signal:@"load_failed" entry:entry] entry:entry message:@"SDK not initialized or ad unit ID empty"];
        return;
    }
    if (!entry->policy.begin_load()) return;
    entry.ad = nil;
    entry.delegate = nil;
    UADSLoadConfiguration *config = [[[UADSLoadConfigurationBuilder alloc] initWithPlacementId:unit] build];
    __weak UAContext *weakSelf = self;
    void (^completion)(UnityAd *, id<UnityAdsError>) = ^(UnityAd *ad, id<UnityAdsError> error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            UAContext *context = weakSelf;
            if (!context.alive || entry->policy.state != AdState::LOADING) return;
            if (error || !ad) {
                entry->policy.fail();
                [context event:[context signal:@"load_failed" entry:entry] entry:entry message:error ? error.message : @"SDK returned no ad"];
                return;
            }
            entry.ad = ad;
            entry->policy.loaded();
            __weak UAEntry *weakEntry = entry;
            ad.onAdExpired = ^(UnityAd *expired) {
                dispatch_async(dispatch_get_main_queue(), ^{
                    UAContext *live = weakSelf;
                    UAEntry *item = weakEntry;
                    if (!live.alive || !item || item.ad != expired || !item->policy.expire()) return;
                    item.ad = nil;
                    [live event:[live signal:@"load_failed" entry:item] entry:item message:@"Loaded ad expired; load again"];
                });
            };
            [context event:[context signal:@"loaded" entry:entry] entry:entry message:nil];
        });
    };
    if (rewarded) [UADSRewardedAd load:config completion:^(UADSRewardedAd *ad, id<UnityAdsError> error) { completion(ad, error); }];
    else [UADSInterstitialAd load:config completion:^(UADSInterstitialAd *ad, id<UnityAdsError> error) { completion(ad, error); }];
}
- (void)show:(NSString *)unit rewarded:(BOOL)rewarded {
    if (!self.alive) return;
    UAEntry *entry = [self entry:unit rewarded:rewarded];
    UIViewController *controller = active_controller();
    if (!self.initialized || !self.privacyConfigured || !controller || UIApplication.sharedApplication.applicationState != UIApplicationStateActive ||
            !entry.ad || !entry->policy.begin_show(fullscreen)) {
        [self event:[self signal:@"show_failed" entry:entry] entry:entry message:@"Ad unavailable, another ad showing, or application inactive"];
        return;
    }
    UADSShowConfiguration *config = [[[UADSShowConfigurationBuilder new] withViewController:controller] build];
    if (rewarded) {
        UARewardDelegate *delegate = [UARewardDelegate new];
        delegate.context = self;
        delegate.entry = entry;
        entry.delegate = delegate;
        [(UADSRewardedAd *)entry.ad show:config delegate:delegate];
    } else {
        UAInterstitialDelegate *delegate = [UAInterstitialDelegate new];
        delegate.context = self;
        delegate.entry = entry;
        entry.delegate = delegate;
        [(UADSInterstitialAd *)entry.ad show:config delegate:delegate];
    }
}
- (void)started:(UAEntry *)entry ad:(UnityAd *)ad {
    if (!self.alive || !entry || entry.ad != ad || entry->policy.state != AdState::SHOWING) return;
    [self event:[self signal:@"started" entry:entry] entry:entry message:nil];
}
- (void)finished:(UAEntry *)entry ad:(UnityAd *)ad state:(UADSShowFinishState)state {
    if (!self.alive || !entry || entry.ad != ad || entry->policy.state != AdState::SHOWING) return;
    bool completed = entry->policy.finish(state == UADSShowFinishStateCompleted, fullscreen);
    entry.ad = nil;
    entry.delegate = nil;
    [self event:[self signal:entry.rewarded ? (completed ? @"completed" : @"skipped") : @"closed" entry:entry] entry:entry message:nil];
}
- (void)failed:(UAEntry *)entry ad:(UnityAd *)ad error:(id<UnityAdsError>)error {
    if (!self.alive || !entry || entry.ad != ad || entry->policy.state != AdState::SHOWING) return;
    entry->policy.finish(false, fullscreen);
    entry->policy.fail();
    entry.ad = nil;
    entry.delegate = nil;
    [self event:[self signal:@"show_failed" entry:entry] entry:entry message:error.message];
}
@end

GodotUnityAds::GodotUnityAds() {
    UAContext *context = [UAContext new];
    context->owner = get_instance_id();
    bridge = (void *)CFBridgingRetain(context);
}
GodotUnityAds::~GodotUnityAds() {
    UAContext *context = (__bridge UAContext *)bridge;
    on_main_sync(^{ context.alive = NO; [context destroyBanner]; [context.entries removeAllObjects]; });
    CFBridgingRelease(bridge);
    bridge = nullptr;
}
void GodotUnityAds::configure_privacy(const Dictionary &settings) {
    UAContext *context = (__bridge UAContext *)bridge;
    String framework = settings.get("consent_framework", "");
    bool valid = settings.has("non_behavioral") && settings["non_behavioral"].get_type() == Variant::BOOL;
    String field = framework == "opt_in" ? "user_consent" : "user_opt_out";
    valid = valid && (framework == "none" || ((framework == "opt_in" || framework == "opt_out") &&
            settings.has(field) && settings[field].get_type() == Variant::BOOL));
    valid = valid && (!settings.has("user_consent") || framework == "opt_in") &&
            (!settings.has("user_opt_out") || framework == "opt_out");
    bool non_behavioral = settings.get("non_behavioral", false);
    bool value = settings.get(field, false);
    NSString *privacy_framework = ns_string(framework);
    dispatch_async(dispatch_get_main_queue(), ^{
        if (!context.alive) return;
        if (!valid) {
            context.privacyConfigured = NO;
            [context event:@"privacy_configuration_failed" entry:nil message:@"Use consent_framework opt_in/opt_out/none, its boolean consent value, and non_behavioral boolean"];
            return;
        }
        context.privacyFramework = privacy_framework;
        context.consentValue = value;
        context.nonBehavioral = non_behavioral;
        [context applyPrivacy];
        context.privacyConfigured = YES;
    });
}
void GodotUnityAds::initialize(const String &game_id, bool test_mode) {
    UAContext *context = (__bridge UAContext *)bridge;
    NSString *game = ns_string(game_id);
    dispatch_async(dispatch_get_main_queue(), ^{
        if (!context.alive) return;
        if (!context.privacyConfigured || !game.length) {
            [context event:@"initialization_failed" entry:nil message:@"Apply privacy decisions and a nonempty game ID before initializing"];
            return;
        }
        if (context.initialized || context.initializing) {
            if (![context.gameId isEqualToString:game] || context.testMode != test_mode)
                [context event:@"initialization_failed" entry:nil message:@"Cannot change game ID or test mode after initialization starts"];
            else if (context.initialized) [context event:@"initialized" entry:nil message:nil];
            return;
        }
        context.initializing = YES;
        context.gameId = game;
        context.testMode = test_mode;
        UADSInitializationConfigurationBuilder *builder = [[UADSInitializationConfigurationBuilder alloc] initWithGameId:game];
        UADSInitializationConfiguration *config = [[[builder withTestMode:test_mode] withLogLevel:UADSLogLevelDisabled] build];
        __weak UAContext *weakContext = context;
        [UnityAds initialize:config completion:^(id<UnityAdsError> error) {
            dispatch_async(dispatch_get_main_queue(), ^{
                UAContext *live = weakContext;
                if (!live.alive) return;
                live.initializing = NO;
                live.initialized = !error && [UnityAds isInitialized];
                // Unity also recommends applying consent after SDK initialization.
                if (live.initialized && live.privacyConfigured) [live applyPrivacy];
                [live event:live.initialized ? @"initialized" : @"initialization_failed" entry:nil message:live.initialized ? nil : (error ? error.message : @"SDK initialization not confirmed")];
            });
        }];
    });
}
bool GodotUnityAds::is_initialized() const {
    UAContext *context = (__bridge UAContext *)bridge;
    __block bool ready = false;
    on_main_sync(^{ ready = context.alive && context.initialized; });
    return ready;
}
void GodotUnityAds::set_debug_enabled(bool enabled) {
    UAContext *context = (__bridge UAContext *)bridge;
    dispatch_async(dispatch_get_main_queue(), ^{ if (context.alive) context.debug = enabled; });
}
String GodotUnityAds::get_sdk_version() const {
    __block NSString *version;
    on_main_sync(^{ version = [UnityAds getVersion]; });
    return gd_string(version);
}

#define AD_METHODS(kind, reward) \
void GodotUnityAds::load_##kind(const String &unit) { \
    UAContext *context = (__bridge UAContext *)bridge; NSString *name = ns_string(unit); \
    dispatch_async(dispatch_get_main_queue(), ^{ [context load:name rewarded:reward]; }); \
} \
void GodotUnityAds::show_##kind(const String &unit) { \
    UAContext *context = (__bridge UAContext *)bridge; NSString *name = ns_string(unit); \
    dispatch_async(dispatch_get_main_queue(), ^{ [context show:name rewarded:reward]; }); \
} \
bool GodotUnityAds::is_##kind##_ready(const String &unit) const { \
    UAContext *context = (__bridge UAContext *)bridge; NSString *name = ns_string(unit); \
    __block bool ready = false; \
    on_main_sync(^{ UAEntry *entry = [context entry:name rewarded:reward]; ready = context.alive && context.privacyConfigured && context.initialized && entry->policy.state == AdState::READY; }); \
    return ready; \
}
AD_METHODS(rewarded, YES)
AD_METHODS(interstitial, NO)
#undef AD_METHODS

void GodotUnityAds::load_banner(const String &unit) {
    UAContext *context = (__bridge UAContext *)bridge;
    NSString *name = ns_string(unit);
    dispatch_async(dispatch_get_main_queue(), ^{ [context loadBanner:name]; });
}
void GodotUnityAds::show_banner(const String &unit, const String &position) {
    UAContext *context = (__bridge UAContext *)bridge;
    NSString *name = ns_string(unit), *anchor = ns_string(position);
    dispatch_async(dispatch_get_main_queue(), ^{ [context showBanner:name position:anchor]; });
}
void GodotUnityAds::hide_banner() {
    UAContext *context = (__bridge UAContext *)bridge;
    dispatch_async(dispatch_get_main_queue(), ^{ if (context.alive) [context.banner.view removeFromSuperview]; });
}
void GodotUnityAds::destroy_banner() {
    UAContext *context = (__bridge UAContext *)bridge;
    dispatch_async(dispatch_get_main_queue(), ^{ [context destroyBanner]; });
}
bool GodotUnityAds::is_banner_ready(const String &unit) const {
    UAContext *context = (__bridge UAContext *)bridge;
    NSString *name = ns_string(unit);
    __block bool ready = false;
    on_main_sync(^{ ready = context.alive && context.initialized && context.privacyConfigured &&
            context.banner != nil && [context.bannerEntry.unit isEqualToString:name]; });
    return ready;
}

void GodotUnityAds::_bind_methods() {
    ClassDB::bind_method(D_METHOD("load_banner", "ad_unit_id"), &GodotUnityAds::load_banner);
    ClassDB::bind_method(D_METHOD("show_banner", "ad_unit_id", "position"), &GodotUnityAds::show_banner, DEFVAL("bottom"));
    ClassDB::bind_method(D_METHOD("hide_banner"), &GodotUnityAds::hide_banner);
    ClassDB::bind_method(D_METHOD("destroy_banner"), &GodotUnityAds::destroy_banner);
    ClassDB::bind_method(D_METHOD("is_banner_ready", "ad_unit_id"), &GodotUnityAds::is_banner_ready);
    ClassDB::bind_method(D_METHOD("configure_privacy", "settings"), &GodotUnityAds::configure_privacy);
    ClassDB::bind_method(D_METHOD("initialize", "game_id", "test_mode"), &GodotUnityAds::initialize);
    ClassDB::bind_method(D_METHOD("is_initialized"), &GodotUnityAds::is_initialized);
    ClassDB::bind_method(D_METHOD("load_rewarded", "ad_unit_id"), &GodotUnityAds::load_rewarded);
    ClassDB::bind_method(D_METHOD("show_rewarded", "ad_unit_id"), &GodotUnityAds::show_rewarded);
    ClassDB::bind_method(D_METHOD("is_rewarded_ready", "ad_unit_id"), &GodotUnityAds::is_rewarded_ready);
    ClassDB::bind_method(D_METHOD("load_interstitial", "ad_unit_id"), &GodotUnityAds::load_interstitial);
    ClassDB::bind_method(D_METHOD("show_interstitial", "ad_unit_id"), &GodotUnityAds::show_interstitial);
    ClassDB::bind_method(D_METHOD("is_interstitial_ready", "ad_unit_id"), &GodotUnityAds::is_interstitial_ready);
    ClassDB::bind_method(D_METHOD("set_debug_enabled", "enabled"), &GodotUnityAds::set_debug_enabled);
    ClassDB::bind_method(D_METHOD("get_sdk_version"), &GodotUnityAds::get_sdk_version);
    ADD_SIGNAL(MethodInfo("initialized"));
    ADD_SIGNAL(MethodInfo("initialization_failed", PropertyInfo(Variant::STRING, "message")));
    ADD_SIGNAL(MethodInfo("privacy_configuration_failed", PropertyInfo(Variant::STRING, "message")));
    const char *events[] = {"banner_loaded", "banner_impression", "banner_clicked", "rewarded_loaded", "rewarded_started", "rewarded_completed", "rewarded_skipped", "interstitial_loaded", "interstitial_started", "interstitial_closed"};
    for (const char *event : events) ADD_SIGNAL(MethodInfo(event, PropertyInfo(Variant::STRING, "ad_unit_id")));
    const char *failures[] = {"banner_load_failed", "banner_show_failed", "rewarded_load_failed", "rewarded_show_failed", "interstitial_load_failed", "interstitial_show_failed"};
    for (const char *event : failures) ADD_SIGNAL(MethodInfo(event, PropertyInfo(Variant::STRING, "ad_unit_id"), PropertyInfo(Variant::STRING, "message")));
}
