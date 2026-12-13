class_name UITheme
extends RefCounted

static var _font_bold: FontVariation
static var _font_regular: FontVariation
static var _shared_theme: Theme


static func get_bold_font() -> FontVariation:
	if _font_bold == null:
		_font_bold = _make_font("res://assets/fonts/Spectral-Bold.ttf")
	return _font_bold


static func get_regular_font() -> FontVariation:
	if _font_regular == null:
		_font_regular = _make_font("res://assets/fonts/Spectral-Regular.ttf")
	return _font_regular


static func _make_font(ttf_path: String) -> FontVariation:
	var fv := FontVariation.new()
	fv.base_font = load(ttf_path)
	fv.fallbacks = [
		load("res://assets/fonts/NotoSansSymbols2-Regular.ttf"),
		load("res://assets/fonts/NotoEmoji-Regular.ttf"),
	]
	return fv


static func get_theme() -> Theme:
	if _shared_theme != null:
		return _shared_theme
	var t := Theme.new()
	var regular := get_regular_font()
	var bold := get_bold_font()
	t.default_font = regular
	t.default_font_size = 18

	# Museum-grade PanelContainer style (deep mythic obsidian-indigo with antique gold hairline)
	var panel_sb := StyleBoxFlat.new()
	panel_sb.bg_color = Color(0.055, 0.04, 0.082, 0.90)
	panel_sb.border_color = Color(0.90, 0.73, 0.36, 0.86)
	panel_sb.set_border_width_all(1)
	panel_sb.border_width_top = 2
	panel_sb.set_corner_radius_all(10)
	panel_sb.content_margin_left = 24
	panel_sb.content_margin_right = 24
	panel_sb.content_margin_top = 16
	panel_sb.content_margin_bottom = 16
	panel_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.60)
	panel_sb.shadow_size = 18
	panel_sb.shadow_offset = Vector2(0, 5)
	t.set_stylebox("panel", "PanelContainer", panel_sb)

	# Restrained luxury Button styles (deep royal crimson-obsidian with burnished gold rim)
	var btn_normal := StyleBoxFlat.new()
	btn_normal.bg_color = Color(0.14, 0.065, 0.095, 0.92)
	btn_normal.border_color = Color(0.88, 0.70, 0.34, 0.90)
	btn_normal.set_border_width_all(1)
	btn_normal.border_width_top = 2
	btn_normal.set_corner_radius_all(7)
	btn_normal.content_margin_left = 20
	btn_normal.content_margin_right = 20
	btn_normal.content_margin_top = 9
	btn_normal.content_margin_bottom = 9
	btn_normal.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
	btn_normal.shadow_size = 6
	btn_normal.shadow_offset = Vector2(0, 2)

	var btn_hover := btn_normal.duplicate()
	btn_hover.bg_color = Color(0.28, 0.11, 0.12, 0.96)
	btn_hover.border_color = Color(1.0, 0.86, 0.48, 1.0)

	var btn_pressed := btn_normal.duplicate()
	btn_pressed.bg_color = Color(0.42, 0.16, 0.11, 1.0)
	btn_pressed.border_color = Color(1.0, 0.92, 0.60, 1.0)

	var btn_disabled := btn_normal.duplicate()
	btn_disabled.bg_color = Color(0.08, 0.07, 0.10, 0.55)
	btn_disabled.border_color = Color(0.45, 0.40, 0.32, 0.45)

	t.set_stylebox("normal", "Button", btn_normal)
	t.set_stylebox("hover", "Button", btn_hover)
	t.set_stylebox("pressed", "Button", btn_pressed)
	t.set_stylebox("focus", "Button", btn_hover)
	t.set_stylebox("disabled", "Button", btn_disabled)
	t.set_font("font", "Button", bold)
	t.set_font_size("font_size", "Button", 18)
	t.set_color("font_color", "Button", Color(0.98, 0.94, 0.84))
	t.set_color("font_hover_color", "Button", Color(1.0, 0.98, 0.90))
	t.set_color("font_pressed_color", "Button", Color(1.0, 0.90, 0.65))
	t.set_color("font_disabled_color", "Button", Color(0.62, 0.58, 0.52, 0.65))

	# Label defaults
	t.set_font("font", "Label", regular)
	t.set_color("font_color", "Label", Color(0.97, 0.93, 0.84))

	# ProgressBar styles
	var pb_bg := StyleBoxFlat.new()
	pb_bg.bg_color = Color(0.05, 0.04, 0.08, 0.88)
	pb_bg.border_color = Color(0.78, 0.62, 0.28, 0.82)
	pb_bg.set_border_width_all(1)
	pb_bg.set_corner_radius_all(4)

	var pb_fill := StyleBoxFlat.new()
	pb_fill.bg_color = Color(0.96, 0.72, 0.24, 0.96)
	pb_fill.set_corner_radius_all(3)

	t.set_stylebox("background", "ProgressBar", pb_bg)
	t.set_stylebox("fill", "ProgressBar", pb_fill)

	_shared_theme = t
	return _shared_theme
