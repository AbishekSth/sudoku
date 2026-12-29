class_name GameScreen
extends Control
signal request_home

var g: Dictionary
var board: Array[int]
var solution: Array[int]
var given: Array[bool]
var hinted: Array[bool]
var notes: Array[int]
var view: BoardView
var info: Label
var message: Label
var notes_btn: Button
var hint_btn: Button
var pad: Array[Button] = []
var history: Array = []
var notes_mode := false
var is_paused := false
var is_finished := false


func start(level: String) -> void:
	var p: Array = SaveManager.next_puzzle(level)
	var cells := Array(str(p[0]).split("")).map(func(x): return int(x))
	g = {"level": level, "puzzle": cells, "solution": Array(str(p[1]).split("")).map(func(x): return int(x)), "ranked": p[2]}
	_reset()
	_open()


func resume() -> void:
	g = SaveManager.data.game
	_open()


func _reset() -> void:
	g.merge({"board": g.puzzle.duplicate(), "notes": range(81).map(func(_i): return 0), "hinted": range(81).map(func(_i): return false), "time": 0.0, "mistakes": 0, "hints": 3, "last_wrong": -1}, true)


func _ints(a: Array) -> Array[int]:
	var out: Array[int] = []
	for x in a:
		out.append(int(x))
	return out


func _open() -> void:
	board = _ints(g.board)
	solution = _ints(g.solution)
	notes = _ints(g.notes)
	given.assign(g.puzzle.map(func(x): return int(x) > 0))
	hinted.assign(g.hinted)
	history.clear()
	notes_mode = false
	is_paused = false
	is_finished = false
	_build()
	_save()
	if int(g.mistakes) >= 3:
		_game_over()


func _build() -> void:
	var v := Kit.page(self)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 16)
	var home_btn := Kit.icon_button("home", "Home", _on_home_pressed, false, 88, 28, false)
	home_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	home_btn.custom_minimum_size.x = 204
	top.add_child(home_btn)

	var title := Kit.label(str(g.level).capitalize(), 40)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)

	var pause_btn := Kit.icon_button("pause", "Pause", _toggle_pause, false, 88, 28, false)
	pause_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	pause_btn.custom_minimum_size.x = 204
	top.add_child(pause_btn)
	v.add_child(top)

	Kit.space(v)
	info = Kit.label("", 36, "text_secondary")
	v.add_child(info)

	view = BoardView.new()
	view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	view.custom_minimum_size = Vector2(360, 360)
	view.cell_tapped.connect(_select)
	view.resized.connect(_fit_board)
	v.add_child(view)

	message = Kit.label(" ", 30, "accent")
	v.add_child(message)

	var tools := HBoxContainer.new()
	tools.add_theme_constant_override("separation", 16)
	tools.add_child(Kit.icon_button("undo", "Undo", _undo, false, 132, 26, true))
	tools.add_child(Kit.icon_button("erase", "Erase", _erase, false, 132, 26, true))
	notes_btn = Kit.icon_button("notes", "Notes", _toggle_notes, false, 132, 26, true)
	hint_btn = Kit.icon_button("hint", "Hint", _hint, false, 132, 26, true)
	tools.add_child(notes_btn)
	tools.add_child(hint_btn)
	v.add_child(tools)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	pad.clear()
	for d in range(1, 10):
		var b := Kit.button(str(d), _digit.bind(d), false, 146, 58)
		pad.append(b)
		row.add_child(b)
	v.add_child(row)
	Kit.space(v)

	view.set_board_data(board, solution, given, hinted, notes, false)
	_refresh()


func _fit_board() -> void:
	if not is_instance_valid(view) or view.size.x < 100.0:
		return
	var max_h: float = maxf(360.0, get_viewport_rect().size.y - 680.0 - float(Ads.get_banner_height()))
	var side: float = maxf(360.0, minf(view.size.x, max_h))
	if absf(view.custom_minimum_size.y - side) > 1.0:
		view.set_deferred("custom_minimum_size", Vector2(360.0, side))


func _on_home_pressed() -> void:
	request_home.emit()


func _refresh() -> void:
	info.text = "Mistakes %d/3      %s" % [int(g.mistakes), SaveManager.format_time(g.time)]
	if int(g.hints) > 0:
		Kit.set_button_text(hint_btn, "Hint (%d)" % int(g.hints))
		Kit.set_button_icon(hint_btn, "hint", 2.0)
	else:
		Kit.set_button_text(hint_btn, "Hint (ad)")
		Kit.set_button_icon(hint_btn, "ad", 2.0)

	Kit.set_button_text(notes_btn, "Notes ON" if notes_mode else "Notes")
	Kit.style_action_button(notes_btn, notes_mode)
	Kit.tint_button_icon(hint_btn)

	for d in range(1, 10):
		pad[d - 1].disabled = range(81).filter(func(i): return board[i] == d and solution[i] == d).size() == 9
	view.refresh_conflicts()


func _save() -> void:
	if is_finished or g.is_empty():
		return
	g.board = board
	g.notes = notes
	g.hinted = hinted
	SaveManager.data.game = g
	SaveManager.save()


func _process(delta: float) -> void:
	if visible and not is_paused and not is_finished and not Ads.is_showing_ad() and not g.is_empty():
		g.time = float(g.time) + delta
		info.text = "Mistakes %d/3      %s" % [int(g.mistakes), SaveManager.format_time(g.time)]


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		if visible and not g.is_empty():
			_save()


