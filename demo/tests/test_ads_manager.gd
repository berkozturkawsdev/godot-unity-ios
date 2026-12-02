extends SceneTree

class FakeAds extends RefCounted:
	signal initialized
	signal initialization_failed(message: String)
	signal rewarded_loaded(unit: String)
	signal rewarded_load_failed(unit: String, message: String)
	signal rewarded_started(unit: String)
	signal rewarded_completed(unit: String)
	signal rewarded_skipped(unit: String)
	signal rewarded_show_failed(unit: String, message: String)
	signal interstitial_loaded(unit: String)
	signal interstitial_load_failed(unit: String, message: String)
	signal interstitial_started(unit: String)
	signal interstitial_closed(unit: String)
	signal interstitial_show_failed(unit: String, message: String)
	signal privacy_configuration_failed(message: String)
	signal banner_loaded(unit: String)
	signal banner_load_failed(unit: String, message: String)
	signal banner_show_failed(unit: String, message: String)
	signal banner_impression(unit: String)
	signal banner_clicked(unit: String)
	var banner_ready := false
	func load_banner(_unit: String) -> void: calls.append("load_banner")
	func show_banner(_unit: String, position: String) -> void: calls.append("show_banner:" + position)
	func hide_banner() -> void: calls.append("hide_banner")
	func destroy_banner() -> void:
		banner_ready = false
		calls.append("destroy_banner")
	func is_banner_ready(_unit: String) -> bool: return banner_ready
	var calls: Array[String] = []
	var rewarded_ready := false
	var interstitial_ready := false
	func configure_privacy(_settings: Dictionary) -> void: calls.append("privacy")
	func set_debug_enabled(_enabled: bool) -> void: pass
	func initialize(_game: String, _test: bool) -> void: calls.append("initialize")
	func load_rewarded(_unit: String) -> void: calls.append("load_rewarded")
	func load_interstitial(_unit: String) -> void: calls.append("load_interstitial")
	func show_rewarded(_unit: String) -> void: calls.append("show_rewarded")
	func show_interstitial(_unit: String) -> void: calls.append("show_interstitial")
	func is_rewarded_ready(_unit: String) -> bool: return rewarded_ready
	func is_interstitial_ready(_unit: String) -> bool: return interstitial_ready

var rewards := 0

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var script = load("res://scripts/AdsManager.gd")
	var manager = script.new()
	root.add_child(manager)
	assert(not manager.initialize()) # Editor without singleton.
	assert(not manager.show_banner())
	manager.hide_banner()
	manager.destroy_banner()
	var fake := FakeAds.new()
	manager._ads = fake
	manager.game_id = "test-game"
	manager.rewarded_ad_unit_id = "reward"
	manager.interstitial_ad_unit_id = "interstitial"
	assert(not manager.initialize()) # Privacy must be explicit.
	manager.privacy_settings = {"consent_framework": "opt_in", "user_consent": false, "non_behavioral": true}
	assert(manager.initialize())
	assert(fake.calls.slice(0, 2) == ["privacy", "initialize"])
	assert(not manager.initialize()) # Duplicate in-flight init.
	fake.initialized.emit()
	assert(fake.calls.count("load_rewarded") == 1)
	manager.load_rewarded()
	assert(fake.calls.count("load_rewarded") == 1)
	fake.rewarded_ready = true
	fake.rewarded_loaded.emit("reward")
	manager.reward_completed.connect(func(): rewards += 1)
	assert(manager.show_rewarded())
	assert(not manager.show_rewarded())
	fake.rewarded_ready = false
	fake.rewarded_skipped.emit("reward")
	assert(rewards == 0)
	fake.rewarded_ready = true
	fake.rewarded_loaded.emit("reward")
	assert(manager.show_rewarded())
	fake.rewarded_ready = false
	fake.rewarded_completed.emit("reward")
	fake.rewarded_completed.emit("reward")
	assert(rewards == 1)
	fake.interstitial_ready = true
	fake.interstitial_loaded.emit("interstitial")
	assert(manager.show_interstitial())
	fake.interstitial_ready = false
	fake.interstitial_closed.emit("interstitial")
	fake.interstitial_ready = true
	fake.interstitial_loaded.emit("interstitial")
	assert(not manager.show_interstitial()) # Cooldown.
	manager.retry_base_seconds = 0.01
	manager.retry_max_seconds = 0.02
	fake.rewarded_load_failed.emit("reward", "offline")
	fake.rewarded_load_failed.emit("reward", "duplicate")
	var before: int = fake.calls.count("load_rewarded")
	await create_timer(0.04).timeout
	assert(fake.calls.count("load_rewarded") == before + 1)
	assert(not manager.is_banner_ready())
	assert(not manager.show_banner())
	assert(fake.calls.count("load_banner") == 0)
	manager.banner_ad_unit_id = "banner"
	manager.load_banner()
	manager.load_banner()
	assert(fake.calls.count("load_banner") == 1)
	fake.banner_ready = true
	fake.banner_loaded.emit("banner")
	assert(manager.is_banner_ready())
	assert(not manager.show_banner("middle"))
	assert(manager.show_banner("top"))
	assert(fake.calls.has("show_banner:top"))
	manager.hide_banner()
	assert(manager.is_banner_ready())
	assert(manager.show_banner())
	fake.rewarded_ready = true
	fake.rewarded_loaded.emit("reward")
	assert(manager.show_rewarded()) # Banner never owns the fullscreen lock.
	fake.rewarded_ready = false
	fake.rewarded_skipped.emit("reward")
	fake.banner_ready = false
	fake.banner_load_failed.emit("banner", "expired")
	before = fake.calls.count("load_banner")
	await create_timer(0.04).timeout
	assert(fake.calls.count("load_banner") == before + 1)
	fake.banner_load_failed.emit("banner", "offline")
	manager.destroy_banner()
	before = fake.calls.count("load_banner")
	await create_timer(0.04).timeout
	assert(fake.calls.count("load_banner") == before)
	assert(not manager.is_banner_ready())
	manager.load_banner()
	assert(fake.calls.count("load_banner") == before + 1)
	manager.destroy_banner()
	fake.banner_loaded.emit("banner") # Late signal must not resurrect readiness.
	assert(not manager.is_banner_ready())
	var preloaded_manager = script.new()
	root.add_child(preloaded_manager)
	var preload_fake := FakeAds.new()
	preloaded_manager._ads = preload_fake
	preloaded_manager.game_id = "test-game"
	preloaded_manager.banner_ad_unit_id = "banner"
	preloaded_manager.privacy_settings = manager.privacy_settings
	assert(preloaded_manager.initialize())
	preload_fake.initialized.emit()
	assert(preload_fake.calls.count("load_banner") == 1)
	preloaded_manager.queue_free()
	manager.queue_free()
	print("AdsManager tests passed")
	quit(0)
