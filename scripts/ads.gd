extends Node

signal consent_updated

# Official Google AdMob Android TEST Ad Unit IDs.
# Replace these with your real AdMob IDs and set USE_TEST_ADS = false before release.
const USE_TEST_ADS := true
const FORCE_UMP_EEA_DEBUG := false # Set true while testing GDPR form outside Europe on a test device
const UMP_TEST_DEVICE_HASHED_IDS: Array[String] = [] # Add hashed ID from Android logcat for UMP debug testing
const PRIVACY_POLICY_URL := "https://sites.google.com/view/aextechnology/privacy-policy-sudoku" # Replace with your real hosted URL before publishing
const ADMOB_APP_ID := "ca-app-pub-3940256099942544~3347511713"
const BANNER_ID := "ca-app-pub-3940256099942544/6300978111"
const INTERSTITIAL_ID := "ca-app-pub-3940256099942544/1033173712"
const REWARDED_ID := "ca-app-pub-3940256099942544/5224354917"

const AD_PREFS_PATH := "user://ad_prefs.json"
const BANNER_HEIGHT := 112
const INTERSTITIAL_EVERY := 2
const INTERSTITIAL_SECONDS := 3.0
const REWARDED_SECONDS := 5.0

var banner_visible: bool = false
var personalized_ads: bool = true
var consent_checked: bool = false
var _privacy_options_required: bool = true
var _mobile_ads_initialized: bool = false
var _privacy_options_callback: Callable = Callable()
var _showing_fullscreen: bool = false
var _games_completed: int = 0

var _layer: CanvasLayer
var _banner_panel: PanelContainer
var _banner_label: Label
var _modal_shade: ColorRect
var _modal_title: Label
var _modal_unit_lbl: Label
var _modal_status_lbl: Label
var _modal_bar: ProgressBar
var _modal_primary_btn: Button
var _modal_skip_btn: Button

var _active_callback: Callable = Callable()
var _active_is_rewarded: bool = false
var _active_elapsed: float = 0.0
var _active_duration: float = 0.0
var _reward_ready: bool = false


func _ready() -> void:
	_load_ad_prefs()
	_layer = CanvasLayer.new()
	_layer.layer = 100
	add_child(_layer)
	_build_banner()
	_build_fullscreen_overlay()
	ThemeManager.theme_changed.connect(_on_theme_changed)
	if _has_native_ump():
		request_consent()
	else:
		consent_checked = true
		_privacy_options_required = true


func _on_theme_changed(_id: String) -> void:
	_style_banner()


func is_showing_ad() -> bool:
	return _showing_fullscreen


func get_banner_height() -> int:
	return BANNER_HEIGHT if banner_visible else 0


func show_banner() -> void:
	banner_visible = true
	if _has_native_admob() and not USE_TEST_ADS:
		# Hook your installed AdMob plugin banner show call here.
		_banner_panel.visible = false
		return
	_style_banner()
	_banner_panel.visible = true


func hide_banner() -> void:
	banner_visible = false
	if is_instance_valid(_banner_panel):
		_banner_panel.visible = false


func maybe_show_interstitial(done: Callable = Callable()) -> void:
	_games_completed += 1
	if _games_completed % INTERSTITIAL_EVERY != 0:
		if done.is_valid():
			done.call()
		return
	interstitial(done)


func interstitial(done: Callable = Callable()) -> void:
	if _showing_fullscreen:
		if done.is_valid():
			done.call()
		return
	if _has_native_admob() and not USE_TEST_ADS:
		# Hook your installed AdMob plugin interstitial show call here.
		if done.is_valid():
			done.call()
		return
	_open_test_overlay(false, done)


func rewarded(done: Callable) -> void:
	if _showing_fullscreen:
		done.call(false)
		return
	if _has_native_admob() and not USE_TEST_ADS:
		# Hook your installed AdMob plugin rewarded ad show call here.
		# Call done.call(true) ONLY from the reward-earned callback.
		done.call(false)
		return
	_open_test_overlay(true, done)


func _has_native_admob() -> bool:
	return Engine.has_singleton("PoingGodotAdMob") or Engine.has_singleton("AdMob")


func _has_native_ump() -> bool:
	return Engine.has_singleton("PoingGodotAdMobUserMessagingPlatform") and Engine.has_singleton("PoingGodotAdMobConsentInformation")


