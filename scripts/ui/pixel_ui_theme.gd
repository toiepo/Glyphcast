class_name PixelUiTheme
extends RefCounted

static var _theme: Theme = null
static var _panel_cache: Dictionary = {}


static func get_theme() -> Theme:
	if _theme != null:
		return _theme
	var th := Theme.new()

	# Crisp high-contrast fonts & pixel outline on all Labels/Buttons
	th.set_font_size("font_size", "Label", 9)
	th.set_color("font_color", "Label", Color(0.98, 0.98, 1.0))
	th.set_color("font_outline_color", "Label", Color(0.04, 0.03, 0.08, 1.0))
	th.set_constant("outline_size", "Label", 2)
	th.set_font_size("font_size", "Button", 9)

	# 9-slice Pixel Art Buttons
	var btn_map := {
		"normal": "res://assets/ui/btn_normal.png",
		"hover": "res://assets/ui/btn_hover.png",
		"pressed": "res://assets/ui/btn_pressed.png",
		"disabled": "res://assets/ui/btn_disabled.png",
		"focus": "res://assets/ui/btn_hover.png",
	}
	for state_name in btn_map.keys():
		var sb := _make_box(String(btn_map[state_name]), 6, 6, 3, 6, 4)
		if sb != null:
			th.set_stylebox(state_name, "Button", sb)

	th.set_color("font_color", "Button", Color(1.0, 0.95, 0.8))
	th.set_color("font_hover_color", "Button", Color(1.0, 1.0, 0.92))
	th.set_color("font_pressed_color", "Button", Color(0.95, 0.82, 0.42))
	th.set_color("font_disabled_color", "Button", Color(0.55, 0.56, 0.64))
	th.set_color("font_outline_color", "Button", Color(0.05, 0.04, 0.08, 1.0))
	th.set_constant("outline_size", "Button", 2)

	# Default gold-trimmed notched pixel PanelContainer
	var panel_sb := make_panel_box("gold")
	if panel_sb != null:
		th.set_stylebox("panel", "PanelContainer", panel_sb)

	_theme = th
	return _theme


static func apply_to_tree(ctrl: Control) -> void:
	if ctrl == null:
		return
	ctrl.theme = get_theme()
	ctrl.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


static func make_panel_box(kind: String = "gold") -> StyleBoxTexture:
	if _panel_cache.has(kind):
		return _panel_cache[kind] as StyleBoxTexture
	var path: String = "res://assets/ui/panel_dark_gold.png"
	if kind == "teal":
		path = "res://assets/ui/panel_teal.png"
	elif kind == "crimson":
		path = "res://assets/ui/panel_crimson.png"
	var sb := _make_box(path, 6, 7, 7, 7, 7)
	_panel_cache[kind] = sb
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
	sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	sb.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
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
	# Inset bevel border
	canvas.draw_rect(Rect2(x + 1, y + 1, w - 2, h - 2), border, false, 1.0)
	# Top highlight line + 4 corner pixel rivets
	canvas.draw_line(Vector2(x + 2, y + 1), Vector2(x + w - 2, y + 1), highlight, 1.0)
	for rv in [Vector2(x + 1, y + 1), Vector2(x + w - 3, y + 1), Vector2(x + 1, y + h - 3), Vector2(x + w - 3, y + h - 3)]:
		canvas.draw_rect(Rect2(rv, Vector2(2, 2)), highlight)
