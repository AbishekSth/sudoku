class_name UIHelper
extends RefCounted


static func apply_safe_margins(
	margin_node: MarginContainer,
	base_h: int = 44,
	base_top: int = 36,
	base_bottom: int = 36
) -> void:
	var win_size: Vector2i = DisplayServer.window_get_size()
	var safe: Rect2i = DisplayServer.get_display_safe_area()
	var top_pad: int = base_top
	var bot_pad: int = base_bottom
	var left_pad: int = base_h
	var right_pad: int = base_h

	if win_size.x > 0 and win_size.y > 0 and safe.size.x > 0 and safe.size.y > 0:
		var vp_size: Vector2 = margin_node.get_viewport_rect().size
		if vp_size.x > 0.0 and vp_size.y > 0.0:
			var scale_y: float = vp_size.y / float(win_size.y)
			var scale_x: float = vp_size.x / float(win_size.x)
			top_pad = maxi(base_top, int(float(safe.position.y) * scale_y) + 18)
			var safe_bottom: int = maxi(0, win_size.y - (safe.position.y + safe.size.y))
			bot_pad = maxi(base_bottom, int(float(safe_bottom) * scale_y) + 18)
			left_pad = maxi(base_h, int(float(safe.position.x) * scale_x) + 18)
			var safe_right: int = maxi(0, win_size.x - (safe.position.x + safe.size.x))
			right_pad = maxi(base_h, int(float(safe_right) * scale_x) + 18)

	margin_node.add_theme_constant_override("margin_left", left_pad)
	margin_node.add_theme_constant_override("margin_right", right_pad)
	margin_node.add_theme_constant_override("margin_top", top_pad)
	margin_node.add_theme_constant_override("margin_bottom", bot_pad)


static func make_label(
	text: String,
	font_size: int,
	color: Color,
	align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT,
	autowrap: bool = false
) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.horizontal_alignment = align
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	if autowrap:
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return lbl


static func make_button(
	text: String,
	font_size: int,
	min_size: Vector2 = Vector2(0, 88),
	expand_h: bool = true
) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.custom_minimum_size = min_size
	if expand_h:
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.add_theme_font_size_override("font_size", font_size)
	return btn


static func make_card(pad_h: int = 28, pad_v: int = 24) -> Dictionary:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", pad_h)
	margin.add_theme_constant_override("margin_right", pad_h)
	margin.add_theme_constant_override("margin_top", pad_v)
	margin.add_theme_constant_override("margin_bottom", pad_v)
	panel.add_child(margin)
	return {"panel": panel, "margin": margin}


static func make_logo_rect(side: float) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = load_logo_texture()
	rect.custom_minimum_size = Vector2(side, side)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


static func load_logo_texture() -> Texture2D:
	if ResourceLoader.exists("res://assets/logo.png"):
		var tex: Resource = ResourceLoader.load("res://assets/logo.png")
		if tex is Texture2D:
			return tex as Texture2D
	var img := Image.load_from_file(ProjectSettings.globalize_path("res://assets/logo.png"))
	if img != null and not img.is_empty():
		return ImageTexture.create_from_image(img)
	return null


static func pop_in(node: Control) -> void:
	node.reset_size()
	node.pivot_offset = node.size * 0.5
	node.scale = Vector2(0.92, 0.92)
	node.modulate.a = 0.0
	var tw := node.create_tween()
	tw.set_parallel(true)
	tw.tween_property(node, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(node, "modulate:a", 1.0, 0.18)
