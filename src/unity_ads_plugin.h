#pragma once

#include "core/object/object.h"
#include "core/variant/dictionary.h"

class GodotUnityAds : public Object {
    GDCLASS(GodotUnityAds, Object);
    void *bridge = nullptr;

protected:
    static void _bind_methods();

public:
    GodotUnityAds();
    ~GodotUnityAds();
    void configure_privacy(const Dictionary &settings);
    void initialize(const String &game_id, bool test_mode);
    bool is_initialized() const;
    void load_rewarded(const String &ad_unit_id);
    void show_rewarded(const String &ad_unit_id);
    bool is_rewarded_ready(const String &ad_unit_id) const;
    void load_interstitial(const String &ad_unit_id);
    void show_interstitial(const String &ad_unit_id);
    bool is_interstitial_ready(const String &ad_unit_id) const;
    void load_banner(const String &ad_unit_id);
    void show_banner(const String &ad_unit_id, const String &position);
    void hide_banner();
    void destroy_banner();
    bool is_banner_ready(const String &ad_unit_id) const;
    void set_debug_enabled(bool enabled);
    String get_sdk_version() const;
};
