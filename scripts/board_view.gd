class_name BoardView
extends Control

signal cell_tapped(idx: int)

var board: Array[int] = []
var solution: Array[int] = []
var given: Array[bool] = []
var hinted: Array[bool] = []
var notes: Array[int] = []
var conflicts: Array[bool] = []

var is_x_sudoku: bool = false
var selected_idx: int = -1
var active_digit_highlight: int = 0
var is_obscured: bool = false

# Per-cell visual animation timers
var _pop_t: Array[float] = []
var _shake_t: Array[float] = []
var _ripple_delay: Array[float] = []
var _ripple_t: Array[float] = []
var _ripple_color: Array[Color] = []

var _board_rect: Rect2 = Rect2()
var _cell_size: float = 0.0


func _init() -> void:
	_init_arrays()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	ThemeManager.theme_changed.connect(_on_theme_changed)
	ThemeManager.settings_changed.connect(queue_redraw)


func _on_theme_changed(_id: String) -> void:
	queue_redraw()


func _init_arrays() -> void:
	board.resize(81)
	board.fill(0)
	solution.resize(81)
	solution.fill(0)
	given.resize(81)
	given.fill(false)
	hinted.resize(81)
	hinted.fill(false)
	notes.resize(81)
	notes.fill(0)
	conflicts.resize(81)
	conflicts.fill(false)

	_pop_t.resize(81)
	_pop_t.fill(0.0)
	_shake_t.resize(81)
	_shake_t.fill(0.0)
	_ripple_delay.resize(81)
	_ripple_delay.fill(0.0)
	_ripple_t.resize(81)
	_ripple_t.fill(0.0)
	_ripple_color.resize(81)
	_ripple_color.fill(Color.TRANSPARENT)


func set_board_data(
	p_board: Array[int],
	p_solution: Array[int],
	p_given: Array[bool],
	p_hinted: Array[bool],
	p_notes: Array[int],
	p_is_x: bool
) -> void:
	board = p_board
	solution = p_solution
	given = p_given
	hinted = p_hinted
	notes = p_notes
	is_x_sudoku = p_is_x
	conflicts = SudokuEngine.get_conflicts(board, is_x_sudoku)
	queue_redraw()


func refresh_conflicts() -> void:
	conflicts = SudokuEngine.get_conflicts(board, is_x_sudoku)
	queue_redraw()


func trigger_pop(idx: int) -> void:
	if idx >= 0 and idx < 81:
		_pop_t[idx] = 1.0
		queue_redraw()


func trigger_shake(idx: int) -> void:
	if idx >= 0 and idx < 81:
		_shake_t[idx] = 1.0
		queue_redraw()


func trigger_ripple(cells: Array[int], tint: Color) -> void:
	for i in range(cells.size()):
		var idx: int = cells[i]
		if idx >= 0 and idx < 81:
			_ripple_delay[idx] = float(i) * 0.032
			_ripple_t[idx] = 1.0
			_ripple_color[idx] = tint
	queue_redraw()


func _process(delta: float) -> void:
	var dirty: bool = false
	for i in range(81):
		if _pop_t[i] > 0.0:
			_pop_t[i] = maxf(0.0, _pop_t[i] - delta * 4.5)
			dirty = true
		if _shake_t[i] > 0.0:
			_shake_t[i] = maxf(0.0, _shake_t[i] - delta * 3.0)
			dirty = true
		if _ripple_delay[i] > 0.0:
			_ripple_delay[i] = maxf(0.0, _ripple_delay[i] - delta)
			dirty = true
		elif _ripple_t[i] > 0.0:
			_ripple_t[i] = maxf(0.0, _ripple_t[i] - delta * 1.65)
			dirty = true
	if dirty:
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if is_obscured:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			if _board_rect.has_point(mb.position) and _cell_size > 0.0:
				var local := mb.position - _board_rect.position
				var c: int = clampi(int(local.x / _cell_size), 0, 8)
				var r: int = clampi(int(local.y / _cell_size), 0, 8)
				cell_tapped.emit(r * 9 + c)
				accept_event()