func request_consent() -> void:
	if not _has_native_ump():
		consent_checked = true
		_privacy_options_required = true
		consent_updated.emit()
		return

	var request := ConsentRequestParameters.new()
	request.tag_for_under_age_of_consent = false

	if FORCE_UMP_EEA_DEBUG or (OS.is_debug_build() and not UMP_TEST_DEVICE_HASHED_IDS.is_empty()):
		var debug_settings := ConsentDebugSettings.new()
		debug_settings.debug_geography = DebugGeography.Values.EEA if FORCE_UMP_EEA_DEBUG else DebugGeography.Values.DISABLED
		for hashed_id in UMP_TEST_DEVICE_HASHED_IDS:
			debug_settings.test_device_hashed_ids.append(hashed_id)
		request.consent_debug_settings = debug_settings

	UserMessagingPlatform.consent_information.update(
		request,
		_on_consent_update_success,
		_on_consent_update_failure
	)


func _on_consent_update_success() -> void:
	_sync_privacy_options_status()
	var status: int = UserMessagingPlatform.consent_information.get_consent_status()
	if status == ConsentInformation.ConsentStatus.REQUIRED and UserMessagingPlatform.consent_information.get_is_consent_form_available():
		UserMessagingPlatform.load_consent_form(_on_consent_form_load_success, _on_consent_form_load_failure)
	else:
		_finalize_consent_flow()


func _on_consent_update_failure(error: FormError) -> void:
	if error != null:
		push_warning("UMP consent update failed [%d]: %s" % [error.error_code, error.message])
	_sync_privacy_options_status()
	_finalize_consent_flow()


func _on_consent_form_load_success(form: ConsentForm) -> void:
	var status: int = UserMessagingPlatform.consent_information.get_consent_status()
	if status == ConsentInformation.ConsentStatus.REQUIRED:
		form.show(_on_consent_form_dismissed)
	else:
		_finalize_consent_flow()


func _on_consent_form_load_failure(error: FormError) -> void:
	if error != null:
		push_warning("UMP consent form load failed [%d]: %s" % [error.error_code, error.message])
	_sync_privacy_options_status()
	_finalize_consent_flow()


func _on_consent_form_dismissed(error: FormError) -> void:
	if error != null:
		push_warning("UMP consent form dismissed with error [%d]: %s" % [error.error_code, error.message])
	_sync_privacy_options_status()
	_finalize_consent_flow()


func _sync_privacy_options_status() -> void:
	if not _has_native_ump():
		_privacy_options_required = true
		return
	var req_status: int = UserMessagingPlatform.consent_information.get_privacy_options_requirement_status()
	_privacy_options_required = (req_status == ConsentInformation.PrivacyOptionsRequirementStatus.REQUIRED)


func _finalize_consent_flow() -> void:
	consent_checked = true
	if _has_native_ump():
		var status: int = UserMessagingPlatform.consent_information.get_consent_status()
		var allowed: bool = (
			status == ConsentInformation.ConsentStatus.OBTAINED
			or status == ConsentInformation.ConsentStatus.NOT_REQUIRED
		)
		if allowed and not _mobile_ads_initialized and _has_native_admob() and not USE_TEST_ADS:
			_mobile_ads_initialized = true
			MobileAds.initialize()
	consent_updated.emit()


func reset_consent_for_debug() -> void:
	if _has_native_ump() and OS.is_debug_build():
		UserMessagingPlatform.consent_information.reset()
		request_consent()


func open_privacy_policy(owner: Control = null) -> void:
	if PRIVACY_POLICY_URL == "" or PRIVACY_POLICY_URL.contains("example.com"):
		if is_instance_valid(owner):
			Kit.dialog(
				owner,
				"Privacy Policy",
				"Replace PRIVACY_POLICY_URL in scripts/ads.gd with your live privacy policy link before publishing.",
				[["Close", Callable()]]
			)
		return
	OS.shell_open(PRIVACY_POLICY_URL)


func is_privacy_options_required() -> bool:
	if _has_native_ump():
		_sync_privacy_options_status()
		return _privacy_options_required
	return true


func show_privacy_options(owner: Control, on_done: Callable = Callable()) -> void:
	if _has_native_ump():
		_privacy_options_callback = on_done
		UserMessagingPlatform.show_privacy_options_form(_on_privacy_options_form_dismissed)
		return
	var current_txt := "Personalized ads: On" if personalized_ads else "Personalized ads: Off"
	Kit.dialog(
		owner,
		"Ad Preferences",
		"Choose how ads are shown.\n(Test mode: on Android with AdMob UMP installed, this opens Google's consent form.)\n\n" + current_txt,
		[
			["Allow personalized ads", _set_personalized_ads.bind(true, on_done)],
			["Non-personalized ads only", _set_personalized_ads.bind(false, on_done)],
			["Cancel", on_done],
		]
	)


