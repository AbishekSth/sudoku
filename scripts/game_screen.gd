class_name GameScreen
extends Control

signal request_home

var difficulty: String = "medium"
var variant: String = "classic"
var mode: String = "standard"
var is_daily: bool = false
var daily_date: String = ""

var puzzle: Array[int] = []
var solution: Array[int] = []
var board: Array[int] = []
var given: Array[bool] = []
var hinted: Array[bool] = []
var notes: Array[int] = []

var elapsed_sec: float = 0.0
var mistakes: int = 0
var max_mistakes: int = 3
var streak: int = 0
var best_streak: int = 0
var score: int = 0
var hints_used: int = 0

var notes_mode: bool = false
var lock_mode: bool = false
var locked_digit: int = 0
var selected_idx: int = -1
var is_paused: bool = false
var is_finished: bool = false

var _undo_stack: Array[Dictionary] = []
var _done_rows: Array[bool] = []
var _done_cols: Array[bool] = []
var _done_boxes: Array[bool] = []
var _done_diags: Array[bool] = []

# UI nodes
var _bg: ColorRect
var _safe_margin: MarginContainer
var _main_vbox: VBoxContainer

var _home_btn: Button
var _attr_badge: Label
var _theme_btn: Button
var _pause_btn: Button

var _metrics_panel: PanelContainer
var _lives_lbl: Label
var _score_lbl: Label
var _timer_lbl: Label

var _toast_panel: PanelContainer
var _toast_lbl: Label
var _toast_timer: float = 0.0

var _board_view: BoardView

var _undo_btn: Button
var _erase_btn: Button
var _notes_btn: Button
var _lock_btn: Button
var _hint_btn: Button

var _num_buttons: Array[Button] = []
var _num_main_lbls: Array[Label] = []
var _num_sub_lbls: Array[Label] = []

var _confetti: ConfettiOverlay

# Overlay modal
var _overlay_backdrop: ColorRect
var _overlay_panel: PanelContainer
var _overlay_title: Label
var _overlay_body: Label
var _overlay_btn_vbox: VBoxContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_init_unit_trackers()
	_build_ui()
	ThemeManager.theme_changed.connect(_apply_theme)
	get_viewport().size_changed.connect(_on_viewport_resized)
	_apply_theme("")


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		if not is_finished and board.size() == 81:
			_save_progress()


func _on_viewport_resized() -> void:
	if is_instance_valid(_safe_margin):
		UIHelper.apply_safe_margins(_safe_margin, 32, 26, 28)


func _init_unit_trackers() -> void:
	_done_rows.resize(9)
	_done_rows.fill(false)
	_done_cols.resize(9)
	_done_cols.fill(false)
	_done_boxes.resize(9)
	_done_boxes.fill(false)
	_done_diags.resize(2)
	_done_diags.fill(false)


func start_new_puzzle(p_diff: String, p_variant: String, p_mode: String, p_is_daily: bool = false) -> void:
	difficulty = p_diff
	variant = p_variant
	mode = p_mode
	is_daily = p_is_daily
	daily_date = SaveManager.get_today_date_str() if p_is_daily else ""

	var seed_val: int = SudokuEngine.get_daily_seed(daily_date) if p_is_daily else 0
	var generated: Dictionary = SudokuEngine.generate_puzzle(difficulty, variant, seed_val)

	puzzle = generated["puzzle"]
	solution = generated["solution"]
	board = puzzle.duplicate()

	given.resize(81)
	hinted.resize(81)
	notes.resize(81)
	for i in range(81):
		given[i] = (puzzle[i] != 0)
		hinted[i] = false
		notes[i] = 0

	elapsed_sec = 0.0
	mistakes = 0
	max_mistakes = int(SudokuEngine.MODES.get(mode, SudokuEngine.MODES["standard"])["max_mistakes"])
	streak = 0
	best_streak = 0
	score = 0
	hints_used = 0
	notes_mode = false
	lock_mode = false
	locked_digit = 0
	selected_idx = -1
	is_paused = false
	is_finished = false
	_undo_stack.clear()

	_sync_completed_units_silent()
	SaveManager.record_game_started(difficulty, variant, mode)
	_refresh_all_ui()
	_save_progress()

	var d_name: String = str(SudokuEngine.DIFFICULTIES[difficulty]["label"])
	var v_name: String = str(SudokuEngine.VARIANTS[variant]["label"])
	_show_toast("%s %s — Ready!" % [d_name, v_name], ThemeManager.c("accent"), 2.2)


