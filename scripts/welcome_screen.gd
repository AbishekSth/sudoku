class_name WelcomeScreen
extends Control
signal start_new_game(level: String)
signal resume_saved_game
const LEVELS := ["easy", "medium", "hard", "expert"]
var modal: Control

func _ready() -> void:
	refresh_cards()

func refresh_cards() -> void:
	var v := Kit.page(self)
	Kit.space(v)
	var logo_center := CenterContainer.new()
	logo_center.add_child(UIHelper.make_logo_rect(168.0))
	v.add_child(logo_center)
	v.add_child(Kit.label("Sudoku", 104))
	v.add_child(Kit.label("Simple. Calm. Just play.", 32, "text_secondary"))
	Kit.space(v)
	var g: Dictionary = SaveManager.data.game
	if not g.is_empty():
		v.add_child(Kit.button("Continue · %s · %s" % [str(g.level).capitalize(), SaveManager.format_time(g.time)], func(): resume_saved_game.emit(), true, 140))
	for l in LEVELS:
		v.add_child(Kit.button(l.capitalize(), _pick.bind(l)))
	Kit.space(v)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	row.add_child(Kit.button("Best times", _best, false, 100, 30))
	row.add_child(Kit.button("Settings", _settings, false, 100, 30))
	v.add_child(row)

func _pick(level: String) -> void:
	if SaveManager.data.game.is_empty():
		start_new_game.emit(level)
	else:
		modal = Kit.dialog(self, "Start new game?", "Your unfinished puzzle will be lost.", [["Start new", func(): start_new_game.emit(level)], ["Cancel", func(): pass]])

func _best() -> void:
	var t := ""
	for l in LEVELS:
		var times: Array = SaveManager.data.best.get(l, [])
		t += "%s\n%s\n\n" % [l.capitalize(), "  ·  ".join(times.map(func(s): return SaveManager.format_time(s))) if times else "—"]
	modal = Kit.dialog(self, "Best times", t + "Only games without hints, ad continues or restarts.", [["Close", func(): pass]])

func _settings() -> void:
	var on := func(b): return "On" if b else "Off"
	var flip := func(key: String):
		ThemeManager.set(key, not ThemeManager.get(key))
		ThemeManager.save_settings()
		_settings()
	if is_instance_valid(modal):
		modal.queue_free()
	var dark := ThemeManager.current_theme_id == "midnight"
	var items: Array = [
		["Done", func(): pass],
		["Sound: " + on.call(ThemeManager.sound_enabled), flip.bind("sound_enabled")],
		["Vibration: " + on.call(ThemeManager.haptics_enabled), flip.bind("haptics_enabled")],
		["Dark mode: " + on.call(dark), func():
			ThemeManager.set_theme_id("paper" if dark else "midnight")
			refresh_cards()
			_settings()],
	]
	if Ads.is_privacy_options_required():
		items.append(["Ad preferences", _open_ad_preferences])
	items.append(["Privacy policy", _open_privacy_policy])
	modal = Kit.dialog(self, "Settings", "", items)


func _open_ad_preferences() -> void:
	Ads.show_privacy_options(self, _settings)


func _open_privacy_policy() -> void:
	Ads.open_privacy_policy(self)

func close_modal_if_open() -> bool:
	if is_instance_valid(modal) and not modal.is_queued_for_deletion():
		modal.queue_free()
		return true
	return false