func _on_privacy_options_form_dismissed(error: FormError) -> void:
	if error != null:
		push_warning("UMP privacy options form error [%d]: %s" % [error.error_code, error.message])
	_sync_privacy_options_status()
	consent_updated.emit()
	var cb := _privacy_options_callback
	_privacy_options_callback = Callable()
	if cb.is_valid():
		cb.call()


func _set_personalized_ads(allow: bool, on_done: Callable) -> void:
	personalized_ads = allow
	_save_ad_prefs()
	consent_updated.emit()
	if on_done.is_valid():
		on_done.call()


func _save_ad_prefs() -> void:
	var f := FileAccess.open(AD_PREFS_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"personalized_ads": personalized_ads}))


func _load_ad_prefs() -> void:
	if not FileAccess.file_exists(AD_PREFS_PATH):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(AD_PREFS_PATH))
	if parsed is Dictionary:
		personalized_ads = bool(parsed.get("personalized_ads", true))


func _open_test_overlay(is_rewarded: bool, done: Callable) -> void:
	_showing_fullscreen = true
	_active_is_rewarded = is_rewarded
	_active_callback = done
	_active_elapsed = 0.0
	_active_duration = REWARDED_SECONDS if is_rewarded else INTERSTITIAL_SECONDS
	_reward_ready = false

	_modal_title.text = "Test Rewarded Ad" if is_rewarded else "Test Interstitial Ad"
	_modal_unit_lbl.text = "Unit ID: %s" % (REWARDED_ID if is_rewarded else INTERSTITIAL_ID)
	_modal_bar.max_value = _active_duration
	_modal_bar.value = 0.0

	_modal_primary_btn.disabled = true
	_modal_primary_btn.text = "Please wait %ds..." % int(ceilf(_active_duration))
	_modal_skip_btn.visible = is_rewarded
	_modal_skip_btn.text = "Skip (no reward)"
	_modal_status_lbl.text = (
		"Watch until the timer finishes to earn your reward."
		if is_rewarded
		else "Your game resumes after this short break."
	)
	_style_fullscreen_overlay()
	_modal_shade.visible = true


func _process(delta: float) -> void:
	if not _showing_fullscreen:
		return
	_active_elapsed += delta
	var remaining: float = maxf(0.0, _active_duration - _active_elapsed)
	_modal_bar.value = minf(_active_duration, _active_elapsed)

	if remaining <= 0.0 and not _reward_ready:
		_reward_ready = true
		_modal_primary_btn.disabled = false
		if _active_is_rewarded:
			_modal_primary_btn.text = "Claim Reward & Close"
			_modal_status_lbl.text = "Reward earned! Tap below to continue."
			_modal_skip_btn.visible = false
		else:
			_modal_primary_btn.text = "Close Ad"
			_modal_status_lbl.text = "Thanks for playing!"
	elif not _reward_ready:
		_modal_primary_btn.text = "Please wait %ds..." % int(ceilf(remaining))


func _on_primary_pressed() -> void:
	if not _reward_ready:
		return
	SoundFX.play_tap()
	_finish_overlay(true)


func _on_skip_pressed() -> void:
	SoundFX.play_tap()
	_finish_overlay(false)


func _finish_overlay(earned: bool) -> void:
	_showing_fullscreen = false
	_modal_shade.visible = false
	var cb := _active_callback
	var was_rewarded := _active_is_rewarded
	_active_callback = Callable()
	if cb.is_valid():
		if was_rewarded:
			cb.call(earned)
		else:
			cb.call()