func load_saved_puzzle(data: Dictionary) -> bool:
	if not data.has("puzzle") or not data.has("solution") or not data.has("board"):
		return false

	difficulty = str(data.get("difficulty", "medium"))
	variant = str(data.get("variant", "classic"))
	mode = str(data.get("mode", "standard"))
	is_daily = bool(data.get("is_daily", false))
	daily_date = str(data.get("daily_date", ""))

	puzzle = _to_int_array(data.get("puzzle", []))
	solution = _to_int_array(data.get("solution", []))
	board = _to_int_array(data.get("board", []))
	given = _to_bool_array(data.get("given", []))
	hinted = _to_bool_array(data.get("hinted", []))
	notes = _to_int_array(data.get("notes", []))

	if puzzle.size() != 81 or solution.size() != 81 or board.size() != 81 or given.size() != 81 or hinted.size() != 81 or notes.size() != 81:
		return false

	elapsed_sec = float(data.get("elapsed_sec", 0.0))
	mistakes = int(data.get("mistakes", 0))
	max_mistakes = int(data.get("max_mistakes", 3))
	streak = int(data.get("streak", 0))
	best_streak = int(data.get("best_streak", 0))
	score = int(data.get("score", 0))
	hints_used = int(data.get("hints_used", 0))

	notes_mode = false
	lock_mode = false
	locked_digit = 0
	selected_idx = -1
	is_paused = false
	is_finished = false
	_undo_stack.clear()

	_sync_completed_units_silent()
	_refresh_all_ui()
	_show_toast("Welcome back!", ThemeManager.c("accent"), 1.8)
	return true


func _to_int_array(raw: Array) -> Array[int]:
	var res: Array[int] = []
	res.resize(raw.size())
	for i in range(raw.size()):
		res[i] = int(raw[i])
	return res


func _to_bool_array(raw: Array) -> Array[bool]:
	var res: Array[bool] = []
	res.resize(raw.size())
	for i in range(raw.size()):
		res[i] = bool(raw[i])
	return res


