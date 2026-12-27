class_name HudDrawer
extends RefCounted

const COL_METAL_BG := Color(0.051, 0.075, 0.129, 0.84)
const COL_GOLD := Color(0.84, 0.70, 0.36, 0.88)
const COL_GOLD_DIM := Color(0.45, 0.86, 0.96, 0.50)
const COL_TEAL := Color(0.133, 0.827, 0.933, 0.92)
const COL_CRIMSON := Color(0.937, 0.267, 0.267, 1.0)


static func style_top_buttons(preset_btn: Button, reset_btn: Button) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = COL_METAL_BG
	normal.border_color = COL_GOLD_DIM
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(2)
	normal.content_margin_left = 2.0
	normal.content_margin_right = 2.0
	normal.content_margin_top = 1.0
	normal.content_margin_bottom = 1.0
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.18, 0.15, 0.26, 0.98)
	pressed.border_color = COL_GOLD
	for btn in [preset_btn, reset_btn]:
		if btn == null:
			continue
		btn.add_theme_stylebox_override("normal", normal)
		btn.add_theme_stylebox_override("hover", pressed)
		btn.add_theme_stylebox_override("pressed", pressed)
		btn.add_theme_stylebox_override("focus", pressed)
		btn.add_theme_color_override("font_color", Color(1.0, 0.95, 0.78))
		btn.add_theme_color_override("font_outline_color", Color(0.04, 0.03, 0.07, 1.0))
		btn.add_theme_constant_override("outline_size", 2)
		btn.add_theme_font_size_override("font_size", 8)


