extends Node

signal theme_changed(theme_id: String)
signal settings_changed

const SETTINGS_PATH := "user://settings.json"

var current_theme_id: String = "paper"
var sound_enabled: bool = true
var haptics_enabled: bool = true
var highlight_peers: bool = true
var highlight_same_numbers: bool = true
var auto_clear_notes: bool = true

const THEME_ORDER: Array[String] = ["paper", "sage", "dusk", "midnight"]

var themes: Dictionary = {
	"paper": {
		"name": "Warm Paper",
		"is_dark": false,
		"bg": Color("#F6F3EC"),
		"surface": Color("#FFFFFF"),
		"surface_alt": Color("#EDE8DD"),
		"surface_elevated": Color("#FFFFFF"),
		"border": Color("#DDD5C7"),
		"grid_thin": Color("#D6CEC0"),
		"grid_thick": Color("#4A443B"),
		"text_primary": Color("#2A2622"),
		"text_secondary": Color("#756D63"),
		"text_muted": Color("#A39A8E"),
		"accent": Color("#3B6E8C"),
		"accent_soft": Color("#DCEAF2"),
		"accent_text": Color("#FFFFFF"),
		"secondary": Color("#D97B43"),
		"secondary_soft": Color("#FCE9DC"),
		"success": Color("#3E8E63"),
		"success_soft": Color("#DFF2E7"),
		"error": Color("#C94A4A"),
		"error_soft": Color("#FCE4E4"),
		"cell_selected": Color("#CBE2F0"),
		"cell_peer": Color("#EFEAE0"),
		"cell_same_num": Color("#DFECF4"),
		"cell_diag": Color("#F2EDE2"),
		"cell_given_text": Color("#26221E"),
		"cell_user_text": Color("#296387"),
		"cell_hint_text": Color("#3E8E63"),
		"cell_note_text": Color("#736B61"),
	},
	"sage": {
		"name": "Sage Meadow",
		"is_dark": false,
		"bg": Color("#EFF4EF"),
		"surface": Color("#FAFDF9"),
		"surface_alt": Color("#E2EBE2"),
		"surface_elevated": Color("#FFFFFF"),
		"border": Color("#C9D8C9"),
		"grid_thin": Color("#C5D4C5"),
		"grid_thick": Color("#354B3B"),
		"text_primary": Color("#1E2D22"),
		"text_secondary": Color("#5B7060"),
		"text_muted": Color("#8B9E8F"),
		"accent": Color("#3A7D5C"),
		"accent_soft": Color("#D7EDE1"),
		"accent_text": Color("#FFFFFF"),
		"secondary": Color("#C77B38"),
		"secondary_soft": Color("#F8E9D8"),
		"success": Color("#2E7D55"),
		"success_soft": Color("#D4EFE0"),
		"error": Color("#C84B4B"),
		"error_soft": Color("#FADEDE"),
		"cell_selected": Color("#C4E5D3"),
		"cell_peer": Color("#E5EFE6"),
		"cell_same_num": Color("#D7EDE1"),
		"cell_diag": Color("#E6EEE6"),
		"cell_given_text": Color("#1B291E"),
		"cell_user_text": Color("#2B6B4D"),
		"cell_hint_text": Color("#C77B38"),
		"cell_note_text": Color("#5F7364"),
	},
	"dusk": {
		"name": "Soft Dusk",
		"is_dark": false,
		"bg": Color("#F3EFF6"),
		"surface": Color("#FCFBFD"),
		"surface_alt": Color("#E7E0EE"),
		"surface_elevated": Color("#FFFFFF"),
		"border": Color("#D4C9DF"),
		"grid_thin": Color("#D0C5DB"),
		"grid_thick": Color("#463957"),
		"text_primary": Color("#271F33"),
		"text_secondary": Color("#6C5F7D"),
		"text_muted": Color("#9A8EAA"),
		"accent": Color("#6C56A8"),
		"accent_soft": Color("#E5DDF5"),
		"accent_text": Color("#FFFFFF"),
		"secondary": Color("#D96B78"),
		"secondary_soft": Color("#FCE4E7"),
		"success": Color("#3D8B6C"),
		"success_soft": Color("#DCF0E8"),
		"error": Color("#C9485B"),
		"error_soft": Color("#FCE1E5"),
		"cell_selected": Color("#D8CCF0"),
		"cell_peer": Color("#ECE6F3"),
		"cell_same_num": Color("#E4DCF4"),
		"cell_diag": Color("#EDE7F4"),
		"cell_given_text": Color("#241C30"),
		"cell_user_text": Color("#5D479B"),
		"cell_hint_text": Color("#3D8B6C"),
		"cell_note_text": Color("#6D607D"),
	},
	"midnight": {
		"name": "Midnight Ink",
		"is_dark": true,
		"bg": Color("#13161C"),
		"surface": Color("#1C212B"),
		"surface_alt": Color("#252B37"),
		"surface_elevated": Color("#232936"),
		"border": Color("#323A4A"),
		"grid_thin": Color("#2E3645"),
		"grid_thick": Color("#8A96AD"),
		"text_primary": Color("#EDF1F7"),
		"text_secondary": Color("#9AA5B8"),
		"text_muted": Color("#667185"),
		"accent": Color("#63A4FF"),
		"accent_soft": Color("#233958"),
		"accent_text": Color("#0E1520"),
		"secondary": Color("#F09D51"),
		"secondary_soft": Color("#3D2B1B"),
		"success": Color("#57C28D"),
		"success_soft": Color("#1B3B2B"),
		"error": Color("#F06A6A"),
		"error_soft": Color("#422024"),
		"cell_selected": Color("#2B4870"),
		"cell_peer": Color("#222834"),
		"cell_same_num": Color("#243A57"),
		"cell_diag": Color("#202633"),
		"cell_given_text": Color("#EEF2F8"),
		"cell_user_text": Color("#78B4FF"),
		"cell_hint_text": Color("#62D49B"),
		"cell_note_text": Color("#8A95A8"),
	},
}


