class_name WelcomeScreen
extends Control

signal start_new_game(difficulty: String, variant: String, mode: String)
signal start_daily_game
signal resume_saved_game

var selected_difficulty: String = "medium"
var selected_variant: String = "classic"
var selected_mode: String = "standard"

var _bg: ColorRect
var _safe_margin: MarginContainer
var _root_vbox: VBoxContainer

# Header widgets
var _title_lbl: Label
var _subtitle_lbl: Label
var _emblem_panel: PanelContainer
var _emblem_lbl: Label
var _theme_btn: Button
var _sound_btn: Button
var _stats_btn: Button

# Resume card
var _resume_panel: PanelContainer
var _resume_title_lbl: Label
var _resume_meta_lbl: Label
var _resume_btn: Button

# Daily card
var _daily_panel: PanelContainer
var _daily_title_lbl: Label
var _daily_sub_lbl: Label
var _daily_streak_lbl: Label
var _daily_btn: Button

# Config card
var _config_panel: PanelContainer
var _config_header_lbl: Label
var _diff_header_lbl: Label
var _diff_best_lbl: Label
var _diff_buttons: Dictionary = {}
var _variant_header_lbl: Label
var _variant_buttons: Dictionary = {}
var _variant_desc_lbl: Label
var _mode_header_lbl: Label
var _mode_buttons: Dictionary = {}
var _mode_desc_lbl: Label
var _start_btn: Button

# Footer
var _howto_btn: Button
var _settings_btn: Button

# Modals
var _modal_backdrop: ColorRect
var _modal_panel: PanelContainer
var _modal_vbox: VBoxContainer
var _modal_title: Label
var _modal_close_btn: Button


func _ready() -> void:
	selected_difficulty = str(SaveManager.stats.get("preferred_difficulty", "medium"))
	selected_variant = str(SaveManager.stats.get("preferred_variant", "classic"))
	selected_mode = str(SaveManager.stats.get("preferred_mode", "standard"))

	if not SudokuEngine.DIFFICULTIES.has(selected_difficulty):
		selected_difficulty = "medium"
	if not SudokuEngine.VARIANTS.has(selected_variant):
		selected_variant = "classic"
	if not SudokuEngine.MODES.has(selected_mode):
		selected_mode = "standard"

	_build_ui()
	ThemeManager.theme_changed.connect(_apply_theme)
	get_viewport().size_changed.connect(_on_viewport_resized)
	_apply_theme("")
	refresh_cards()


func _on_viewport_resized() -> void:
	if is_instance_valid(_safe_margin):
		UIHelper.apply_safe_margins(_safe_margin, 44, 34, 34)


func refresh_cards() -> void:
	# Resume Card
	var saved: Dictionary = SaveManager.load_game()
	if not saved.is_empty() and saved.has("board") and saved.has("solution"):
		_resume_panel.visible = true
		var diff: String = str(saved.get("difficulty", "medium"))
		var vari: String = str(saved.get("variant", "classic"))
		var mode: String = str(saved.get("mode", "standard"))
		var is_daily: bool = bool(saved.get("is_daily", false))
		var elapsed: float = float(saved.get("elapsed_sec", 0.0))

		var b_arr: Array = saved.get("board", [])
		var filled: int = 0
		for v in b_arr:
			if int(v) > 0:
				filled += 1
		var pct: int = int(round(float(filled) / 81.0 * 100.0))

		var d_label: String = str(SudokuEngine.DIFFICULTIES.get(diff, {}).get("label", diff.capitalize()))
		var v_label: String = str(SudokuEngine.VARIANTS.get(vari, {}).get("label", vari))
		var m_label: String = str(SudokuEngine.MODES.get(mode, {}).get("label", mode))
		_resume_title_lbl.text = "Daily Puzzle in Progress" if is_daily else "Puzzle in Progress"
		_resume_meta_lbl.text = "%s · %s · %s\n%s elapsed · %d%% filled" % [
			d_label, v_label, m_label, SaveManager.format_time(elapsed), pct
		]
	else:
		_resume_panel.visible = false

	# Daily Card
	var today_str: String = SaveManager.get_today_date_str()
	var streak: int = int(SaveManager.stats.get("daily_streak", 0))
	_daily_streak_lbl.text = "Streak: %d day%s" % [streak, "" if streak == 1 else "s"]

	if SaveManager.is_daily_completed_today():
		var completed: Dictionary = SaveManager.stats.get("daily_completed", {})
		var rec: Dictionary = completed.get(today_str, {})
		var t_sec: float = float(rec.get("time", 0.0))
		_daily_sub_lbl.text = "%s · Solved in %s" % [today_str, SaveManager.format_time(t_sec)]
		_daily_btn.text = "Replay Daily"
	else:
		_daily_sub_lbl.text = "%s · Medium Classic 9×9" % today_str
		_daily_btn.text = "Play Daily"

	_update_best_time_hint()
	_apply_theme("")


