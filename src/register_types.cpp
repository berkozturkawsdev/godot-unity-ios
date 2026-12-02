#include "register_types.h"
#include "unity_ads_plugin.h"
#include "core/config/engine.h"
#include "core/object/class_db.h"

static GodotUnityAds *singleton = nullptr;

void init_unity_ads() {
    if (singleton) return;
    GDREGISTER_ABSTRACT_CLASS(GodotUnityAds);
    singleton = memnew(GodotUnityAds);
    Engine::get_singleton()->add_singleton(Engine::Singleton("UnityAds", singleton));
}

void deinit_unity_ads() {
    if (!singleton) return;
    Engine::get_singleton()->remove_singleton("UnityAds");
    memdelete(singleton);
    singleton = nullptr;
}
