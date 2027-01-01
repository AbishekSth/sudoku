class_name Kit

const ICONS := {
	"home": "M3 10.5L12 3l9 7.5V20a1 1 0 0 1-1 1h-5v-6H9v6H4a1 1 0 0 1-1-1z",
	"pause": "M7 5h3v14H7zM14 5h3v14h-3z",
	"undo": "M9 14L4 9l5-5M4 9h10a6 6 0 0 1 0 12h-3",
	"erase": "M7 20h13M5 17l-2-2a2 2 0 0 1 0-3l9-9a2 2 0 0 1 3 0l5 5a2 2 0 0 1 0 3l-9 9H8zM8 8l8 8",
	"notes": "M4 20l1-5L16 4l4 4L9 19zM14 6l4 4",
	"hint": "M9 18h6M10 22h4M12 2a7 7 0 0 0-4 12.7V18h8v-3.3A7 7 0 0 0 12 2z",
	"ad": "M3 6h18v12H3zM10 9l5 3-5 3z",
	"play": "M6 4l14 8-14 8z",
	"restart": "M3 12a9 9 0 1 0 3-6.7L3 8M3 3v5h5",
}


static func make_icon(icon_key: String, svg_scale: float = 2.0) -> ImageTexture:
	var path_d: String = str(ICONS.get(icon_key, ""))
	if path_d == "":
		return null
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="white" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="%s"/></svg>' % path_d
	var img := Image.new()
	if img.load_svg_from_string(svg, svg_scale) != OK:
		return null
	return ImageTexture.create_from_image(img)


static func set_button_icon(btn: Button, icon_key: String, svg_scale: float = 2.0) -> void:
	var tex: ImageTexture = make_icon(icon_key, svg_scale)
	if btn.has_meta("icon_rect"):
		var rect: TextureRect = btn.get_meta("icon_rect")
		if is_instance_valid(rect):
			rect.texture = tex
	tint_button_icon(btn)


static func set_button_text(btn: Button, text: String) -> void:
	if btn.has_meta("label_node"):
		var lbl: Label = btn.get_meta("label_node")
		if is_instance_valid(lbl):
			lbl.text = text
			return
	btn.text = text


static func tint_button_icon(btn: Button) -> void:
	var col: Color = btn.get_theme_color("font_color")
	if btn.has_meta("icon_rect"):
		var rect: TextureRect = btn.get_meta("icon_rect")
		if is_instance_valid(rect):
			rect.modulate = col
	if btn.has_meta("label_node"):
		var lbl: Label = btn.get_meta("label_node")
		if is_instance_valid(lbl):
			lbl.add_theme_color_override("font_color", col)


static func button(text: String, cb: Callable, primary := false, h := 120, size := 38) -> Button:
	var b := UIHelper.make_button(text, size, Vector2(0, h))
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ThemeManager.style_button(b, ThemeManager.c("accent" if primary else "surface"), ThemeManager.c("accent_text" if primary else "text_primary"), 28)
	b.pressed.connect(func():
		SoundFX.play_tap()
		cb.call())
	return b


static func icon_button(
	icon_key: String,
	text: String,
	cb: Callable,
	primary := false,
	h := 120,
	size := 30,
	stacked := true
) -> Button:
	var b := button("", cb, primary, h, size)
	var icon_size: float = 42.0 if stacked else 32.0
	var box: BoxContainer = VBoxContainer.new() if stacked else HBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 8 if stacked else 12)
	b.add_child(box)

	var icon_wrap := CenterContainer.new()
	icon_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(icon_wrap)

	var rect := TextureRect.new()
	rect.texture = make_icon(icon_key, 2.0)
	rect.custom_minimum_size = Vector2(icon_size, icon_size)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_wrap.add_child(rect)

	var lbl := UIHelper.make_label(
		text,
		size,
		b.get_theme_color("font_color"),
		HORIZONTAL_ALIGNMENT_CENTER
	)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(lbl)

	b.set_meta("icon_rect", rect)
	b.set_meta("label_node", lbl)
	tint_button_icon(b)
	return b


static func style_action_button(btn: Button, primary: bool) -> void:
	ThemeManager.style_button(
		btn,
		ThemeManager.c("accent" if primary else "surface"),
		ThemeManager.c("accent_text" if primary else "text_primary"),
		28
	)
	tint_button_icon(btn)


static func label(text: String, size := 32, key := "text_primary") -> Label:
	return UIHelper.make_label(text, size, ThemeManager.c(key), HORIZONTAL_ALIGNMENT_CENTER, true)


static func page(owner: Control) -> VBoxContainer:
	for ch in owner.get_children():
		owner.remove_child(ch)
		ch.queue_free()
	owner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = ThemeManager.c("bg")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	owner.add_child(bg)
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	owner.add_child(m)
	var bot_margin: int = 40 + Ads.get_banner_height()
	if owner.is_inside_tree():
		UIHelper.apply_safe_margins(m, 40, 40, bot_margin)
	else:
		owner.tree_entered.connect(func(): UIHelper.apply_safe_margins(m, 40, 40, bot_margin), CONNECT_ONE_SHOT)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 28)
	m.add_child(v)
	return v


static func space(v: Container) -> void:
	var s := Control.new()
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(s)


# actions: [[text, callable], ...]; the first one is highlighted
static func dialog(owner: Control, title: String, body: String, actions: Array) -> Control:
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.55)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	owner.add_child(shade)
	var c := CenterContainer.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_child(c)
	var p := PanelContainer.new()
	p.custom_minimum_size.x = 860
	var sb := ThemeManager.make_box(ThemeManager.c("bg"), 36)
	sb.set_content_margin_all(48)
	p.add_theme_stylebox_override("panel", sb)
	c.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 24)
	p.add_child(v)
	v.add_child(label(title, 48))
	if body != "":
		v.add_child(label(body, 32, "text_secondary"))
	var btn_h: int = 96 if actions.size() > 4 else 120
	for i in actions.size():
		var cb: Callable = actions[i][1]
		v.add_child(button(actions[i][0], func():
			shade.queue_free()
			if cb.is_valid():
				cb.call(), i == 0, btn_h))
	return shade
