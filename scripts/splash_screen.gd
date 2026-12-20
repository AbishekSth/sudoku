class_name SplashScreen
extends Control

signal finished

var _bg: ColorRect
var _safe_margin: MarginContainer
var _brand_box: VBoxContainer
var _logo_mark: LogoMark
var _title_lbl: Label
var _credit_box: VBoxContainer
var _from_lbl: Label
var _company_lbl: Label

var _tween: Tween
var _done: bool = false
var _elapsed: float = 0.0


class LogoMark extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(168, 168)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var side: float = minf(size.x, size.y)
		if side <= 16.0:
			return
		var origin := Vector2((size.x - side) * 0.5, (size.y - side) * 0.5)
		var accent: Color = ThemeManager.c("accent")
		var fg: Color = ThemeManager.c("accent_text")

		# Soft shadow
		var shadow_sb := StyleBoxFlat.new()
		shadow_sb.bg_color = Color(0, 0, 0, 0.10)
		shadow_sb.set_corner_radius_all(36)
		draw_style_box(shadow_sb, Rect2(origin + Vector2(0, 8), Vector2(side, side)))

		# Rounded badge card
		var card_sb := StyleBoxFlat.new()
		card_sb.bg_color = accent
		card_sb.set_corner_radius_all(36)
		draw_style_box(card_sb, Rect2(origin, Vector2(side, side)))

		# Minimal 3x3 Sudoku grid inside badge
		var pad: float = side * 0.22
		var g_orig := origin + Vector2(pad, pad)
		var g_side: float = side - pad * 2.0
		var cell: float = g_side / 3.0

		# Subtle highlighted diagonal cells to echo Sudoku + X-Sudoku essence
		var tile_col := Color(fg.r, fg.g, fg.b, 0.22)
		for i in range(3):
			var r_rect := Rect2(
				g_orig + Vector2(float(i) * cell + 3.0, float(i) * cell + 3.0),
				Vector2(cell - 6.0, cell - 6.0)
			)
			draw_rect(r_rect, tile_col, true)

		var line_col := Color(fg.r, fg.g, fg.b, 0.88)
		for i in range(1, 3):
			var off: float = float(i) * cell
			draw_line(g_orig + Vector2(off, 0), g_orig + Vector2(off, g_side), line_col, 3.0, true)
			draw_line(g_orig + Vector2(0, off), g_orig + Vector2(g_side, off), line_col, 3.0, true)

		draw_rect(Rect2(g_orig, Vector2(g_side, g_side)), line_col, false, 3.5)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()
	_apply_theme("")
	ThemeManager.theme_changed.connect(_apply_theme)
	get_viewport().size_changed.connect(_on_viewport_resized)
	_play_intro()


func _on_viewport_resized() -> void:
	if is_instance_valid(_safe_margin):
		UIHelper.apply_safe_margins(_safe_margin, 44, 44, 54)


func _process(delta: float) -> void:
	if not _done:
		_elapsed += delta


func _gui_input(event: InputEvent) -> void:
	if _done or _elapsed < 0.25:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_complete()
		accept_event()


func _build_ui() -> void:
	_bg = ColorRect.new()
	_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg)

	_safe_margin = MarginContainer.new()
	_safe_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_safe_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_safe_margin)
	UIHelper.apply_safe_margins(_safe_margin, 44, 44, 54)

	var root_vbox := VBoxContainer.new()
	root_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_safe_margin.add_child(root_vbox)

	var top_spacer := Control.new()
	top_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	top_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_vbox.add_child(top_spacer)

	_brand_box = VBoxContainer.new()
	_brand_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_brand_box.add_theme_constant_override("separation", 28)
	_brand_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_vbox.add_child(_brand_box)

	var logo_center := CenterContainer.new()
	logo_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_brand_box.add_child(logo_center)

	_logo_mark = LogoMark.new()
	logo_center.add_child(_logo_mark)

	_title_lbl = UIHelper.make_label("Sudoku", 64, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_brand_box.add_child(_title_lbl)

	var bottom_spacer := Control.new()
	bottom_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bottom_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_vbox.add_child(bottom_spacer)

	_credit_box = VBoxContainer.new()
	_credit_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_credit_box.add_theme_constant_override("separation", 4)
	_credit_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_vbox.add_child(_credit_box)

	_from_lbl = UIHelper.make_label("A game from", 22, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	_from_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_credit_box.add_child(_from_lbl)

	_company_lbl = UIHelper.make_label("AEX", 34, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	_company_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_credit_box.add_child(_company_lbl)


func _play_intro() -> void:
	_brand_box.modulate.a = 0.0
	_credit_box.modulate.a = 0.0

	await get_tree().process_frame
	if _done or not is_inside_tree():
		return

	_brand_box.pivot_offset = _brand_box.size * 0.5
	_brand_box.scale = Vector2(0.93, 0.93)

	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_property(_brand_box, "modulate:a", 1.0, 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_brand_box, "scale", Vector2.ONE, 0.60).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_credit_box, "modulate:a", 1.0, 0.50).set_delay(0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_tween.set_parallel(false)
	_tween.tween_interval(1.05)
	_tween.tween_callback(_complete)


func _complete() -> void:
	if _done:
		return
	_done = true
	if _tween != null and _tween.is_valid():
		_tween.kill()
	finished.emit()


func _apply_theme(_id: String) -> void:
	if not is_inside_tree():
		return
	_bg.color = ThemeManager.c("bg")
	_title_lbl.add_theme_color_override("font_color", ThemeManager.c("text_primary"))
	_from_lbl.add_theme_color_override("font_color", ThemeManager.c("text_muted"))
	_company_lbl.add_theme_color_override("font_color", ThemeManager.c("accent"))
	_logo_mark.queue_redraw()