func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_bg = ColorRect.new()
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_bg)

	_safe_margin = MarginContainer.new()
	_safe_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_safe_margin)
	UIHelper.apply_safe_margins(_safe_margin, 44, 34, 34)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_safe_margin.add_child(scroll)

	var center_wrap := VBoxContainer.new()
	center_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center_wrap.alignment = BoxContainer.ALIGNMENT_CENTER
	scroll.add_child(center_wrap)

	_root_vbox = VBoxContainer.new()
	_root_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_root_vbox.add_theme_constant_override("separation", 34)
	center_wrap.add_child(_root_vbox)

	# --- 1. Header ---
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 18)
	_root_vbox.add_child(header)

	_emblem_panel = PanelContainer.new()
	_emblem_panel.custom_minimum_size = Vector2(96, 96)
	_emblem_lbl = UIHelper.make_label("9×9", 30, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	_emblem_panel.add_child(_emblem_lbl)
	header.add_child(_emblem_panel)

	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_box.alignment = BoxContainer.ALIGNMENT_CENTER
	title_box.add_theme_constant_override("separation", 2)
	header.add_child(title_box)

	_title_lbl = UIHelper.make_label("Sudoku", 50, Color.WHITE)
	_subtitle_lbl = UIHelper.make_label("Pure logic · Gentle flow", 24, Color.WHITE)
	title_box.add_child(_title_lbl)
	title_box.add_child(_subtitle_lbl)
	_subtitle_lbl.visible = false

	var top_actions := HBoxContainer.new()
	top_actions.add_theme_constant_override("separation", 12)
	top_actions.alignment = BoxContainer.ALIGNMENT_END
	header.add_child(top_actions)

	_stats_btn = UIHelper.make_button("Stats", 24, Vector2(114, 72), false)
	_stats_btn.pressed.connect(_open_stats_modal)

	_sound_btn = UIHelper.make_button("SFX", 24, Vector2(98, 72), false)
	_sound_btn.pressed.connect(_toggle_sound)
	top_actions.add_child(_sound_btn)
	_sound_btn.visible = false

	_theme_btn = UIHelper.make_button("Theme", 24, Vector2(130, 72), false)
	_theme_btn.pressed.connect(_cycle_theme)
	top_actions.add_child(_theme_btn)

	# --- 2. Continue Saved Game Card ---
	var res_card: Dictionary = UIHelper.make_card(28, 22)
	_resume_panel = res_card["panel"]
	var res_margin: MarginContainer = res_card["margin"]
	_root_vbox.add_child(_resume_panel)

	var res_row := HBoxContainer.new()
	res_row.add_theme_constant_override("separation", 18)
	res_margin.add_child(res_row)

	var res_text_col := VBoxContainer.new()
	res_text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	res_text_col.add_theme_constant_override("separation", 6)
	res_row.add_child(res_text_col)

	_resume_title_lbl = UIHelper.make_label("Puzzle in Progress", 29, Color.WHITE)
	_resume_meta_lbl = UIHelper.make_label("", 22, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, true)
	res_text_col.add_child(_resume_title_lbl)
	res_text_col.add_child(_resume_meta_lbl)

	_resume_btn = UIHelper.make_button("Resume", 26, Vector2(210, 86), false)
	_resume_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_resume_btn.pressed.connect(_on_resume_pressed)
	res_row.add_child(_resume_btn)

	# --- 3. Daily Puzzle Card ---
	var daily_card: Dictionary = UIHelper.make_card(28, 22)
	_daily_panel = daily_card["panel"]
	var daily_margin: MarginContainer = daily_card["margin"]
	_root_vbox.add_child(_daily_panel)

	var daily_row := HBoxContainer.new()
	daily_row.add_theme_constant_override("separation", 18)
	daily_margin.add_child(daily_row)

	var daily_text_col := VBoxContainer.new()
	daily_text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	daily_text_col.add_theme_constant_override("separation", 6)
	daily_row.add_child(daily_text_col)

	var daily_top := HBoxContainer.new()
	daily_top.add_theme_constant_override("separation", 14)
	daily_text_col.add_child(daily_top)

	_daily_title_lbl = UIHelper.make_label("Daily Puzzle", 30, Color.WHITE)
	_daily_streak_lbl = UIHelper.make_label("Streak: 0 days", 22, Color.WHITE)
	daily_top.add_child(_daily_title_lbl)
	daily_top.add_child(_daily_streak_lbl)

	_daily_sub_lbl = UIHelper.make_label("", 22, Color.WHITE)
	daily_text_col.add_child(_daily_sub_lbl)

	_daily_btn = UIHelper.make_button("Play Daily", 26, Vector2(210, 86), false)
	_daily_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_daily_btn.pressed.connect(_on_daily_pressed)
	daily_row.add_child(_daily_btn)

	# --- 4. New Game Attributes Card ---
	var cfg_card: Dictionary = UIHelper.make_card(30, 28)
	_config_panel = cfg_card["panel"]
	var cfg_margin: MarginContainer = cfg_card["margin"]
	_root_vbox.add_child(_config_panel)

	var cfg_vbox := VBoxContainer.new()
	cfg_vbox.add_theme_constant_override("separation", 22)
	cfg_margin.add_child(cfg_vbox)

	_config_header_lbl = UIHelper.make_label("Choose Game Attributes", 32, Color.WHITE)
	cfg_vbox.add_child(_config_header_lbl)
	_config_header_lbl.text = "New game"

	# Difficulty section
	var diff_head_row := HBoxContainer.new()
	cfg_vbox.add_child(diff_head_row)
	_diff_header_lbl = UIHelper.make_label("Difficulty", 21, Color.WHITE)
	_diff_header_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_diff_best_lbl = UIHelper.make_label("", 21, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT)
	diff_head_row.add_child(_diff_header_lbl)
	diff_head_row.add_child(_diff_best_lbl)

	var diff_row := HBoxContainer.new()
	diff_row.add_theme_constant_override("separation", 12)
	cfg_vbox.add_child(diff_row)
	for key in ["easy", "medium", "hard", "expert"]:
		var lbl: String = str(SudokuEngine.DIFFICULTIES[key]["label"])
		var btn := UIHelper.make_button(lbl, 25, Vector2(0, 82))
		btn.pressed.connect(_select_difficulty.bind(key))
		diff_row.add_child(btn)
		_diff_buttons[key] = btn

	# Variant section
	_variant_header_lbl = UIHelper.make_label("Board", 21, Color.WHITE)
	cfg_vbox.add_child(_variant_header_lbl)

	var var_row := HBoxContainer.new()
	var_row.add_theme_constant_override("separation", 14)
	cfg_vbox.add_child(var_row)
	for key in ["classic", "x_sudoku"]:
		var lbl: String = str(SudokuEngine.VARIANTS[key]["label"])
		var btn := UIHelper.make_button(lbl, 26, Vector2(0, 86))
		btn.pressed.connect(_select_variant.bind(key))
		var_row.add_child(btn)
		_variant_buttons[key] = btn

	_variant_desc_lbl = UIHelper.make_label("", 22, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, true)
	cfg_vbox.add_child(_variant_desc_lbl)

	# Play Mode section
	_mode_header_lbl = UIHelper.make_label("Style", 21, Color.WHITE)
	cfg_vbox.add_child(_mode_header_lbl)

	var mode_row := HBoxContainer.new()
	mode_row.add_theme_constant_override("separation", 12)
	cfg_vbox.add_child(mode_row)
	for key in ["standard", "zen", "blitz"]:
		var lbl: String = str(SudokuEngine.MODES[key]["label"])
		var btn := UIHelper.make_button(lbl, 25, Vector2(0, 82))
		btn.pressed.connect(_select_mode.bind(key))
		mode_row.add_child(btn)
		_mode_buttons[key] = btn

	_mode_desc_lbl = UIHelper.make_label("", 22, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, true)
	cfg_vbox.add_child(_mode_desc_lbl)

	# Start CTA
	_start_btn = UIHelper.make_button("Start New Puzzle", 32, Vector2(0, 108))
	_start_btn.pressed.connect(_on_start_pressed)
	cfg_vbox.add_child(_start_btn)

	# --- 5. Footer ---
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 16)
	_root_vbox.add_child(footer)
	_stats_btn.custom_minimum_size = Vector2(0, 78)
	_stats_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(_stats_btn)

	_howto_btn = UIHelper.make_button("How to Play", 24, Vector2(0, 78))
	_howto_btn.pressed.connect(_open_howto_modal)
	footer.add_child(_howto_btn)

	_settings_btn = UIHelper.make_button("Settings", 24, Vector2(0, 78))
	_settings_btn.pressed.connect(_open_settings_modal)
	footer.add_child(_settings_btn)

	# --- Modal Backdrop ---
	_build_modal_shell()


