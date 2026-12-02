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
	manager.queue_free()
	print("AdsManager tests passed")
	quit(0)
