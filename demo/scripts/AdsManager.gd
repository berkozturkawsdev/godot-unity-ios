extends Node
## Copy as an autoload named AdsManager. Configure IDs and privacy before initialize().

signal initialized
signal initialization_failed(message: String)
signal reward_completed
signal rewarded_skipped
signal interstitial_closed
signal readiness_changed
signal log_message(message: String)
signal banner_impression
signal banner_clicked

var game_id := ""
var rewarded_ad_unit_id := ""
var interstitial_ad_unit_id := ""
var banner_ad_unit_id := ""
var _banner_enabled := false
var _banner_generation := 0
var test_mode := true
var debug_enabled := false
var privacy_settings: Dictionary = {}
var interstitial_cooldown_seconds := 60.0
var retry_base_seconds := 2.0
var retry_max_seconds := 60.0

var _ads: Object
var _connected := false
var _initializing := false
var _initialized := false
var _showing := ""
var _last_interstitial_msec := -1
var _loading := {"rewarded": false, "interstitial": false, "banner": false}
var _retry_scheduled := {"rewarded": false, "interstitial": false, "banner": false}
var _attempts := {"rewarded": 0, "interstitial": 0, "banner": 0}

func _ready() -> void:
	if Engine.has_singleton("UnityAds"):
		_ads = Engine.get_singleton("UnityAds")

func initialize() -> bool:
	if _ads == null:
		_report("UnityAds native singleton unavailable on this platform")
		return false
	if game_id.strip_edges().is_empty() or privacy_settings.is_empty():
		_report("Configure game_id and privacy_settings before initializing")
		return false
	if _initializing or _initialized:
		return false
	_connect_signals()
	_initializing = true
	_ads.set_debug_enabled(debug_enabled)
	_ads.configure_privacy(privacy_settings)
	_ads.initialize(game_id, test_mode)
	return true

func _connect_signals() -> void:
	if _connected:
		return
	_connected = true
	_ads.initialized.connect(_on_initialized)
	_ads.initialization_failed.connect(_on_initialization_failed)
	_ads.privacy_configuration_failed.connect(_on_initialization_failed)
	for kind in ["rewarded", "interstitial"]:
		_ads.connect(kind + "_loaded", _on_loaded.bind(kind))
		_ads.connect(kind + "_load_failed", _on_load_failed.bind(kind))
		_ads.connect(kind + "_show_failed", _on_show_failed.bind(kind))
		_ads.connect(kind + "_started", _on_started.bind(kind))
	_ads.rewarded_completed.connect(_on_rewarded_completed)
	_ads.rewarded_skipped.connect(_on_rewarded_skipped)
	_ads.interstitial_closed.connect(_on_interstitial_closed)
	_ads.banner_loaded.connect(_on_loaded.bind("banner"))
	_ads.banner_load_failed.connect(_on_load_failed.bind("banner"))
	_ads.banner_show_failed.connect(_on_show_failed.bind("banner"))
	_ads.banner_impression.connect(func(unit: String):
		if unit == banner_ad_unit_id and _banner_enabled: banner_impression.emit())
	_ads.banner_clicked.connect(func(unit: String):
		if unit == banner_ad_unit_id and _banner_enabled: banner_clicked.emit())

func _on_initialized() -> void:
	_initializing = false
	_initialized = true
	initialized.emit()
	_report("SDK initialized")
	load_rewarded()
	load_interstitial()
	load_banner()

func _on_initialization_failed(message: String) -> void:
	_initializing = false
	initialization_failed.emit(message)
	_report(message)

func load_rewarded() -> void:
	_load("rewarded")

func load_interstitial() -> void:
	_load("interstitial")

func _unit(kind: String) -> String:
	if kind == "banner": return banner_ad_unit_id
	return rewarded_ad_unit_id if kind == "rewarded" else interstitial_ad_unit_id

func load_banner() -> void:
	_banner_enabled = true
	_load("banner")

func is_banner_ready() -> bool:
	return _banner_enabled and _is_ready("banner")

func show_banner(position: String = "bottom") -> bool:
	if not is_banner_ready() or position not in ["top", "bottom"]:
		return false
	_ads.show_banner(banner_ad_unit_id, position)
	return true

func hide_banner() -> void:
	if _ads != null: _ads.hide_banner()

