class_name PixelUiTheme
extends RefCounted

static var _theme: Theme = null
static var _panel_cache: Dictionary = {}
static var _btn_box_cache: Dictionary = {}


static func get_theme() -> Theme:
	if _theme != null:
		return _theme
	var th := Theme.new()

	# Crisp high-contrast fonts & pixel outline on all Labels/Buttons
	th.set_font_size("font_size", "Label", 9)
	th.set_color("font_color", "Label", Color(0.98, 0.97, 0.95))
	th.set_color("font_outline_color", "Label", Color(0.04, 0.03, 0.08, 1.0))
	th.set_constant("outline_size", "Label", 2)
	th.set_font_size("font_size", "Button", 8)

	# 9-slice Pixel Art Buttons (32x24, tex_margin=4)
	var btn_map := {
		"normal": "res://assets/ui/btn_normal.png",
		"hover": "res://assets/ui/btn_hover.png",
		"pressed": "res://assets/ui/btn_pressed.png",
		"disabled": "res://assets/ui/btn_disabled.png",
		"focus": "res://assets/ui/btn_hover.png",
	}
	for state_name in btn_map.keys():
		var sb := _make_box(String(btn_map[state_name]), 4, 6, 3, 6, 3)
		if sb != null:
			th.set_stylebox(state_name, "Button", sb)

	th.set_color("font_color", "Button", Color(1.0, 0.97, 0.91))
	th.set_color("font_hover_color", "Button", Color(1.0, 1.0, 0.96))
	th.set_color("font_pressed_color", "Button", Color(1.0, 0.9, 0.56))
	th.set_color("font_disabled_color", "Button", Color(0.62, 0.64, 0.72))
	th.set_color("font_outline_color", "Button", Color(0.04, 0.03, 0.08, 1.0))
	th.set_constant("outline_size", "Button", 2)

	# ProgressBar crisp dark track + vibrant gold fill
	var prog_bg := _make_box("res://assets/ui/progress_bg.png", 3, 1, 1, 1, 1)
	if prog_bg != null:
		th.set_stylebox("background", "ProgressBar", prog_bg)
	var prog_fill := _make_box("res://assets/ui/progress_fill_gold.png", 3, 1, 1, 1, 1)
	if prog_fill != null:
		th.set_stylebox("fill", "ProgressBar", prog_fill)

	# Default gold-trimmed Dark Fantasy PanelContainer
	var panel_sb := make_panel_box("gold")
	if panel_sb != null:
		th.set_stylebox("panel", "PanelContainer", panel_sb)

	_theme = th
	return _theme


static func apply_to_tree(ctrl: Control) -> void:
	if ctrl == null:
		return
	ctrl.theme = get_theme()
	ctrl.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


static func make_panel_box(kind: String = "gold") -> StyleBoxTexture:
	if _panel_cache.has(kind):
		return _panel_cache[kind] as StyleBoxTexture
	var path: String = "res://assets/ui/panel_dark_gold.png"
	var cm_h: float = 7.0
	var cm_v: float = 5.0
	var tm: float = 5.0
	if kind == "teal":
		path = "res://assets/ui/panel_teal.png"
	elif kind == "crimson":
		path = "res://assets/ui/panel_crimson.png"
	elif kind == "sub":
		path = "res://assets/ui/panel_sub.png"
		tm = 4.0
		cm_h = 5.0
		cm_v = 4.0
	var sb := _make_box(path, tm, cm_h, cm_v, cm_h, cm_v)
	_panel_cache[kind] = sb
	return sb


static func make_progress_fill(kind: String = "gold") -> StyleBoxTexture:
	var path := "res://assets/ui/progress_fill_teal.png" if kind == "teal" else "res://assets/ui/progress_fill_gold.png"
	return _make_box(path, 3, 1, 1, 1, 1)


static func style_button(btn: Button, kind: String = "normal") -> void:
	if btn == null:
		return
	var tex_path := "res://assets/ui/btn_normal.png"
	if kind == "gold" or kind == "selected":
		tex_path = "res://assets/ui/btn_gold.png"
	elif kind == "teal":
		tex_path = "res://assets/ui/btn_teal.png"
	elif kind == "green":
		tex_path = "res://assets/ui/btn_green.png"
	elif kind == "crimson":
		tex_path = "res://assets/ui/btn_crimson.png"
	elif kind == "muted":
		tex_path = "res://assets/ui/btn_disabled.png"

	var sb_norm: StyleBoxTexture = _get_cached_btn_box(tex_path)
	var sb_hov: StyleBoxTexture = _get_cached_btn_box("res://assets/ui/btn_hover.png") if kind == "normal" else sb_norm
	var sb_prs: StyleBoxTexture = _get_cached_btn_box("res://assets/ui/btn_pressed.png")
	var sb_dis: StyleBoxTexture = _get_cached_btn_box("res://assets/ui/btn_disabled.png")
	if sb_norm != null:
		btn.add_theme_stylebox_override("normal", sb_norm)
		btn.add_theme_stylebox_override("focus", sb_hov if sb_hov != null else sb_norm)
	if sb_hov != null:
		btn.add_theme_stylebox_override("hover", sb_hov)
	if sb_prs != null:
		btn.add_theme_stylebox_override("pressed", sb_prs)
	if sb_dis != null:
		btn.add_theme_stylebox_override("disabled", sb_dis)
	btn.add_theme_color_override("font_color", Color(1.0, 0.97, 0.91))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 0.96))
	btn.add_theme_color_override("font_pressed_color", Color(1.0, 0.9, 0.56))
	btn.add_theme_color_override("font_disabled_color", Color(0.62, 0.64, 0.72))
	btn.add_theme_color_override("font_outline_color", Color(0.04, 0.03, 0.08, 1.0))
	btn.add_theme_constant_override("outline_size", 2)