func _ready() -> void:
	load_settings()


func get_theme() -> Dictionary:
	return themes.get(current_theme_id, themes["paper"])


func c(key: String) -> Color:
	var t: Dictionary = get_theme()
	return t.get(key, Color.MAGENTA)


func set_theme_id(id: String) -> void:
	if not themes.has(id) or current_theme_id == id:
		return
	current_theme_id = id
	save_settings()
	theme_changed.emit(id)


func cycle_theme() -> void:
	var idx: int = THEME_ORDER.find(current_theme_id)
	var next_idx: int = (idx + 1) % THEME_ORDER.size()
	set_theme_id(THEME_ORDER[next_idx])


func make_box(
	bg_color: Color,
	radius: int = 18,
	border_color: Color = Color.TRANSPARENT,
	border_width: int = 0,
	shadow_alpha: float = 0.0
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_color
	sb.set_corner_radius_all(radius)
	if border_width > 0 and border_color.a > 0.0:
		sb.border_color = border_color
		sb.set_border_width_all(border_width)
	if shadow_alpha > 0.0:
		sb.shadow_color = Color(0, 0, 0, shadow_alpha)
		sb.shadow_size = 10
		sb.shadow_offset = Vector2(0, 4)
	return sb


func style_button(
	btn: Button,
	bg_color: Color,
	text_color: Color,
	radius: int = 18,
	border_color: Color = Color.TRANSPARENT,
	border_width: int = 0
) -> void:
	var is_clear: bool = bg_color.a <= 0.01
	var normal := make_box(bg_color, radius, border_color, border_width)
	var hover_col: Color = Color(text_color.r, text_color.g, text_color.b, 0.08) if is_clear else bg_color.lightened(0.06)
	var press_col: Color = Color(text_color.r, text_color.g, text_color.b, 0.14) if is_clear else bg_color.darkened(0.08)
	var dis_col: Color = Color.TRANSPARENT if is_clear else bg_color.lerp(c("bg"), 0.45)
	var hover := make_box(hover_col, radius, border_color, border_width)
	var pressed := make_box(press_col, radius, border_color, border_width)
	var disabled := make_box(dis_col, radius, border_color, border_width)

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("focus", hover)
	btn.add_theme_stylebox_override("disabled", disabled)

	btn.add_theme_color_override("font_color", text_color)
	btn.add_theme_color_override("font_hover_color", text_color)
	btn.add_theme_color_override("font_pressed_color", text_color)
	btn.add_theme_color_override("font_focus_color", text_color)
	btn.add_theme_color_override("font_disabled_color", Color(text_color.r, text_color.g, text_color.b, 0.42))


func save_settings() -> void:
	var data := {
		"theme_id": current_theme_id,
		"sound_enabled": sound_enabled,
		"haptics_enabled": haptics_enabled,
		"highlight_peers": highlight_peers,
		"highlight_same_numbers": highlight_same_numbers,
		"auto_clear_notes": auto_clear_notes,
	}
	var file := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(data))
	settings_changed.emit()


func load_settings() -> void:
	if not FileAccess.file_exists(SETTINGS_PATH):
		return
	var file := FileAccess.open(SETTINGS_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if parsed is Dictionary:
		var d: Dictionary = parsed
		var tid: String = str(d.get("theme_id", "paper"))
		if themes.has(tid):
			current_theme_id = tid
		sound_enabled = bool(d.get("sound_enabled", true))
		haptics_enabled = bool(d.get("haptics_enabled", true))
		highlight_peers = bool(d.get("highlight_peers", true))
		highlight_same_numbers = bool(d.get("highlight_same_numbers", true))
		auto_clear_notes = bool(d.get("auto_clear_notes", true))