func _build_ui() -> void:
	_bg = ColorRect.new()
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_bg)

	_safe_margin = MarginContainer.new()
	_safe_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_safe_margin)
	UIHelper.apply_safe_margins(_safe_margin, 32, 26, 28)

	_main_vbox = VBoxContainer.new()
	_main_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_main_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_main_vbox.add_theme_constant_override("separation", 18)
	_safe_margin.add_child(_main_vbox)

	# --- 1. Top Nav Bar ---
	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 12)
	_main_vbox.add_child(top_bar)

	_home_btn = UIHelper.make_button("‹ Menu", 26, Vector2(130, 74), false)
	_home_btn.pressed.connect(_on_home_pressed)
	top_bar.add_child(_home_btn)

	_attr_badge = UIHelper.make_label("", 25, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	_attr_badge.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(_attr_badge)

	_theme_btn = UIHelper.make_button("Theme", 23, Vector2(124, 74), false)
	_theme_btn.pressed.connect(_on_theme_pressed)
	top_bar.add_child(_theme_btn)
	_theme_btn.visible = false

	_pause_btn = UIHelper.make_button("Pause", 23, Vector2(124, 74), false)
	_pause_btn.pressed.connect(_toggle_pause)
	top_bar.add_child(_pause_btn)

	# --- 2. Metrics Bar ---
	var m_card: Dictionary = UIHelper.make_card(24, 14)
	_metrics_panel = m_card["panel"]
	var m_margin: MarginContainer = m_card["margin"]
	_main_vbox.add_child(_metrics_panel)

	var m_row := HBoxContainer.new()
	m_row.add_theme_constant_override("separation", 12)
	m_margin.add_child(m_row)

	_lives_lbl = UIHelper.make_label("Lives: 3/3", 24, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT)
	_lives_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m_row.add_child(_lives_lbl)

	_score_lbl = UIHelper.make_label("Score: 0", 24, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	_score_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m_row.add_child(_score_lbl)

	_timer_lbl = UIHelper.make_label("00:00", 26, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT)
	_timer_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m_row.add_child(_timer_lbl)

	var top_space := Control.new()
	top_space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_main_vbox.add_child(top_space)

	# --- 3. Toast Slot (fixed height prevents layout shift) ---
	var toast_slot := CenterContainer.new()
	toast_slot.custom_minimum_size = Vector2(0, 56)
	_main_vbox.add_child(toast_slot)

	_toast_panel = PanelContainer.new()
	_toast_panel.visible = false
	toast_slot.add_child(_toast_panel)

	var tm := MarginContainer.new()
	tm.add_theme_constant_override("margin_left", 24)
	tm.add_theme_constant_override("margin_right", 24)
	tm.add_theme_constant_override("margin_top", 8)
	tm.add_theme_constant_override("margin_bottom", 8)
	_toast_panel.add_child(tm)

	_toast_lbl = UIHelper.make_label("", 22, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	tm.add_child(_toast_lbl)

	# --- 4. BoardView ---
	_board_view = BoardView.new()
	_board_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_board_view.size_flags_vertical = Control.SIZE_FILL
	_board_view.custom_minimum_size = Vector2(520, 520)
	_board_view.cell_tapped.connect(_on_cell_tapped)
	_main_vbox.add_child(_board_view)
	_board_view.resized.connect(_fit_board)

	# --- 5. Action Toolbar ---
	var actions_row := HBoxContainer.new()
	actions_row.add_theme_constant_override("separation", 12)
	_main_vbox.add_child(actions_row)

	_undo_btn = UIHelper.make_button("Undo", 23, Vector2(0, 86))
	_undo_btn.pressed.connect(_on_undo)
	actions_row.add_child(_undo_btn)

	_erase_btn = UIHelper.make_button("Erase", 23, Vector2(0, 86))
	_erase_btn.pressed.connect(_on_erase)
	actions_row.add_child(_erase_btn)

	_notes_btn = UIHelper.make_button("Notes", 23, Vector2(0, 86))
	_notes_btn.pressed.connect(_on_toggle_notes)
	actions_row.add_child(_notes_btn)

	_lock_btn = UIHelper.make_button("Quick", 23, Vector2(0, 86))
	_lock_btn.pressed.connect(_on_toggle_lock)
	actions_row.add_child(_lock_btn)

	_hint_btn = UIHelper.make_button("Hint", 23, Vector2(0, 86))
	_hint_btn.pressed.connect(_on_hint)
	actions_row.add_child(_hint_btn)
	_set_tool_icons()

	# --- 6. Number Pad (1-9) ---
	var pad_row := HBoxContainer.new()
	pad_row.add_theme_constant_override("separation", 10)
	_main_vbox.add_child(pad_row)

	for d in range(1, 10):
		var btn := UIHelper.make_button("", 36, Vector2(0, 138))
		btn.pressed.connect(_on_digit_pressed.bind(d))
		pad_row.add_child(btn)
		_num_buttons.append(btn)

		var inner := VBoxContainer.new()
		inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		inner.alignment = BoxContainer.ALIGNMENT_CENTER
		inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_theme_constant_override("separation", 2)
		btn.add_child(inner)

		var main_l := UIHelper.make_label(str(d), 44, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
		main_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sub_l := UIHelper.make_label("9", 18, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
		sub_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(main_l)
		inner.add_child(sub_l)
		_num_main_lbls.append(main_l)
		_num_sub_lbls.append(sub_l)

	var bottom_space := Control.new()
	bottom_space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_main_vbox.add_child(bottom_space)

	# --- 7. Confetti & Overlay Modal ---
	_confetti = ConfettiOverlay.new()
	_confetti.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_confetti)

	_build_overlay_modal()


func _build_overlay_modal() -> void:
	_overlay_backdrop = ColorRect.new()
	_overlay_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay_backdrop.color = Color(0, 0, 0, 0.54)
	_overlay_backdrop.visible = false
	add_child(_overlay_backdrop)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay_backdrop.add_child(center)

	_overlay_panel = PanelContainer.new()
	_overlay_panel.custom_minimum_size = Vector2(820, 0)
	center.add_child(_overlay_panel)

	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 40)
	m.add_theme_constant_override("margin_right", 40)
	m.add_theme_constant_override("margin_top", 38)
	m.add_theme_constant_override("margin_bottom", 38)
	_overlay_panel.add_child(m)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 22)
	m.add_child(vbox)

	_overlay_title = UIHelper.make_label("", 38, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	vbox.add_child(_overlay_title)

	_overlay_body = UIHelper.make_label("", 25, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, true)
	vbox.add_child(_overlay_body)

	_overlay_btn_vbox = VBoxContainer.new()
	_overlay_btn_vbox.add_theme_constant_override("separation", 14)
	vbox.add_child(_overlay_btn_vbox)


func _process(delta: float) -> void:
	if not visible:
		return
	if not is_paused and not is_finished:
		elapsed_sec += delta
		_timer_lbl.text = SaveManager.format_time(elapsed_sec)

	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			_toast_panel.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if not visible or is_paused or is_finished:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var kev := event as InputEventKey
		var keycode: int = kev.keycode
		if keycode >= KEY_1 and keycode <= KEY_9:
			_on_digit_pressed(keycode - KEY_0)
			get_viewport().set_input_as_handled()
		elif keycode >= KEY_KP_1 and keycode <= KEY_KP_9:
			_on_digit_pressed(keycode - KEY_KP_0)
			get_viewport().set_input_as_handled()
		elif keycode == KEY_BACKSPACE or keycode == KEY_DELETE:
			_on_erase()
			get_viewport().set_input_as_handled()
		elif keycode == KEY_N:
			_on_toggle_notes()
			get_viewport().set_input_as_handled()
		elif keycode == KEY_Z:
			_on_undo()
			get_viewport().set_input_as_handled()
		elif keycode == KEY_H:
			_on_hint()
			get_viewport().set_input_as_handled()
		elif selected_idx >= 0:
			var r: int = int(selected_idx / 9.0)
			var c: int = selected_idx % 9
			if keycode == KEY_LEFT:
				selected_idx = r * 9 + ((c + 8) % 9)
				_refresh_board_selection()
			elif keycode == KEY_RIGHT:
				selected_idx = r * 9 + ((c + 1) % 9)
				_refresh_board_selection()
			elif keycode == KEY_UP:
				selected_idx = ((r + 8) % 9) * 9 + c
				_refresh_board_selection()
			elif keycode == KEY_DOWN:
				selected_idx = ((r + 1) % 9) * 9 + c
				_refresh_board_selection()


func _on_cell_tapped(idx: int) -> void:
	if is_paused or is_finished:
		return

	selected_idx = idx
	_board_view.selected_idx = idx

	if lock_mode and locked_digit > 0:
		_apply_digit_to_cell(idx, locked_digit)
		return

	SoundFX.play_tap()
	SoundFX.haptic(8)
	_board_view.queue_redraw()


func _on_digit_pressed(d: int) -> void:
	if is_paused or is_finished:
		return

	if lock_mode:
		if locked_digit == d:
			locked_digit = 0
			_show_toast("Quick Fill cleared", ThemeManager.c("text_secondary"), 1.2)
		else:
			locked_digit = d
			_show_toast("Quick Fill: %d locked" % d, ThemeManager.c("accent"), 1.8)
		SoundFX.play_tap()
		SoundFX.haptic(10)
		_refresh_board_selection()
		_update_pad_and_tools_style()
		return

	if selected_idx < 0:
		# Quality-of-life: tapping a number with no cell selected locks it softly via Quick Fill highlight
		locked_digit = d
		lock_mode = true
		SoundFX.play_tap()
		_show_toast("Quick Fill: %d selected" % d, ThemeManager.c("accent"), 1.8)
		_refresh_board_selection()
		_update_pad_and_tools_style()
		return

	_apply_digit_to_cell(selected_idx, d)


func _apply_digit_to_cell(idx: int, d: int) -> void:
	if given[idx]:
		SoundFX.play_tap()
		_board_view.queue_redraw()
		return

	# If cell already has the correct final digit, ignore accidental overwrite
	if board[idx] == solution[idx] and board[idx] != 0:
		SoundFX.play_tap()
		_board_view.queue_redraw()
		return

	if notes_mode:
		# Don't add notes over an already filled cell unless erased first
		if board[idx] != 0:
			_push_undo(idx)
			board[idx] = 0
		else:
			_push_undo(idx)
		notes[idx] ^= (1 << d)
		SoundFX.play_note()
		SoundFX.haptic(8)
		_board_view.refresh_conflicts()
		_save_progress()
		return

	# Normal digit placement
	if board[idx] == d:
		# Tapping same digit toggles it off
		_push_undo(idx)
		board[idx] = 0
		SoundFX.play_erase()
		_board_view.refresh_conflicts()
		_update_number_counts()
		_save_progress()
		return

	_push_undo(idx)
	board[idx] = d
	notes[idx] = 0

	var is_correct: bool = (d == solution[idx])
	if is_correct:
		streak += 1
		best_streak = maxi(best_streak, streak)

		var base_pts: float = float(SudokuEngine.DIFFICULTIES.get(difficulty, {}).get("base_points", 80))
		var mult: float = minf(3.0, 1.0 + float(streak - 1) * 0.25)
		if mode == "blitz":
			mult *= 1.5
		var gained: int = int(round(base_pts * mult))
		score += gained

		if ThemeManager.auto_clear_notes:
			_clear_peer_notes(idx, d)

		SoundFX.play_place(streak)
		SoundFX.haptic(16)
		_board_view.trigger_pop(idx)
		_board_view.refresh_conflicts()

		_check_unit_completions(idx)
		_update_metrics_labels()
		_update_number_counts()

		if streak >= 3 and _toast_timer <= 0.0:
			_show_toast("×%d Flow! +%d" % [streak, gained], ThemeManager.c("accent"), 1.3)

		if SudokuEngine.is_board_solved(board, solution):
			_handle_victory()
		else:
			_save_progress()
	else:
		streak = 0
		mistakes += 1
		SoundFX.play_error()
		SoundFX.haptic(45)
		_board_view.trigger_shake(idx)
		_board_view.refresh_conflicts()
		_update_metrics_labels()
		_update_number_counts()

		if max_mistakes > 0 and mistakes >= max_mistakes:
			_handle_game_over()
		else:
			_show_toast("Oops — conflict or mismatch", ThemeManager.c("error"), 1.5)
			_save_progress()


func _clear_peer_notes(idx: int, d: int) -> void:
	var bit_inv: int = ~(1 << d)
	var is_x: bool = (variant == "x_sudoku")
	for i in range(81):
		if notes[i] != 0 and SudokuEngine.are_peers(idx, i, is_x):
			notes[i] &= bit_inv


func _push_undo(idx: int) -> void:
	# Save snapshot of changed cell + peer notes if auto-clear might modify them
	var peer_notes_backup: Dictionary = {}
	var is_x: bool = (variant == "x_sudoku")
	for i in range(81):
		if i == idx or SudokuEngine.are_peers(idx, i, is_x):
			peer_notes_backup[i] = notes[i]
	_undo_stack.append({
		"idx": idx,
		"val": board[idx],
		"peer_notes": peer_notes_backup,
	})
	if _undo_stack.size() > 120:
		_undo_stack.pop_front()


func _on_undo() -> void:
	if is_paused or is_finished or _undo_stack.is_empty():
		return
	var entry: Dictionary = _undo_stack.pop_back()
	var idx: int = int(entry["idx"])
	board[idx] = int(entry["val"])
	var pnotes: Dictionary = entry["peer_notes"]
	for k in pnotes.keys():
		notes[int(k)] = int(pnotes[k])

	selected_idx = idx
	_board_view.selected_idx = idx
	SoundFX.play_erase()
	SoundFX.haptic(10)
	_board_view.refresh_conflicts()
	_update_number_counts()
	_save_progress()


func _on_erase() -> void:
	if is_paused or is_finished or selected_idx < 0:
		return
	var idx: int = selected_idx
	if given[idx]:
		SoundFX.play_tap()
		return
	if board[idx] == solution[idx] and board[idx] != 0:
		_show_toast("Solved cell is locked", ThemeManager.c("text_secondary"), 1.2)
		return
	if board[idx] == 0 and notes[idx] == 0:
		return

	_push_undo(idx)
	board[idx] = 0
	notes[idx] = 0
	SoundFX.play_erase()
	SoundFX.haptic(10)
	_board_view.refresh_conflicts()
	_update_number_counts()
	_save_progress()


func _on_toggle_notes() -> void:
	if is_paused or is_finished:
		return
	notes_mode = not notes_mode
	SoundFX.play_tap()
	SoundFX.haptic(10)
	_update_pad_and_tools_style()
	_show_toast("Pencil Notes ON" if notes_mode else "Pencil Notes OFF", ThemeManager.c("accent"), 1.2)


func _on_toggle_lock() -> void:
	if is_paused or is_finished:
		return
	lock_mode = not lock_mode
	if not lock_mode:
		locked_digit = 0
		_show_toast("Quick Fill OFF", ThemeManager.c("text_secondary"), 1.2)
	else:
		if selected_idx >= 0 and board[selected_idx] > 0:
			locked_digit = board[selected_idx]
			_show_toast("Quick Fill: %d locked" % locked_digit, ThemeManager.c("accent"), 1.6)
		else:
			_show_toast("Quick Fill ON — pick a digit", ThemeManager.c("accent"), 1.6)
	SoundFX.play_tap()
	SoundFX.haptic(10)
	_refresh_board_selection()
	_update_pad_and_tools_style()


func _on_hint() -> void:
	if is_paused or is_finished:
		return
	var is_x: bool = (variant == "x_sudoku")
	var h: Dictionary = SudokuEngine.find_hint(board, solution, is_x)
	if h.is_empty():
		return

	var idx: int = int(h["idx"])
	var val: int = int(h["value"])
	var reason: String = str(h["reason"])

	_push_undo(idx)
	board[idx] = val
	notes[idx] = 0
	hinted[idx] = true
	hints_used += 1
	streak = 0

	if ThemeManager.auto_clear_notes:
		_clear_peer_notes(idx, val)

	selected_idx = idx
	_board_view.selected_idx = idx
	SoundFX.play_place(3)
	SoundFX.haptic(20)
	_board_view.trigger_pop(idx)
	_board_view.refresh_conflicts()
	_check_unit_completions(idx)
	_update_metrics_labels()
	_update_number_counts()
	_show_toast("Hint: %s" % reason, ThemeManager.c("success"), 2.8)

	if SudokuEngine.is_board_solved(board, solution):
		_handle_victory()
	else:
		_save_progress()


func _sync_completed_units_silent() -> void:
	_init_unit_trackers()
	var is_x: bool = (variant == "x_sudoku")
	var units: Dictionary = SudokuEngine.get_completed_units(board, is_x)
	for r in units["rows"]:
		_done_rows[int(r)] = true
	for c in units["cols"]:
		_done_cols[int(c)] = true
	for b in units["boxes"]:
		_done_boxes[int(b)] = true
	for d in units["diags"]:
		_done_diags[int(d)] = true


func _check_unit_completions(_placed_idx: int) -> void:
	var is_x: bool = (variant == "x_sudoku")
	var units: Dictionary = SudokuEngine.get_completed_units(board, is_x)
	var celebrated := false
	var ripple_col: Color = ThemeManager.c("success_soft")

	for r_var in units["rows"]:
		var r: int = int(r_var)
		if not _done_rows[r]:
			_done_rows[r] = true
			var cells: Array[int] = []
			for c in range(9):
				cells.append(r * 9 + c)
			_board_view.trigger_ripple(cells, ripple_col)
			score += 150
			if not celebrated:
				celebrated = true
				SoundFX.play_unit_complete()
				_show_toast("Row %d Complete! +150" % (r + 1), ThemeManager.c("success"), 2.0)

	for c_var in units["cols"]:
		var c: int = int(c_var)
		if not _done_cols[c]:
			_done_cols[c] = true
			var cells: Array[int] = []
			for r in range(9):
				cells.append(r * 9 + c)
			_board_view.trigger_ripple(cells, ripple_col)
			score += 150
			if not celebrated:
				celebrated = true
				SoundFX.play_unit_complete()
				_show_toast("Column %d Complete! +150" % (c + 1), ThemeManager.c("success"), 2.0)

	for b_var in units["boxes"]:
		var b: int = int(b_var)
		if not _done_boxes[b]:
			_done_boxes[b] = true
			var br: int = int(b / 3.0) * 3
			var bc: int = (b % 3) * 3
			var cells: Array[int] = []
			for dr in range(3):
				for dc in range(3):
					cells.append((br + dr) * 9 + (bc + dc))
			_board_view.trigger_ripple(cells, ripple_col)
			score += 150
			if not celebrated:
				celebrated = true
				SoundFX.play_unit_complete()
				_show_toast("Box Complete! +150", ThemeManager.c("success"), 2.0)

	for d_var in units["diags"]:
		var d_idx: int = int(d_var)
		if not _done_diags[d_idx]:
			_done_diags[d_idx] = true
			var cells: Array[int] = []
			for i in range(9):
				cells.append(i * 9 + i if d_idx == 0 else i * 9 + (8 - i))
			_board_view.trigger_ripple(cells, ripple_col)
			score += 200
			if not celebrated:
				celebrated = true
				SoundFX.play_unit_complete()
				_show_toast("Diagonal Complete! +200", ThemeManager.c("success"), 2.0)


func _handle_victory() -> void:
	is_finished = true
	var time_bonus: int = maxi(0, int(600.0 - elapsed_sec))
	score += time_bonus
	var clean_bonus: int = 250 if mistakes == 0 else 0
	score += clean_bonus

	SaveManager.clear_saved_game()
	var is_best: bool = SaveManager.record_game_won(difficulty, variant, elapsed_sec, score, is_daily, daily_date)

	SoundFX.play_win()
	SoundFX.haptic(60)
	_confetti.burst()

	var all_cells: Array[int] = []
	for i in range(81):
		all_cells.append(i)
	_board_view.trigger_ripple(all_cells, ThemeManager.c("accent_soft"))

	var title := "New Best Time!" if is_best else "Puzzle Solved!"
	var body := (
		"Time: %s\n" % SaveManager.format_time(elapsed_sec)
		+ "Score: %d  (Time +%d%s)\n" % [score, time_bonus, ", Flawless +250" if clean_bonus > 0 else ""]
		+ "Mistakes: %d   ·   Best Flow: ×%d\n" % [mistakes, best_streak]
		+ "Hints Used: %d" % hints_used
	)
	_show_overlay(title, body, [
		{"label": "Play Another", "primary": true, "cb": _on_victory_play_another},
		{"label": "Back to Home", "primary": false, "cb": _on_victory_home},
	])


func _handle_game_over() -> void:
	is_finished = true
	_show_overlay(
		"Out of Lives",
		"You reached %d mistakes.\nWant a second chance or a fresh board?" % max_mistakes,
		[
			{"label": "Second Chance (+1 Life)", "primary": true, "cb": _on_second_chance},
			{"label": "New Puzzle", "primary": false, "cb": _on_gameover_new_puzzle},
			{"label": "Back to Home", "primary": false, "cb": _on_gameover_home},
		]
	)


func _toggle_pause() -> void:
	if is_finished:
		return
	SoundFX.play_tap()
	is_paused = not is_paused
	_board_view.is_obscured = is_paused
	_board_view.queue_redraw()
	if is_paused:
		_save_progress()
		_show_overlay(
			"Game Paused",
			"Take a breather. Your progress is safe.",
			[
				{"label": "Resume Game", "primary": true, "cb": _toggle_pause},
				{"label": "Restart Same Puzzle", "primary": false, "cb": _on_pause_restart},
				{"label": "Save & Home", "primary": false, "cb": _on_pause_home},
			]
		)
	else:
		_close_overlay()


func _on_theme_pressed() -> void:
	SoundFX.play_tap()
	ThemeManager.cycle_theme()


func _on_victory_play_another() -> void:
	_close_overlay()
	_confetti.stop()
	start_new_puzzle(difficulty, variant, mode, false)


func _on_victory_home() -> void:
	_close_overlay()
	_confetti.stop()
	request_home.emit()


func _on_second_chance() -> void:
	_close_overlay()
	is_finished = false
	max_mistakes += 1
	_update_metrics_labels()
	_save_progress()
	_show_toast("Back in! Stay focused", ThemeManager.c("accent"), 1.6)


func _on_gameover_new_puzzle() -> void:
	_close_overlay()
	start_new_puzzle(difficulty, variant, mode, is_daily)


func _on_gameover_home() -> void:
	_close_overlay()
	SaveManager.clear_saved_game()
	request_home.emit()


func _on_pause_restart() -> void:
	_close_overlay()
	_restart_current_puzzle()


func _on_pause_home() -> void:
	_close_overlay()
	is_paused = false
	_board_view.is_obscured = false
	_save_progress()
	request_home.emit()


func _restart_current_puzzle() -> void:
	board = puzzle.duplicate()
	for i in range(81):
		hinted[i] = false
		notes[i] = 0
	elapsed_sec = 0.0
	mistakes = 0
	max_mistakes = int(SudokuEngine.MODES.get(mode, SudokuEngine.MODES["standard"])["max_mistakes"])
	streak = 0
	best_streak = 0
	score = 0
	hints_used = 0
	selected_idx = -1
	is_paused = false
	is_finished = false
	_board_view.is_obscured = false
	_undo_stack.clear()
	_sync_completed_units_silent()
	_refresh_all_ui()
	_save_progress()


func _on_home_pressed() -> void:
	SoundFX.play_tap()
	SoundFX.haptic(12)
	if not is_finished:
		_save_progress()
	request_home.emit()


func _save_progress() -> void:
	if is_finished or board.size() != 81:
		return
	SaveManager.save_game({
		"difficulty": difficulty,
		"variant": variant,
		"mode": mode,
		"is_daily": is_daily,
		"daily_date": daily_date,
		"puzzle": puzzle,
		"solution": solution,
		"board": board,
		"given": given,
		"hinted": hinted,
		"notes": notes,
		"elapsed_sec": elapsed_sec,
		"mistakes": mistakes,
		"max_mistakes": max_mistakes,
		"streak": streak,
		"best_streak": best_streak,
		"score": score,
		"hints_used": hints_used,
	})


func _refresh_all_ui() -> void:
	var d_lbl: String = str(SudokuEngine.DIFFICULTIES.get(difficulty, {}).get("label", difficulty))
	var v_lbl: String = "X-Sudoku" if variant == "x_sudoku" else "Classic"
	var suffix: String = " · Daily" if is_daily else (" · Zen" if mode == "zen" else (" · Blitz" if mode == "blitz" else ""))
	_attr_badge.text = "%s · %s%s" % [d_lbl, v_lbl, suffix]

	_board_view.selected_idx = selected_idx
	_board_view.active_digit_highlight = locked_digit if lock_mode else 0
	_board_view.is_obscured = is_paused
	_board_view.set_board_data(board, solution, given, hinted, notes, variant == "x_sudoku")

	_update_metrics_labels()
	_update_number_counts()
	_update_pad_and_tools_style()


func _refresh_board_selection() -> void:
	_board_view.selected_idx = selected_idx
	_board_view.active_digit_highlight = locked_digit if lock_mode else 0
	_board_view.queue_redraw()


func _update_metrics_labels() -> void:
	if max_mistakes > 0:
		_lives_lbl.text = "Mistakes: %d/%d" % [mistakes, max_mistakes]
	else:
		_lives_lbl.text = "Zen Mode · ∞"

	if streak >= 2:
		_score_lbl.text = "%d pts · ×%d" % [score, streak]
	else:
		_score_lbl.text = "%d pts" % score

	_timer_lbl.text = SaveManager.format_time(elapsed_sec)


func _update_number_counts() -> void:
	var counts: Array[int] = []
	counts.resize(10)
	counts.fill(0)
	for i in range(81):
		var v: int = board[i]
		if v >= 1 and v <= 9 and v == solution[i]:
			counts[v] += 1

	for d in range(1, 10):
		var rem: int = maxi(0, 9 - counts[d])
		var idx: int = d - 1
		var btn: Button = _num_buttons[idx]
		var sub: Label = _num_sub_lbls[idx]
		if rem == 0:
			sub.text = "✓"
			btn.disabled = true
			if lock_mode and locked_digit == d:
				locked_digit = 0
				_refresh_board_selection()
		else:
			sub.text = str(rem)
			btn.disabled = false

	_update_pad_and_tools_style()


func _show_toast(msg: String, tint: Color, duration: float = 1.6) -> void:
	_toast_lbl.text = msg
	_toast_lbl.add_theme_color_override("font_color", tint)
	_toast_panel.add_theme_stylebox_override(
		"panel",
		ThemeManager.make_box(ThemeManager.c("surface"), 999, tint, 2)
	)
	_toast_panel.visible = true
	_toast_timer = duration


func _show_overlay(title: String, body: String, actions: Array) -> void:
	_overlay_title.text = title
	_overlay_body.text = body
	_overlay_title.add_theme_color_override("font_color", ThemeManager.c("text_primary"))
	_overlay_body.add_theme_color_override("font_color", ThemeManager.c("text_secondary"))
	_overlay_panel.add_theme_stylebox_override(
		"panel",
		ThemeManager.make_box(ThemeManager.c("surface"), 28, ThemeManager.c("border"), 2, 0.25)
	)

	for ch in _overlay_btn_vbox.get_children():
		ch.queue_free()

	for act in actions:
		var btn := UIHelper.make_button(str(act["label"]), 27, Vector2(0, 92))
		var is_primary: bool = bool(act.get("primary", false))
		if is_primary:
			ThemeManager.style_button(btn, ThemeManager.c("accent"), ThemeManager.c("accent_text"), 20)
		else:
			ThemeManager.style_button(btn, ThemeManager.c("surface_alt"), ThemeManager.c("text_primary"), 20)
		var cb: Callable = act["cb"]
		btn.pressed.connect(_on_overlay_action_pressed.bind(cb))
		_overlay_btn_vbox.add_child(btn)

	_overlay_backdrop.visible = true
	UIHelper.pop_in(_overlay_panel)


func _on_overlay_action_pressed(cb: Callable) -> void:
	SoundFX.play_tap()
	cb.call()


func _close_overlay() -> void:
	_overlay_backdrop.visible = false


func _fit_board() -> void:
	if _board_view.size.x < 100.0:
		return
	var max_h: float = maxf(360.0, get_viewport_rect().size.y - 720.0)
	var side: float = maxf(360.0, minf(_board_view.size.x, max_h))
	if absf(_board_view.custom_minimum_size.y - side) > 1.0:
		_board_view.set_deferred("custom_minimum_size", Vector2(360.0, side))


const TOOL_ICONS := {
	"undo": "M9 14L4 9l5-5M4 9h10a6 6 0 0 1 0 12h-3",
	"erase": "M7 20h13M5 17l-2-2a2 2 0 0 1 0-3l9-9a2 2 0 0 1 3 0l5 5a2 2 0 0 1 0 3l-9 9H8zM8 8l8 8",
	"notes": "M4 20l1-5L16 4l4 4L9 19zM14 6l4 4",
	"quick": "M13 2L4 14h7l-1 8 10-13h-7z",
	"hint": "M9 18h6M10 22h4M12 2a7 7 0 0 0-4 12.7V18h8v-3.3A7 7 0 0 0 12 2z",
}


func _set_tool_icons() -> void:
	var buttons := {"undo": _undo_btn, "erase": _erase_btn, "notes": _notes_btn, "quick": _lock_btn, "hint": _hint_btn}
	for key in buttons:
		var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="white" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="%s"/></svg>' % TOOL_ICONS[key]
		var img := Image.new()
		img.load_svg_from_string(svg, 2.0)
		var btn: Button = buttons[key]
		btn.icon = ImageTexture.create_from_image(img)
		btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		btn.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		btn.custom_minimum_size.y = 112


func _tint_tool_icons() -> void:
	for btn in [_undo_btn, _erase_btn, _notes_btn, _lock_btn, _hint_btn]:
		var col: Color = btn.get_theme_color("font_color")
		for state in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_hover_pressed_color", "icon_disabled_color"]:
			btn.add_theme_color_override(state, col)


func _apply_theme(_id: String) -> void:
	if not is_inside_tree():
		return

	_bg.color = ThemeManager.c("bg")
	_attr_badge.add_theme_color_override("font_color", ThemeManager.c("text_primary"))

	var theme_name: String = str(ThemeManager.get_theme()["name"]).split(" ")[0]
	_theme_btn.text = theme_name

	ThemeManager.style_button(_home_btn, Color.TRANSPARENT, ThemeManager.c("text_secondary"), 18)
	ThemeManager.style_button(_theme_btn, ThemeManager.c("accent_soft"), ThemeManager.c("accent"), 18)
	ThemeManager.style_button(_pause_btn, Color.TRANSPARENT, ThemeManager.c("text_secondary"), 18)

	_metrics_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_lives_lbl.add_theme_color_override(
		"font_color",
		ThemeManager.c("error") if (max_mistakes > 0 and mistakes >= max_mistakes - 1 and mistakes > 0) else ThemeManager.c("text_secondary")
	)
	_score_lbl.add_theme_color_override("font_color", ThemeManager.c("accent"))
	_timer_lbl.add_theme_color_override("font_color", ThemeManager.c("text_primary"))

	_update_pad_and_tools_style()
	_board_view.queue_redraw()


func _update_pad_and_tools_style() -> void:
	if not is_inside_tree():
		return

	var surf := ThemeManager.c("surface")
	var surf_alt := ThemeManager.c("surface_alt")
	var txt := ThemeManager.c("text_primary")
	var txt_sec := ThemeManager.c("text_secondary")
	var acc := ThemeManager.c("accent")
	var acc_soft := ThemeManager.c("accent_soft")
	var acc_txt := ThemeManager.c("accent_text")

	ThemeManager.style_button(_undo_btn, Color.TRANSPARENT, txt, 18)
	ThemeManager.style_button(_erase_btn, Color.TRANSPARENT, txt, 18)
	ThemeManager.style_button(_hint_btn, Color.TRANSPARENT, ThemeManager.c("secondary"), 18)

	if notes_mode:
		_notes_btn.text = "Notes ON"
		ThemeManager.style_button(_notes_btn, acc, acc_txt, 18)
	else:
		_notes_btn.text = "Notes"
		ThemeManager.style_button(_notes_btn, Color.TRANSPARENT, txt, 18)

	if lock_mode:
		_lock_btn.text = "Quick ON"
		ThemeManager.style_button(_lock_btn, acc, acc_txt, 18)
	else:
		_lock_btn.text = "Quick"
		ThemeManager.style_button(_lock_btn, Color.TRANSPARENT, txt, 18)

	_tint_tool_icons()

	for d in range(1, 10):
		var idx: int = d - 1
		var btn: Button = _num_buttons[idx]
		var main_l: Label = _num_main_lbls[idx]
		var sub_l: Label = _num_sub_lbls[idx]

		if btn.disabled:
			ThemeManager.style_button(btn, surf_alt, ThemeManager.c("text_muted"), 20)
			main_l.add_theme_color_override("font_color", ThemeManager.c("text_muted"))
			sub_l.add_theme_color_override("font_color", ThemeManager.c("success"))
		elif lock_mode and locked_digit == d:
			ThemeManager.style_button(btn, acc, acc_txt, 20)
			main_l.add_theme_color_override("font_color", acc_txt)
			sub_l.add_theme_color_override("font_color", acc_txt)
		elif notes_mode:
			ThemeManager.style_button(btn, acc_soft, acc, 20, acc, 2)
			main_l.add_theme_color_override("font_color", acc)
			sub_l.add_theme_color_override("font_color", txt_sec)
		else:
			ThemeManager.style_button(btn, surf, acc, 20)
			main_l.add_theme_color_override("font_color", acc)
			sub_l.add_theme_color_override("font_color", txt_sec)