func _build_modal_shell() -> void:
	_modal_backdrop = ColorRect.new()
	_modal_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_modal_backdrop.color = Color(0, 0, 0, 0.52)
	_modal_backdrop.visible = false
	_modal_backdrop.gui_input.connect(_on_modal_backdrop_input)
	add_child(_modal_backdrop)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_modal_backdrop.add_child(center)

	_modal_panel = PanelContainer.new()
	_modal_panel.custom_minimum_size = Vector2(880, 0)
	_modal_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	center.add_child(_modal_panel)

	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 36)
	m.add_theme_constant_override("margin_right", 36)
	m.add_theme_constant_override("margin_top", 34)
	m.add_theme_constant_override("margin_bottom", 34)
	_modal_panel.add_child(m)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 22)
	m.add_child(outer)

	var top_bar := HBoxContainer.new()
	outer.add_child(top_bar)
	_modal_title = UIHelper.make_label("", 34, Color.WHITE)
	_modal_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(_modal_title)

	_modal_close_btn = UIHelper.make_button("Close", 24, Vector2(130, 68), false)
	_modal_close_btn.pressed.connect(_close_modal)
	top_bar.add_child(_modal_close_btn)
	ThemeManager.style_button(_modal_close_btn, ThemeManager.c("surface_alt"), ThemeManager.c("text_primary"), 16)

	_modal_vbox = VBoxContainer.new()
	_modal_vbox.add_theme_constant_override("separation", 16)
	outer.add_child(_modal_vbox)