func _select(i: int) -> void:
	if is_paused or is_finished:
		return
	view.selected_idx = i
	view.queue_redraw()


func _editable() -> int:
	var i := view.selected_idx
	if is_finished or is_paused or i < 0 or given[i] or board[i] == solution[i]:
		return -1
	return i


func _remember() -> void:
	history.append([board.duplicate(), notes.duplicate()])


func _digit(d: int) -> void:
	var i := _editable()
	if i < 0:
		return
	if not notes_mode and board[i] == d:
		# Tapping the same wrong digit toggles it off without charging another mistake.
		_remember()
		board[i] = 0
		notes[i] = 0
		SoundFX.play_erase()
		_refresh()
		_save()
		return
	_remember()
	if notes_mode:
		board[i] = 0
		notes[i] ^= 1 << d
		SoundFX.play_note()
	else:
		board[i] = d
		notes[i] = 0
		if d == solution[i]:
			_placed(i)
			return
		g.mistakes = int(g.mistakes) + 1
		g.last_wrong = i
		SoundFX.play_error()
		SoundFX.haptic(45)
		view.trigger_shake(i)
	_refresh()
	_save()
	if int(g.mistakes) >= 3:
		_game_over()


func _placed(i: int) -> void:
	for j in 81:
		if SudokuEngine.are_peers(i, j, false):
			notes[j] &= ~(1 << solution[i])
	view.trigger_pop(i)
	SoundFX.play_place(1)
	_refresh()
	_save()
	if board == solution:
		_win()


func _undo() -> void:
	if history.is_empty() or is_finished or is_paused:
		return
	var h: Array = history.pop_back()
	for i in 81:
		# Correct answers stay on the board.
		if board[i] != solution[i]:
			board[i] = h[0][i]
			notes[i] = h[1][i]
	var lw: int = int(g.get("last_wrong", -1))
	if lw >= 0 and board[lw] == 0:
		g.last_wrong = -1
	SoundFX.play_erase()
	_refresh()
	_save()


func _erase() -> void:
	var i := _editable()
	if i < 0:
		return
	_remember()
	board[i] = 0
	notes[i] = 0
	SoundFX.play_erase()
	_refresh()
	_save()


func _toggle_notes() -> void:
	if is_finished or is_paused:
		return
	notes_mode = not notes_mode
	_refresh()


func _hint() -> void:
	if is_finished or is_paused:
		return
	if int(g.hints) <= 0:
		_ad(_on_hint_reward_earned)
		return
	var clean: Array[int] = board.duplicate()
	for j in 81:
		if clean[j] != solution[j]:
			clean[j] = 0
	var h := SudokuEngine.find_hint(clean, solution, false)
	if h.is_empty():
		return
	var i: int = h.idx
	g.hints = int(g.hints) - 1
	g.ranked = false
	board[i] = solution[i]
	notes[i] = 0
	hinted[i] = true
	view.selected_idx = i
	message.text = h.reason
	_placed(i)


func _on_hint_reward_earned() -> void:
	g.hints = 1
	message.text = "Hint unlocked!"
	_refresh()
	_save()
	_hint()


func _ad(reward: Callable) -> void:
	is_paused = true
	Ads.rewarded(_on_ad_finished.bind(reward))


func _on_ad_finished(ok: bool, reward: Callable) -> void:
	is_paused = false
	if ok:
		reward.call()
	else:
		message.text = "Ad skipped or unavailable right now"
		if int(g.mistakes) >= 3:
			_game_over()


func _game_over() -> void:
	is_finished = true
	Kit.dialog(self, "3 mistakes", "Watch a test ad to undo the last one, or restart.", [
		["Watch ad & continue", _on_gameover_watch_ad],
		["Restart puzzle", _on_gameover_restart],
		["Home", _on_home_pressed],
	])


func _on_gameover_watch_ad() -> void:
	_ad(_on_continue_reward_earned)


func _on_continue_reward_earned() -> void:
	is_finished = false
	var i := int(g.last_wrong)
	if i >= 0:
		board[i] = 0
	g.last_wrong = -1
	g.mistakes = 2
	g.ranked = false
	message.text = "Last mistake cleared!"
	_refresh()
	_save()


func _on_gameover_restart() -> void:
	_reset()
	g.ranked = false
	_open()


func _win() -> void:
	is_finished = true
	var level: String = g.level
	var note := "Best times count clean first tries only."
	if g.ranked:
		SaveManager.add_time(level, g.time)
		note = "Added to your best times."
	var time := SaveManager.format_time(g.time)
	SaveManager.data.game = {}
	SaveManager.save()
	SoundFX.play_win()
	Kit.dialog(self, "Solved!", "%s\n%s" % [time, note], [
		["Play again", _on_win_play_again.bind(level)],
		["Home", _on_win_home],
	])


func _on_win_play_again(level: String) -> void:
	Ads.maybe_show_interstitial(start.bind(level))


func _on_win_home() -> void:
	Ads.maybe_show_interstitial(_on_home_pressed)


func _toggle_pause() -> void:
	if is_finished or is_paused:
		return
	is_paused = true
	view.is_obscured = true
	view.queue_redraw()
	_save()
	Kit.dialog(self, "Paused", "", [
		["Resume", _on_resume_from_pause],
	])


func _on_resume_from_pause() -> void:
	is_paused = false
	view.is_obscured = false
	view.queue_redraw()
