extends Node

# Official Google AdMob Android TEST Ad Unit IDs.
# Replace these with your real AdMob IDs and set USE_TEST_ADS = false before release.
const USE_TEST_ADS := true
const ADMOB_APP_ID := "ca-app-pub-3940256099942544~3347511713"
const BANNER_ID := "ca-app-pub-3940256099942544/6300978111"
const INTERSTITIAL_ID := "ca-app-pub-3940256099942544/1033173712"
const REWARDED_ID := "ca-app-pub-3940256099942544/5224354917"

const BANNER_HEIGHT := 112
const INTERSTITIAL_EVERY := 2
const INTERSTITIAL_SECONDS := 3.0
const REWARDED_SECONDS := 5.0

var banner_visible: bool = false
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
	_layer = CanvasLayer.new()
	_layer.layer = 100
	add_child(_layer)
	_build_banner()
	_build_fullscreen_overlay()
	ThemeManager.theme_changed.connect(_on_theme_changed)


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