static func draw_hud(canvas: CanvasItem, data: Dictionary) -> void:
	var font := ThemeDB.fallback_font
	var portrait_tex := data.get("portrait_tex") as Texture2D
	var hero_name: String = String(data.get("hero_name", ""))
	var hero_lv: int = int(data.get("hero_lv", 1))
	var boss_box := data.get("boss_box") as Control
	var kill_combo: int = int(data.get("kill_combo", 0))
	var hp_ratio: float = float(data.get("hp_ratio", 1.0))
	var danger_pulse: float = float(data.get("danger_pulse", 0.0))
	var canvas_size: Vector2 = data.get("canvas_size", Vector2(480, 270))
	var glyphs: int = int(data.get("glyphs", 0))
	var boss_quote: String = String(data.get("boss_quote", ""))
	var boss_accent: Color = data.get("boss_accent", COL_TEAL) as Color

	# 1. Top-left Minimal Dark Glass Hero Portrait + HP/MP + Level Cluster
	canvas.draw_rect(Rect2(Vector2(4, 3), Vector2(150, 28)), COL_METAL_BG)
	canvas.draw_rect(Rect2(Vector2(4, 3), Vector2(150, 28)), COL_GOLD_DIM, false, 1.0)
	var p_rect := Rect2(Vector2(7, 4), Vector2(26, 26))
	canvas.draw_rect(p_rect, Color(0.04, 0.035, 0.07, 1.0))
	if portrait_tex != null:
		canvas.draw_texture_rect(portrait_tex, p_rect.grow(-1.0), false)
	canvas.draw_rect(p_rect, COL_GOLD, false, 1.0)
	canvas.draw_rect(Rect2(Vector2(35, 5), Vector2(116, 12)), COL_GOLD_DIM, false, 1.0)
	canvas.draw_rect(Rect2(Vector2(35, 17), Vector2(100, 11)), Color(COL_TEAL.r, COL_TEAL.g, COL_TEAL.b, 0.65), false, 1.0)

	var lv_rect := Rect2(Vector2(135, 17), Vector2(16, 11))
	canvas.draw_rect(lv_rect, Color(0.11, 0.09, 0.18, 0.96))
	canvas.draw_rect(lv_rect, COL_GOLD_DIM, false, 1.0)
	canvas.draw_string(font, lv_rect.position + Vector2(0, 8.5), "L%d" % hero_lv, HORIZONTAL_ALIGNMENT_CENTER, lv_rect.size.x, 7, Color(1.0, 0.92, 0.56))

	# Hero name + level + 3 glowing diamond pips (ẤN ◇ ◇ ◇)
	if not hero_name.is_empty():
		var tag: String = "%s L%d" % [hero_name, hero_lv]
		var tag_rect := Rect2(Vector2(4, 33), Vector2(150, 14))
		canvas.draw_rect(tag_rect, COL_METAL_BG)
		canvas.draw_rect(tag_rect, Color(COL_GOLD.r, COL_GOLD.g, COL_GOLD.b, 0.48), false, 1.0)
		var tag_pos := tag_rect.position + Vector2(4, 10)
		canvas.draw_string_outline(font, tag_pos, tag, HORIZONTAL_ALIGNMENT_LEFT, 96, 7, 2, Color(0.03, 0.04, 0.08, 1.0))
		canvas.draw_string(font, tag_pos, tag, HORIZONTAL_ALIGNMENT_LEFT, 96, 7, Color(0.96, 0.94, 0.88))
		canvas.draw_string(font, tag_rect.position + Vector2(100, 10), "ẤN", HORIZONTAL_ALIGNMENT_LEFT, 16, 7, COL_TEAL)
		for gi in range(3):
			var dc := tag_rect.position + Vector2(118.0 + float(gi) * 10.5, 7.0)
			var pts := PackedVector2Array([dc + Vector2(0, -3.5), dc + Vector2(3.5, 0), dc + Vector2(0, 3.5), dc + Vector2(-3.5, 0)])
			if gi < glyphs:
				canvas.draw_colored_polygon(pts, Color(1.0, 0.90, 0.36) if glyphs >= 3 else COL_TEAL)
			else:
				canvas.draw_colored_polygon(pts, Color(0.10, 0.14, 0.22, 0.9))
			var ol := pts.duplicate(); ol.append(pts[0])
			canvas.draw_polyline(ol, COL_GOLD if gi < glyphs else Color(0.45, 0.56, 0.72, 0.75), 1.0)

	# 2. Center Wave & Glyph Crest Box (Dark Glass)
	canvas.draw_rect(Rect2(Vector2(174, 3), Vector2(112, 27)), COL_METAL_BG)
	canvas.draw_rect(Rect2(Vector2(174, 3), Vector2(112, 27)), Color(COL_TEAL.r, COL_TEAL.g, COL_TEAL.b, 0.55), false, 1.0)

	# 3. Top-right Gold Pill Frame (Dark Glass)
	canvas.draw_rect(Rect2(Vector2(320, 5), Vector2(64, 19)), COL_METAL_BG)
	canvas.draw_rect(Rect2(Vector2(320, 5), Vector2(64, 19)), Color(COL_GOLD.r, COL_GOLD.g, COL_GOLD.b, 0.55), false, 1.0)

	# 4. Sleek Boss Bar Bezel + subtle quote backdrop strip when visible
	if boss_box != null and boss_box.visible:
		canvas.draw_rect(Rect2(boss_box.position - Vector2(3, 2), boss_box.size + Vector2(6, 4)), COL_METAL_BG)
		canvas.draw_rect(Rect2(boss_box.position - Vector2(3, 2), boss_box.size + Vector2(6, 4)), COL_CRIMSON, false, 1.0)
		if not boss_quote.is_empty():
			var qr := Rect2(Vector2(112, boss_box.position.y + boss_box.size.y + 3.0), Vector2(256, 14))
			canvas.draw_rect(qr, Color(0.05, 0.075, 0.13, 0.72))
			canvas.draw_line(Vector2(qr.position.x + 12, qr.end.y), Vector2(qr.end.x - 12, qr.end.y), Color(boss_accent.r, boss_accent.g, boss_accent.b, 0.55), 1.0)

	# 5. Live Kill Combo pixel badge (clear of hero pill y=33..47)
	if kill_combo >= 3:
		var cb_rect := Rect2(Vector2(4, 50), Vector2(78, 16))
		var pulse_c: float = 0.78 + 0.22 * sin(danger_pulse)
		PixelUiTheme.draw_pixel_box(canvas, cb_rect, Color(0.16, 0.08, 0.04, 0.94), Color(1.0, 0.72, 0.22, pulse_c), Color(1.0, 0.94, 0.56))
		var txt: String = "COMBO x%d" % kill_combo
		canvas.draw_string_outline(font, cb_rect.position + Vector2(0, 12), txt, HORIZONTAL_ALIGNMENT_CENTER, cb_rect.size.x, 8, 2, Color(0.05, 0.02, 0.02))
		canvas.draw_string(font, cb_rect.position + Vector2(0, 12), txt, HORIZONTAL_ALIGNMENT_CENTER, cb_rect.size.x, 8, Color(1.0, 0.9, 0.34))

	# 6. Low-HP Danger Vignette
	if hp_ratio > 0.0 and hp_ratio < 0.28:
		var a: float = (0.35 + 0.3 * absf(sin(danger_pulse))) * (1.0 - hp_ratio / 0.28)
		canvas.draw_rect(Rect2(Vector2.ZERO, canvas_size), Color(0.95, 0.14, 0.22, a), false, 8.0)
