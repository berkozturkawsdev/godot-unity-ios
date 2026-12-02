extends Control

var _status: Label
var _readiness: Label
var _reward: Label
var _log: TextEdit
var _game: LineEdit
var _rewarded: LineEdit
var _interstitial: LineEdit
var _banner: LineEdit
var _privacy: CheckBox
var _framework: OptionButton
var _rewards := 0

func _ready() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	margin.add_child(column)
	var title := Label.new()
	title.text = "Unity Ads iOS — TEST MODE"
	title.add_theme_font_size_override("font_size", 26)
	column.add_child(title)
	_game = _make_input(column, "iOS Game ID")
	_rewarded = _make_input(column, "Rewarded ad unit ID")
	_interstitial = _make_input(column, "Interstitial ad unit ID")
	_banner = _make_input(column, "Banner ad unit ID (optional)")
	_framework = OptionButton.new()
	_framework.add_item("Opt-in framework: consent denied")
	_framework.add_item("Opt-out framework: opted out")
	_framework.add_item("No applicable consent framework")
	column.add_child(_framework)
	_privacy = CheckBox.new()
	_privacy.text = "Confirm privacy choice above; contextual test ads only"
	column.add_child(_privacy)
	_button(column, "Initialize SDK", _initialize_ads)
	_button(column, "Load rewarded", AdsManager.load_rewarded)
	_button(column, "Show rewarded", func(): _show_result(AdsManager.show_rewarded()))
	_button(column, "Load interstitial", AdsManager.load_interstitial)
	_button(column, "Show interstitial", func(): _show_result(AdsManager.show_interstitial()))
	var banners := HBoxContainer.new()
	column.add_child(banners)
	_button(banners, "Load banner", AdsManager.load_banner)
	_button(banners, "Top", func(): _show_result(AdsManager.show_banner("top")))
	_button(banners, "Bottom", func(): _show_result(AdsManager.show_banner("bottom")))
	_button(banners, "Hide", AdsManager.hide_banner)
	_button(banners, "Destroy", AdsManager.destroy_banner)
	_status = Label.new()
	_status.text = "Not initialized" if Engine.has_singleton("UnityAds") else "Native plugin unavailable — editor demo is safe to use"
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_status)
	_readiness = Label.new()
	column.add_child(_readiness)
	_reward = Label.new()
	_reward.text = "Confirmed rewards: 0"
	column.add_child(_reward)
	_log = TextEdit.new()
	_log.editable = false
	_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log.custom_minimum_size.y = 120
	column.add_child(_log)
	AdsManager.log_message.connect(_append_log)
	AdsManager.initialized.connect(func(): _status.text = "SDK initialized in test mode")
	AdsManager.initialization_failed.connect(func(message: String): _status.text = message)
	AdsManager.reward_completed.connect(_grant_reward)
	AdsManager.debug_enabled = true

func _make_input(parent: Node, placeholder: String) -> LineEdit:
	var input := LineEdit.new()
	input.placeholder_text = placeholder
	parent.add_child(input)
	return input

func _button(parent: Node, text: String, action: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.pressed.connect(action)
	parent.add_child(button)

func _initialize_ads() -> void:
	if not _privacy.button_pressed:
		_append_log("Confirm privacy settings before initialization")
		return
	AdsManager.game_id = _game.text.strip_edges()
	AdsManager.rewarded_ad_unit_id = _rewarded.text.strip_edges()
	AdsManager.interstitial_ad_unit_id = _interstitial.text.strip_edges()
	AdsManager.banner_ad_unit_id = _banner.text.strip_edges()
	var settings := {"non_behavioral": true}
	match _framework.selected:
		0: settings.merge({"consent_framework": "opt_in", "user_consent": false})
		1: settings.merge({"consent_framework": "opt_out", "user_opt_out": true})
		2: settings["consent_framework"] = "none"
	AdsManager.privacy_settings = settings
	AdsManager.initialize()

func _show_result(accepted: bool) -> void:
	if not accepted:
		_append_log("Ad unavailable or cooldown active; continue gameplay normally")

func _grant_reward() -> void:
	_rewards += 1
	_reward.text = "Confirmed rewards: %d" % _rewards

func _append_log(message: String) -> void:
	_log.text += message + "\n"
	if _log.get_line_count() > 200:
		_log.text = "\n".join(_log.text.split("\n").slice(-150))
	_log.scroll_vertical = _log.get_line_count()

func _process(_delta: float) -> void:
	if _readiness:
		_readiness.text = "Rewarded: %s | Interstitial: %s | Banner: %s" % [AdsManager.is_rewarded_ready(), AdsManager.is_interstitial_ready(), AdsManager.is_banner_ready()]
