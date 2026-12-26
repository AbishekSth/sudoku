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
	top.add_child(Kit.button("‹ Home", func(): request_home.emit(), false, 90, 30))
	var title := Kit.label(str(g.level).capitalize(), 40)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	top.add_child(Kit.button("Pause", _toggle_pause, false, 90, 30))
	v.add_child(top)
	Kit.space(v)
	info = Kit.label("", 36, "text_secondary")
	v.add_child(info)
	view = BoardView.new()
	view.custom_minimum_size = Vector2(1000, 1000)
	view.cell_tapped.connect(_select)
	v.add_child(view)
	message = Kit.label(" ", 30, "accent")
	v.add_child(message)
	var tools := HBoxContainer.new()
	tools.add_theme_constant_override("separation", 16)
	tools.add_child(Kit.button("Undo", _undo, false, 110, 32))
	tools.add_child(Kit.button("Erase", _erase, false, 110, 32))
	notes_btn = Kit.button("Notes", _toggle_notes, false, 110, 32)
	hint_btn = Kit.button("", _hint, false, 110, 32)
	tools.add_child(notes_btn)
	tools.add_child(hint_btn)
	v.add_child(tools)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	pad.clear()
	for d in range(1, 10):
		var b := Kit.button(str(d), _digit.bind(d), false, 150, 60)
		pad.append(b)
		row.add_child(b)
	v.add_child(row)
	Kit.space(v)
	view.set_board_data(board, solution, given, hinted, notes, false)
	_refresh()

func _refresh() -> void:
	info.text = "Mistakes %d/3      %s" % [int(g.mistakes), SaveManager.format_time(g.time)]
	hint_btn.text = "Hint (%d)" % int(g.hints) if int(g.hints) > 0 else "Hint (ad)"
	notes_btn.text = "Notes ✓" if notes_mode else "Notes"
	for d in range(1, 10):
		pad[d - 1].disabled = range(81).filter(func(i): return board[i] == d and solution[i] == d).size() == 9
	view.refresh_conflicts()

func _save() -> void:
	if is_finished:
		return
	g.board = board
	g.notes = notes
	g.hinted = hinted
	SaveManager.data.game = g
	SaveManager.save()

func _process(delta: float) -> void:
	if visible and not is_paused and not is_finished and not g.is_empty():
		g.time = float(g.time) + delta
		info.text = "Mistakes %d/3      %s" % [int(g.mistakes), SaveManager.format_time(g.time)]

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		if visible and not g.is_empty():
			_save()

func _select(i: int) -> void:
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
	if history.is_empty() or is_finished:
		return
	var h: Array = history.pop_back()
	for i in 81:
		# correct answers stay on the board
		if board[i] != solution[i]:
			board[i] = h[0][i]
			notes[i] = h[1][i]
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
	notes_mode = not notes_mode
	_refresh()

func _hint() -> void:
	if is_finished:
		return
	if int(g.hints) <= 0:
		_ad(func():
			g.hints = 1
			_refresh()
			_save())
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

func _ad(reward: Callable) -> void:
	is_paused = true
	Ads.rewarded(func(ok: bool):
		is_paused = false
		if ok:
			reward.call()
		else:
			message.text = "No ad available right now"
			if int(g.mistakes) >= 3:
				_game_over())

func _game_over() -> void:
	is_finished = true
	Kit.dialog(self, "3 mistakes", "Watch an ad to undo the last one, or restart.", [
		["Watch ad & continue", func(): _ad(func():
			is_finished = false
			var i := int(g.last_wrong)
			if i >= 0:
				board[i] = 0
			g.mistakes = 2
			g.ranked = false
			_refresh()
			_save())],
		["Restart puzzle", func():
			_reset()
			g.ranked = false
			_open()],
		["Home", func(): request_home.emit()]])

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
	Kit.dialog(self, "Solved!", "%s\n%s" % [time, note], [["Play again", start.bind(level)], ["Home", func(): request_home.emit()]])

func _toggle_pause() -> void:
	if is_finished or is_paused:
		return
	is_paused = true
	view.is_obscured = true
	view.queue_redraw()
	_save()
	Kit.dialog(self, "Paused", "", [["Resume", func():
		is_paused = false
		view.is_obscured = false
		view.queue_redraw()]])
