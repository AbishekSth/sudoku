class_name Kit
static func button(text: String, cb: Callable, primary := false, h := 120, size := 38) -> Button:
	var b := UIHelper.make_button(text, size, Vector2(0, h))
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ThemeManager.style_button(b, ThemeManager.c("accent" if primary else "surface"), ThemeManager.c("accent_text" if primary else "text_primary"), 28)
	b.pressed.connect(func():
		SoundFX.play_tap()
		cb.call())
	return b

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
	if owner.is_inside_tree():
		UIHelper.apply_safe_margins(m, 40, 40, 40)
	else:
		owner.tree_entered.connect(func(): UIHelper.apply_safe_margins(m, 40, 40, 40), CONNECT_ONE_SHOT)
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
	for i in actions.size():
		var cb: Callable = actions[i][1]
		v.add_child(button(actions[i][0], func():
			shade.queue_free()
			cb.call(), i == 0))
	return shade