func _clear_modal_body() -> void:
	for ch in _modal_vbox.get_children():
		ch.queue_free()


func _open_modal(title: String) -> void:
	_modal_title.text = title
	_modal_title.add_theme_color_override("font_color", ThemeManager.c("text_primary"))
	_modal_panel.add_theme_stylebox_override(
		"panel",
		ThemeManager.make_box(ThemeManager.c("surface"), 28, ThemeManager.c("border"), 2, 0.22)
	)
	ThemeManager.style_button(_modal_close_btn, ThemeManager.c("surface_alt"), ThemeManager.c("text_primary"), 16)
	_modal_backdrop.visible = true
	UIHelper.pop_in(_modal_panel)


func is_modal_open() -> bool:
	return _modal_backdrop != null and _modal_backdrop.visible


func close_modal_if_open() -> bool:
	if is_modal_open():
		_close_modal()
		return true
	return false


func _close_modal() -> void:
	SoundFX.play_tap()
	_modal_backdrop.visible = false


func _open_stats_modal() -> void:
	SoundFX.play_tap()
	_clear_modal_body()

	var played: int = int(SaveManager.stats.get("games_played", 0))
	var won: int = int(SaveManager.stats.get("games_won", 0))
	var rate: int = int(round(float(won) / float(maxi(1, played)) * 100.0)) if played > 0 else 0
	var best_score: int = int(SaveManager.stats.get("best_score", 0))
	var streak: int = int(SaveManager.stats.get("daily_streak", 0))

	var summary := UIHelper.make_label(
		"Games Played: %d    ·    Won: %d (%d%%)\nBest Score: %d    ·    Daily Streak: %d" % [
			played, won, rate, best_score, streak
		],
		25,
		ThemeManager.c("text_primary"),
		HORIZONTAL_ALIGNMENT_LEFT,
		true
	)
	_modal_vbox.add_child(summary)

	var best_hdr := UIHelper.make_label("BEST TIMES", 21, ThemeManager.c("text_secondary"))
	_modal_vbox.add_child(best_hdr)

	for vari in ["classic", "x_sudoku"]:
		var v_name: String = str(SudokuEngine.VARIANTS[vari]["label"])
		var parts: Array[String] = []
		for diff in ["easy", "medium", "hard", "expert"]:
			var d_name: String = str(SudokuEngine.DIFFICULTIES[diff]["label"])
			var bt: float = SaveManager.get_best_time(vari, diff)
			var bt_str: String = SaveManager.format_time(bt) if bt >= 0.0 else "--:--"
			parts.append("%s: %s" % [d_name, bt_str])
		var row_lbl := UIHelper.make_label(
			"%s — %s" % [v_name, "  |  ".join(parts)],
			22,
			ThemeManager.c("text_primary"),
			HORIZONTAL_ALIGNMENT_LEFT,
			true
		)
		_modal_vbox.add_child(row_lbl)

	_open_modal("Your Stats")