func destroy_banner() -> void:
	_banner_enabled = false
	_banner_generation += 1
	_loading.banner = false
	_retry_scheduled.banner = false
	_attempts.banner = 0
	if _ads != null: _ads.destroy_banner()
	readiness_changed.emit()

func _exit_tree() -> void:
	destroy_banner()

func _load(kind: String) -> void:
	if kind == "banner" and not _banner_enabled: return
	if not _initialized or _ads == null or _unit(kind).is_empty():
		return
	if _loading[kind] or _retry_scheduled[kind] or _showing == kind or _is_ready(kind):
		return
	_loading[kind] = true
	_ads.call("load_" + kind, _unit(kind))
	_report("Loading " + kind)

func _is_ready(kind: String) -> bool:
	return _initialized and _ads != null and not _unit(kind).is_empty() and bool(_ads.call("is_" + kind + "_ready", _unit(kind)))

func is_rewarded_ready() -> bool:
	return _showing.is_empty() and _is_ready("rewarded")

func is_interstitial_ready() -> bool:
	return _showing.is_empty() and _is_ready("interstitial") and _cooldown_elapsed()

func _cooldown_elapsed() -> bool:
	return _last_interstitial_msec < 0 or Time.get_ticks_msec() - _last_interstitial_msec >= interstitial_cooldown_seconds * 1000.0

func show_rewarded() -> bool:
	return _show("rewarded")

func show_interstitial() -> bool:
	return _show("interstitial")

func _show(kind: String) -> bool:
	if not _showing.is_empty() or not _is_ready(kind):
		return false
	if kind == "interstitial" and not _cooldown_elapsed():
		return false
	_showing = kind
	_ads.call("show_" + kind, _unit(kind))
	readiness_changed.emit()
	return true

func _on_loaded(unit: String, kind: String) -> void:
	if kind == "banner" and not _banner_enabled: return
	if unit != _unit(kind):
		return
	_loading[kind] = false
	_attempts[kind] = 0
	_report(kind + " ready")
	readiness_changed.emit()

func _on_load_failed(unit: String, message: String, kind: String) -> void:
	if kind == "banner" and not _banner_enabled: return
	if unit != _unit(kind):
		return
	_loading[kind] = false
	_report(kind + " load failed: " + message)
	readiness_changed.emit()
	_retry(kind)

func _retry(kind: String) -> void:
	if kind == "banner" and not _banner_enabled: return
	if _retry_scheduled[kind] or not _initialized:
		return
	_retry_scheduled[kind] = true
	var delay := minf(maxf(0.01, retry_max_seconds), maxf(0.01, retry_base_seconds) * pow(2.0, mini(_attempts[kind], 16)))
	_attempts[kind] += 1
	var generation := _banner_generation
	await get_tree().create_timer(delay).timeout
	if kind == "banner" and generation != _banner_generation: return
	if not is_inside_tree():
		return
	_retry_scheduled[kind] = false
	_load(kind)

func _on_started(unit: String, kind: String) -> void:
	if unit == _unit(kind) and _showing == kind:
		_report(kind + " started")

func _finish(kind: String) -> void:
	_showing = ""
	if kind == "interstitial":
		_last_interstitial_msec = Time.get_ticks_msec()
	readiness_changed.emit()
	_load(kind)

func _on_rewarded_completed(unit: String) -> void:
	if unit != rewarded_ad_unit_id or _showing != "rewarded":
		return
	_finish("rewarded")
	reward_completed.emit()
	_report("Reward confirmed")

func _on_rewarded_skipped(unit: String) -> void:
	if unit != rewarded_ad_unit_id or _showing != "rewarded":
		return
	_finish("rewarded")
	rewarded_skipped.emit()
	_report("Rewarded ad skipped")

func _on_interstitial_closed(unit: String) -> void:
	if unit != interstitial_ad_unit_id or _showing != "interstitial":
		return
	_finish("interstitial")
	interstitial_closed.emit()
	_report("Interstitial closed")

func _on_show_failed(unit: String, message: String, kind: String) -> void:
	if unit != _unit(kind):
		return
	if _showing == kind:
		_showing = ""
	_report(kind + " show failed: " + message)
	readiness_changed.emit()
	_retry(kind)

func _report(message: String) -> void:
	log_message.emit(message)
	if debug_enabled:
		print("[UnityAds] " + message)