func _draw() -> void:
	var side: float = floorf(minf(size.x, size.y))
	if side <= 18.0:
		return
	var origin := Vector2(floorf((size.x - side) * 0.5), floorf((size.y - side) * 0.5))
	_board_rect = Rect2(origin, Vector2(side, side))
	_cell_size = side / 9.0

	var col_surface: Color = ThemeManager.c("surface")
	var col_peer: Color = ThemeManager.c("cell_peer")
	var col_same: Color = ThemeManager.c("cell_same_num")
	var col_sel: Color = ThemeManager.c("cell_selected")
	var col_diag: Color = ThemeManager.c("cell_diag")
	var col_err_soft: Color = ThemeManager.c("error_soft")
	var col_err: Color = ThemeManager.c("error")
	var col_accent: Color = ThemeManager.c("accent")
	var col_thin: Color = ThemeManager.c("grid_thin")
	var col_thick: Color = ThemeManager.c("grid_thick")
	var col_given: Color = ThemeManager.c("cell_given_text")
	var col_user: Color = ThemeManager.c("cell_user_text")
	var col_hint: Color = ThemeManager.c("cell_hint_text")
	var col_note: Color = ThemeManager.c("cell_note_text")

	# Soft drop shadow behind board card
	var shadow_rect := Rect2(origin + Vector2(0, 6), Vector2(side, side))
	draw_rect(shadow_rect, Color(0, 0, 0, 0.08), true)

	# Base board fill
	draw_rect(_board_rect, col_surface, true)

	var sel_val: int = 0
	if selected_idx >= 0 and selected_idx < 81:
		sel_val = board[selected_idx]
	if sel_val == 0 and active_digit_highlight > 0:
		sel_val = active_digit_highlight

	# Draw cell backgrounds
	for idx in range(81):
		var r: int = int(idx / 9.0)
		var c: int = idx % 9
		var cell_rect := Rect2(
			origin + Vector2(float(c) * _cell_size, float(r) * _cell_size),
			Vector2(_cell_size, _cell_size)
		)

		var bg: Color = col_surface
		if is_x_sudoku and (r == c or r + c == 8):
			bg = col_diag

		if not is_obscured:
			if selected_idx >= 0 and ThemeManager.highlight_peers:
				if SudokuEngine.are_peers(idx, selected_idx, is_x_sudoku):
					bg = col_peer
			if sel_val > 0 and ThemeManager.highlight_same_numbers and board[idx] == sel_val:
				bg = col_same
			if idx == selected_idx:
				bg = col_sel
			if conflicts[idx] or (board[idx] != 0 and not given[idx] and solution[idx] != 0 and board[idx] != solution[idx]):
				bg = col_err_soft.lerp(col_sel, 0.25) if idx == selected_idx else col_err_soft

		# Ripple flash overlay
		if _ripple_delay[idx] <= 0.0 and _ripple_t[idx] > 0.0:
			var wave: float = sin(_ripple_t[idx] * PI)
			bg = bg.lerp(_ripple_color[idx], wave * 0.72)

		if bg != col_surface:
			draw_rect(cell_rect, bg, true)

		# Subtle corner diagonal indicator for X-Sudoku
		if is_x_sudoku and (r == c or r + c == 8):
			var d_col := Color(col_accent.r, col_accent.g, col_accent.b, 0.14)
			if r == c:
				draw_line(
					cell_rect.position + Vector2(4, 4),
					cell_rect.position + Vector2(_cell_size - 4, _cell_size - 4),
					d_col,
					1.5,
					true
				)
			if r + c == 8:
				draw_line(
					cell_rect.position + Vector2(_cell_size - 4, 4),
					cell_rect.position + Vector2(4, _cell_size - 4),
					d_col,
					1.5,
					true
				)

	# Draw thin grid lines
	for i in range(1, 9):
		if i % 3 == 0:
			continue
		var offset: float = float(i) * _cell_size
		draw_line(
			origin + Vector2(offset, 0),
			origin + Vector2(offset, side),
			col_thin,
			1.5
		)
		draw_line(
			origin + Vector2(0, offset),
			origin + Vector2(side, offset),
			col_thin,
			1.5
		)

	# Draw thick 3x3 lines & outer border
	for i in range(0, 10, 3):
		var offset: float = float(i) * _cell_size
		var w: float = 4.0 if (i == 0 or i == 9) else 3.2
		draw_line(
			origin + Vector2(offset, 0),
			origin + Vector2(offset, side),
			col_thick,
			w
		)
		draw_line(
			origin + Vector2(0, offset),
			origin + Vector2(side, offset),
			col_thick,
			w
		)

	# Selected cell accent border
	if not is_obscured and selected_idx >= 0 and selected_idx < 81:
		var sr: int = int(selected_idx / 9.0)
		var sc: int = selected_idx % 9
		var sel_rect := Rect2(
			origin + Vector2(float(sc) * _cell_size + 2.0, float(sr) * _cell_size + 2.0),
			Vector2(_cell_size - 4.0, _cell_size - 4.0)
		)
		draw_rect(sel_rect, col_accent, false, 3.2)

	if is_obscured:
		var font_p: Font = get_theme_default_font()
		var p_size: int = maxi(24, int(side * 0.055))
		var msg := "PAUSED"
		var p_sz: Vector2 = font_p.get_string_size(msg, HORIZONTAL_ALIGNMENT_CENTER, -1, p_size)
		var baseline := origin + Vector2((side - p_sz.x) * 0.5, side * 0.5 + font_p.get_ascent(p_size) * 0.35)
		draw_string(font_p, baseline, msg, HORIZONTAL_ALIGNMENT_LEFT, -1, p_size, ThemeManager.c("text_muted"))
		return

	# Draw numbers and pencil notes
	var font: Font = get_theme_default_font()
	var main_font_size: int = maxi(20, int(_cell_size * 0.56))
	var note_font_size: int = maxi(10, int(_cell_size * 0.24))

	for idx in range(81):
		var r: int = int(idx / 9.0)
		var c: int = idx % 9
		var cell_pos: Vector2 = origin + Vector2(float(c) * _cell_size, float(r) * _cell_size)

		var val: int = board[idx]
		if val > 0:
			var text_col: Color = col_user
			if given[idx]:
				text_col = col_given
			elif hinted[idx]:
				text_col = col_hint

			var is_wrong: bool = conflicts[idx] or (not given[idx] and solution[idx] != 0 and val != solution[idx])
			if is_wrong:
				text_col = col_err

			var scale_boost: float = 1.0
			if _pop_t[idx] > 0.0:
				scale_boost = 1.0 + sin(_pop_t[idx] * PI) * 0.22

			var shake_x: float = 0.0
			if _shake_t[idx] > 0.0:
				shake_x = sin(_shake_t[idx] * PI * 6.0) * (_cell_size * 0.09) * _shake_t[idx]

			var fsize: int = int(float(main_font_size) * scale_boost)
			var txt: String = str(val)
			var str_sz: Vector2 = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize)
			var ascent: float = font.get_ascent(fsize)
			var descent: float = font.get_descent(fsize)
			var text_pos := Vector2(
				cell_pos.x + (_cell_size - str_sz.x) * 0.5 + shake_x,
				cell_pos.y + (_cell_size + ascent - descent) * 0.5
			)
			draw_string(font, text_pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, text_col)
		elif notes[idx] != 0:
			var mask: int = notes[idx]
			var sub_sz: float = _cell_size / 3.0
			var n_ascent: float = font.get_ascent(note_font_size)
			var n_descent: float = font.get_descent(note_font_size)
			for d in range(1, 10):
				if (mask & (1 << d)) == 0:
					continue
				var nr: int = int((d - 1) / 3.0)
				var nc: int = (d - 1) % 3
				var ntxt: String = str(d)
				var n_sz: Vector2 = font.get_string_size(ntxt, HORIZONTAL_ALIGNMENT_LEFT, -1, note_font_size)
				var n_pos := Vector2(
					cell_pos.x + float(nc) * sub_sz + (sub_sz - n_sz.x) * 0.5,
					cell_pos.y + float(nr) * sub_sz + (sub_sz + n_ascent - n_descent) * 0.5
				)
				var n_col: Color = col_accent if (sel_val == d and ThemeManager.highlight_same_numbers) else col_note
				draw_string(font, n_pos, ntxt, HORIZONTAL_ALIGNMENT_LEFT, -1, note_font_size, n_col)