static func style_framed_button(btn: Button, border_col: Color, bg_col: Color = Color(0.09, 0.08, 0.15, 0.96), border_w: int = 1) -> void:
	if btn == null:
		return
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_color = border_col
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(3)
	sb.content_margin_left = 5.0
	sb.content_margin_right = 5.0
	sb.content_margin_top = 3.0
	sb.content_margin_bottom = 3.0
	var hov := sb.duplicate() as StyleBoxFlat
	hov.bg_color = bg_col.lightened(0.12)
	hov.border_color = border_col.lightened(0.2)
	var prs := sb.duplicate() as StyleBoxFlat
	prs.bg_color = bg_col.darkened(0.15)
	var dis := sb.duplicate() as StyleBoxFlat
	dis.bg_color = Color(0.07, 0.07, 0.11, 0.85)
	dis.border_color = Color(0.32, 0.34, 0.42, 0.7)
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", hov)
	btn.add_theme_stylebox_override("focus", hov)
	btn.add_theme_stylebox_override("pressed", prs)
	btn.add_theme_stylebox_override("disabled", dis)
	btn.add_theme_color_override("font_color", Color(1.0, 0.97, 0.91))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 0.96))
	btn.add_theme_color_override("font_disabled_color", Color(0.62, 0.64, 0.72))
	btn.add_theme_color_override("font_outline_color", Color(0.04, 0.03, 0.08, 1.0))
	btn.add_theme_constant_override("outline_size", 2)


static func make_accent_row_box(accent: Color, highlighted: bool = false) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.10, 0.09, 0.16, 0.96) if not highlighted else Color(0.14, 0.12, 0.20, 0.98)
	sb.border_color = Color(accent.r, accent.g, accent.b, 0.82 if not highlighted else 1.0)
	sb.border_width_left = 3
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.set_corner_radius_all(3)
	sb.content_margin_left = 6.0
	sb.content_margin_right = 6.0
	sb.content_margin_top = 3.0
	sb.content_margin_bottom = 3.0
	return sb


static func _get_cached_btn_box(tex_path: String) -> StyleBoxTexture:
	if _btn_box_cache.has(tex_path):
		return _btn_box_cache[tex_path] as StyleBoxTexture
	var sb := _make_box(tex_path, 4, 6, 3, 6, 3)
	_btn_box_cache[tex_path] = sb
	return sb


static func _make_box(tex_path: String, tex_margin: float, cl: float, ct: float, cr: float, cb: float) -> StyleBoxTexture:
	if not ResourceLoader.exists(tex_path):
		return null
	var tex := load(tex_path) as Texture2D
	if tex == null:
		return null
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	sb.texture_margin_left = tex_margin
	sb.texture_margin_top = tex_margin
	sb.texture_margin_right = tex_margin
	sb.texture_margin_bottom = tex_margin
	sb.content_margin_left = cl
	sb.content_margin_top = ct
	sb.content_margin_right = cr
	sb.content_margin_bottom = cb
	sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	sb.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	return sb


# Crisp notched pixel-art rectangle for custom _draw() HUD & banners
static func draw_pixel_box(canvas: CanvasItem, rect: Rect2, fill: Color, border: Color, highlight: Color) -> void:
	var r := Rect2(rect.position.round(), rect.size.round())
	var x: float = r.position.x
	var y: float = r.position.y
	var w: float = r.size.x
	var h: float = r.size.y
	var pts := PackedVector2Array([
		Vector2(x + 2, y), Vector2(x + w - 2, y),
		Vector2(x + w, y + 2), Vector2(x + w, y + h - 2),
		Vector2(x + w - 2, y + h), Vector2(x + 2, y + h),
		Vector2(x, y + h - 2), Vector2(x, y + 2),
	])
	canvas.draw_colored_polygon(pts, fill)
	canvas.draw_polyline(pts + PackedVector2Array([pts[0]]), Color(0.04, 0.03, 0.07, 1.0), 1.0)
	canvas.draw_rect(Rect2(x + 1, y + 1, w - 2, h - 2), border, false, 1.0)
	canvas.draw_line(Vector2(x + 2, y + 1), Vector2(x + w - 2, y + 1), highlight, 1.0)
	for rv in [Vector2(x + 1, y + 1), Vector2(x + w - 3, y + 1), Vector2(x + 1, y + h - 3), Vector2(x + w - 3, y + h - 3)]:
		canvas.draw_rect(Rect2(rv, Vector2(2, 2)), highlight)