func _build_banner() -> void:
	_banner_panel = PanelContainer.new()
	_banner_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_banner_panel.offset_top = -BANNER_HEIGHT
	_banner_panel.offset_bottom = 0
	_banner_panel.visible = false
	_banner_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_layer.add_child(_banner_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 16)
	_banner_panel.add_child(margin)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 18)
	margin.add_child(row)

	var badge := PanelContainer.new()
	badge.custom_minimum_size = Vector2(72, 46)
	var badge_sb := StyleBoxFlat.new()
	badge_sb.bg_color = Color("#F59E0B")
	badge_sb.set_corner_radius_all(10)
	badge.add_theme_stylebox_override("panel", badge_sb)
	var badge_lbl := UIHelper.make_label("AD", 22, Color("#111827"), HORIZONTAL_ALIGNMENT_CENTER)
	badge.add_child(badge_lbl)
	row.add_child(badge)

	_banner_label = UIHelper.make_label(
		"Test Banner Ad · AdMob Demo",
		24,
		Color.WHITE,
		HORIZONTAL_ALIGNMENT_LEFT
	)
	_banner_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_banner_label)


func _style_banner() -> void:
	if not is_instance_valid(_banner_panel):
		return
	var sb := StyleBoxFlat.new()
	sb.bg_color = ThemeManager.c("surface_alt")
	sb.border_color = ThemeManager.c("border")
	sb.border_width_top = 2
	_banner_panel.add_theme_stylebox_override("panel", sb)
	_banner_label.add_theme_color_override("font_color", ThemeManager.c("text_secondary"))


func _build_fullscreen_overlay() -> void:
	_modal_shade = ColorRect.new()
	_modal_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_modal_shade.color = Color(0.05, 0.06, 0.09, 0.94)
	_modal_shade.visible = false
	_modal_shade.mouse_filter = Control.MOUSE_FILTER_STOP
	_layer.add_child(_modal_shade)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_modal_shade.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(900, 0)
	var card_sb := StyleBoxFlat.new()
	card_sb.bg_color = Color("#1F2430")
	card_sb.border_color = Color("#3A4256")
	card_sb.set_border_width_all(2)
	card_sb.set_corner_radius_all(32)
	card_sb.set_content_margin_all(48)
	card.add_theme_stylebox_override("panel", card_sb)
	center.add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 26)
	card.add_child(v)

	var top_tag := UIHelper.make_label("TEST AD · ADMOB DEMO", 22, Color("#F59E0B"), HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(top_tag)

	_modal_title = UIHelper.make_label("Test Ad", 46, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(_modal_title)

	_modal_unit_lbl = UIHelper.make_label("", 22, Color("#9AA5B8"), HORIZONTAL_ALIGNMENT_CENTER, true)
	v.add_child(_modal_unit_lbl)

	var visual_box := PanelContainer.new()
	visual_box.custom_minimum_size = Vector2(0, 320)
	var vb_sb := StyleBoxFlat.new()
	vb_sb.bg_color = Color("#2A3142")
	vb_sb.set_corner_radius_all(24)
	visual_box.add_theme_stylebox_override("panel", vb_sb)
	var visual_lbl := UIHelper.make_label(
		"Google AdMob\nTest Creative Placeholder",
		34,
		Color("#DCE3F0"),
		HORIZONTAL_ALIGNMENT_CENTER,
		true
	)
	visual_box.add_child(visual_lbl)
	v.add_child(visual_box)

	_modal_status_lbl = UIHelper.make_label("", 26, Color("#CFD6E3"), HORIZONTAL_ALIGNMENT_CENTER, true)
	v.add_child(_modal_status_lbl)

	_modal_bar = ProgressBar.new()
	_modal_bar.custom_minimum_size = Vector2(0, 22)
	_modal_bar.show_percentage = false
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color("#343C50")
	bar_bg.set_corner_radius_all(11)
	var bar_fg := StyleBoxFlat.new()
	bar_fg.bg_color = Color("#F59E0B")
	bar_fg.set_corner_radius_all(11)
	_modal_bar.add_theme_stylebox_override("background", bar_bg)
	_modal_bar.add_theme_stylebox_override("fill", bar_fg)
	v.add_child(_modal_bar)

	_modal_primary_btn = UIHelper.make_button("Please wait...", 32, Vector2(0, 108))
	_modal_primary_btn.pressed.connect(_on_primary_pressed)
	v.add_child(_modal_primary_btn)

	_modal_skip_btn = UIHelper.make_button("Skip (no reward)", 26, Vector2(0, 82))
	_modal_skip_btn.pressed.connect(_on_skip_pressed)
	v.add_child(_modal_skip_btn)


func _style_fullscreen_overlay() -> void:
	ThemeManager.style_button(_modal_primary_btn, Color("#F59E0B"), Color("#111827"), 22)
	ThemeManager.style_button(_modal_skip_btn, Color("#2E3648"), Color("#CFD6E3"), 20)