func _open_howto_modal() -> void:
	SoundFX.play_tap()
	_clear_modal_body()

	var lines: Array[String] = [
		"• Fill every row, column, and 3×3 box with digits 1 through 9 without repeating.",
		"• Diagonal X Variant: Both main diagonals must also contain 1 through 9.",
		"• Flow Streak: Consecutive right placements build your combo multiplier and chime up a pentatonic scale.",
		"• Quick Fill: Tap a number on the pad first (or toggle Quick) to quickly tap cells with that digit.",
		"• Pencil Notes: Toggle Notes to jot candidate digits; placing a solved digit auto-clears matching peer notes.",
	]
	for line in lines:
		var lbl := UIHelper.make_label(line, 24, ThemeManager.c("text_primary"), HORIZONTAL_ALIGNMENT_LEFT, true)
		_modal_vbox.add_child(lbl)

	_open_modal("How to Play")


func _open_settings_modal() -> void:
	SoundFX.play_tap()
	_clear_modal_body()

	_add_setting_toggle("Sound Effects", ThemeManager.sound_enabled, "sound")
	_add_setting_toggle("Haptic Vibration", ThemeManager.haptics_enabled, "haptics")
	_add_setting_toggle("Highlight Row, Col & Box", ThemeManager.highlight_peers, "peers")
	_add_setting_toggle("Highlight Matching Digits", ThemeManager.highlight_same_numbers, "same")
	_add_setting_toggle("Auto-Clear Peer Notes", ThemeManager.auto_clear_notes, "notes")

	_open_modal("Settings")


func _add_setting_toggle(label_txt: String, initial: bool, pref_key: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	_modal_vbox.add_child(row)

	var lbl := UIHelper.make_label(label_txt, 25, ThemeManager.c("text_primary"))
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(lbl)

	var btn := UIHelper.make_button("ON" if initial else "OFF", 24, Vector2(140, 70), false)
	var state := {"val": initial}
	_style_toggle_btn(btn, initial)
	btn.pressed.connect(_on_setting_toggled.bind(btn, state, pref_key))
	row.add_child(btn)


func _style_toggle_btn(btn: Button, on: bool) -> void:
	btn.text = "ON" if on else "OFF"
	if on:
		ThemeManager.style_button(btn, ThemeManager.c("accent"), ThemeManager.c("accent_text"), 16)
	else:
		ThemeManager.style_button(btn, ThemeManager.c("surface_alt"), ThemeManager.c("text_secondary"), 16)


func _on_setting_toggled(btn: Button, state: Dictionary, pref_key: String) -> void:
	var new_val: bool = not bool(state["val"])
	state["val"] = new_val
	match pref_key:
		"sound":
			ThemeManager.sound_enabled = new_val
			_apply_theme("")
		"haptics":
			ThemeManager.haptics_enabled = new_val
		"peers":
			ThemeManager.highlight_peers = new_val
		"same":
			ThemeManager.highlight_same_numbers = new_val
		"notes":
			ThemeManager.auto_clear_notes = new_val
	ThemeManager.save_settings()
	_style_toggle_btn(btn, new_val)
	SoundFX.play_tap()
	SoundFX.haptic(12)


func _on_resume_pressed() -> void:
	SoundFX.play_tap()
	SoundFX.haptic(15)
	resume_saved_game.emit()


func _on_daily_pressed() -> void:
	SoundFX.play_tap()
	SoundFX.haptic(18)
	start_daily_game.emit()


func _on_start_pressed() -> void:
	SoundFX.play_tap()
	SoundFX.haptic(22)
	start_new_game.emit(selected_difficulty, selected_variant, selected_mode)


func _on_modal_backdrop_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		_close_modal()


func _select_difficulty(key: String) -> void:
	SoundFX.play_tap()
	SoundFX.haptic(10)
	selected_difficulty = key
	_update_best_time_hint()
	_apply_theme("")


func _select_variant(key: String) -> void:
	SoundFX.play_tap()
	SoundFX.haptic(10)
	selected_variant = key
	_update_best_time_hint()
	_apply_theme("")


func _select_mode(key: String) -> void:
	SoundFX.play_tap()
	SoundFX.haptic(10)
	selected_mode = key
	_apply_theme("")


func _toggle_sound() -> void:
	ThemeManager.sound_enabled = not ThemeManager.sound_enabled
	ThemeManager.save_settings()
	SoundFX.play_tap()
	_apply_theme("")


func _cycle_theme() -> void:
	SoundFX.play_tap()
	SoundFX.haptic(12)
	ThemeManager.cycle_theme()


func _update_best_time_hint() -> void:
	var bt: float = SaveManager.get_best_time(selected_variant, selected_difficulty)
	if bt >= 0.0:
		_diff_best_lbl.text = "Best: %s" % SaveManager.format_time(bt)
	else:
		var clues: int = int(SudokuEngine.DIFFICULTIES[selected_difficulty]["target_clues"])
		if selected_variant == "x_sudoku":
			clues = maxi(21, clues - 2)
		_diff_best_lbl.text = "~%d clues" % clues

	_variant_desc_lbl.text = str(SudokuEngine.VARIANTS[selected_variant]["desc"])
	_mode_desc_lbl.text = str(SudokuEngine.MODES[selected_mode]["desc"])


func _apply_theme(_id: String) -> void:
	if not is_inside_tree():
		return

	_bg.color = ThemeManager.c("bg")

	# Header
	_emblem_panel.add_theme_stylebox_override(
		"panel",
		ThemeManager.make_box(ThemeManager.c("accent"), 24, Color.TRANSPARENT, 0, 0.10)
	)
	_emblem_lbl.add_theme_color_override("font_color", ThemeManager.c("accent_text"))
	_title_lbl.add_theme_color_override("font_color", ThemeManager.c("text_primary"))
	_subtitle_lbl.add_theme_color_override("font_color", ThemeManager.c("text_secondary"))

	var theme_name: String = str(ThemeManager.get_theme()["name"]).split(" ")[0]
	_theme_btn.text = theme_name
	_sound_btn.text = "SFX" if ThemeManager.sound_enabled else "Mute"

	ThemeManager.style_button(_stats_btn, Color.TRANSPARENT, ThemeManager.c("text_secondary"), 20)
	ThemeManager.style_button(
		_sound_btn,
		ThemeManager.c("surface") if ThemeManager.sound_enabled else ThemeManager.c("surface_alt"),
		ThemeManager.c("text_primary") if ThemeManager.sound_enabled else ThemeManager.c("text_muted"),
		18,
		ThemeManager.c("border"),
		2
	)
	ThemeManager.style_button(_theme_btn, ThemeManager.c("accent_soft"), ThemeManager.c("accent"), 18)

	# Resume card
	_resume_panel.add_theme_stylebox_override(
		"panel",
		ThemeManager.make_box(ThemeManager.c("surface"), 26, ThemeManager.c("accent"), 2, 0.08)
	)
	_resume_title_lbl.add_theme_color_override("font_color", ThemeManager.c("text_primary"))
	_resume_meta_lbl.add_theme_color_override("font_color", ThemeManager.c("text_secondary"))
	ThemeManager.style_button(_resume_btn, ThemeManager.c("accent"), ThemeManager.c("accent_text"), 20)

	# Daily card
	_daily_panel.add_theme_stylebox_override(
		"panel",
		ThemeManager.make_box(ThemeManager.c("surface"), 26, Color.TRANSPARENT, 0, 0.05)
	)
	_daily_title_lbl.add_theme_color_override("font_color", ThemeManager.c("text_primary"))
	_daily_sub_lbl.add_theme_color_override("font_color", ThemeManager.c("text_secondary"))
	_daily_streak_lbl.add_theme_color_override("font_color", ThemeManager.c("secondary"))
	if SaveManager.is_daily_completed_today():
		ThemeManager.style_button(_daily_btn, ThemeManager.c("success_soft"), ThemeManager.c("success"), 20)
	else:
		ThemeManager.style_button(_daily_btn, ThemeManager.c("secondary"), ThemeManager.c("accent_text"), 20)

	# Config card
	_config_panel.add_theme_stylebox_override(
		"panel",
		ThemeManager.make_box(ThemeManager.c("surface"), 28, Color.TRANSPARENT, 0, 0.05)
	)
	_config_header_lbl.add_theme_color_override("font_color", ThemeManager.c("text_primary"))
	_diff_header_lbl.add_theme_color_override("font_color", ThemeManager.c("text_secondary"))
	_diff_best_lbl.add_theme_color_override("font_color", ThemeManager.c("accent"))
	_variant_header_lbl.add_theme_color_override("font_color", ThemeManager.c("text_secondary"))
	_variant_desc_lbl.add_theme_color_override("font_color", ThemeManager.c("text_secondary"))
	_mode_header_lbl.add_theme_color_override("font_color", ThemeManager.c("text_secondary"))
	_mode_desc_lbl.add_theme_color_override("font_color", ThemeManager.c("text_secondary"))

	for key in _diff_buttons.keys():
		var b: Button = _diff_buttons[key]
		if key == selected_difficulty:
			ThemeManager.style_button(b, ThemeManager.c("accent"), ThemeManager.c("accent_text"), 18)
		else:
			ThemeManager.style_button(b, ThemeManager.c("surface_alt"), ThemeManager.c("text_primary"), 18)

	for key in _variant_buttons.keys():
		var b: Button = _variant_buttons[key]
		if key == selected_variant:
			ThemeManager.style_button(b, ThemeManager.c("accent_soft"), ThemeManager.c("accent"), 18, ThemeManager.c("accent"), 2)
		else:
			ThemeManager.style_button(b, ThemeManager.c("surface_alt"), ThemeManager.c("text_primary"), 18)

	for key in _mode_buttons.keys():
		var b: Button = _mode_buttons[key]
		if key == selected_mode:
			ThemeManager.style_button(b, ThemeManager.c("accent_soft"), ThemeManager.c("accent"), 18, ThemeManager.c("accent"), 2)
		else:
			ThemeManager.style_button(b, ThemeManager.c("surface_alt"), ThemeManager.c("text_primary"), 18)

	ThemeManager.style_button(_start_btn, ThemeManager.c("accent"), ThemeManager.c("accent_text"), 24)
	ThemeManager.style_button(_howto_btn, Color.TRANSPARENT, ThemeManager.c("text_secondary"), 20)
	ThemeManager.style_button(_settings_btn, Color.TRANSPARENT, ThemeManager.c("text_secondary"), 20)
