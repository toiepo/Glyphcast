class_name SkillBarDrawer
extends RefCounted


static func draw_skill_slot(
	canvas: CanvasItem, s: SkillData, c: Vector2, r: float,
	cd_rem: float, cd_total: float, ready: bool, over_cinder: bool,
	is_hidden: bool, pulse_t: float, icon_tex: Texture2D
) -> void:
	var font := ThemeDB.fallback_font
	var col: Color = Color(1.0, 0.9, 0.3) if over_cinder else s.accent_color
	var gold_rim := Color(1.0, 0.86, 0.30)
	var arcane_rim := Color(0.82, 0.48, 1.0)

	if is_hidden:
		var pulse_a: float = 0.22 + 0.14 * sin(pulse_t * 1.4)
		draw_octagon(canvas, c, r + 4.0, Color(arcane_rim.r, arcane_rim.g, arcane_rim.b, pulse_a if ready else 0.08), Color(0, 0, 0, 0), 0.0)
		draw_octagon(canvas, c, r + 2.2, Color(0.11, 0.05, 0.18, 0.96), Color(gold_rim.r, gold_rim.g, gold_rim.b, 0.92 if ready else 0.38), 1.5)
		draw_octagon(canvas, c, r, Color(0.13, 0.07, 0.22, 0.90 if ready else 0.48), Color(arcane_rim.r, arcane_rim.g, arcane_rim.b, 0.96 if ready else 0.4), 1.5)
		for k in range(4):
			var a: float = PI * 0.5 * float(k) + PI * 0.25
			var dv: Vector2 = (c + Vector2(cos(a), sin(a)) * (r + 2.0)).round()
			canvas.draw_rect(Rect2(dv - Vector2(1.5, 1.5), Vector2(3, 3)), gold_rim if ready else Color(0.55, 0.45, 0.3))
	else:
		draw_octagon(canvas, c, r + 2.0, Color(0.06, 0.05, 0.11, 0.96), Color(0.76, 0.62, 0.28, 0.72 if ready else 0.25), 1.0)
		draw_octagon(canvas, c, r, Color(0.08, 0.07, 0.14, 0.85 if ready else 0.45), Color(col.r, col.g, col.b, 0.98 if ready else 0.38), 2.0 if over_cinder else 1.5)

	if icon_tex != null:
		var t_col := Color(1, 1, 1, 0.98 if ready else 0.36)
		var inset: float = r - 3.0
		canvas.draw_texture_rect(icon_tex, Rect2((c - Vector2(inset, inset)).round(), Vector2(inset * 2.0, inset * 2.0).round()), false, t_col)
	else:
		canvas.draw_string_outline(font, Vector2(c.x - 16, c.y + 2), s.short_label, HORIZONTAL_ALIGNMENT_CENTER, 32, 7, 2, Color(0.03, 0.02, 0.06, 1.0))
		canvas.draw_string(font, Vector2(c.x - 16, c.y + 2), s.short_label, HORIZONTAL_ALIGNMENT_CENTER, 32, 7, Color(1, 1, 1, 0.95 if ready else 0.4))

	if is_hidden:
		var tag_rect := Rect2((c + Vector2(-9, -r - 6.0)).round(), Vector2(18, 10))
		canvas.draw_rect(tag_rect, Color(0.14, 0.06, 0.22, 0.96))
		canvas.draw_rect(tag_rect, gold_rim, false, 1.0)
		canvas.draw_string_outline(font, tag_rect.position + Vector2(0, 8), "ẨN", HORIZONTAL_ALIGNMENT_CENTER, 18, 7, 2, Color(0.03, 0.02, 0.06, 1.0))
		canvas.draw_string(font, tag_rect.position + Vector2(0, 8), "ẨN", HORIZONTAL_ALIGNMENT_CENTER, 18, 7, gold_rim)

	if cd_rem <= 0.0:
		var mp_str: String = "%d" % int(round(s.mana_cost))
		var mp_rect := Rect2((c + Vector2(-8, r - 5.0)).round(), Vector2(16, 10))
		canvas.draw_rect(mp_rect, Color(0.04, 0.05, 0.11, 0.96))
		canvas.draw_rect(mp_rect, gold_rim if is_hidden else Color(0.84, 0.68, 0.3, 0.9), false, 1.0)
		canvas.draw_string_outline(font, mp_rect.position + Vector2(0, 8), mp_str, HORIZONTAL_ALIGNMENT_CENTER, 16, 7, 2, Color(0.02, 0.02, 0.05, 1.0))
		canvas.draw_string(font, mp_rect.position + Vector2(0, 8), mp_str, HORIZONTAL_ALIGNMENT_CENTER, 16, 7, Color(0.68, 0.96, 1.0) if ready else Color(0.85, 0.62, 0.66))
	else:
		draw_radial_cd(canvas, c, r - 1.0, clampf(cd_rem / maxf(0.5, cd_total), 0.0, 1.0), Color(0.03, 0.03, 0.06, 0.78))
		canvas.draw_string_outline(font, Vector2(c.x - 16, c.y + 4), "%.1f" % cd_rem, HORIZONTAL_ALIGNMENT_CENTER, 32, 9, 2, Color(0.02, 0.02, 0.05, 1.0))
		canvas.draw_string(font, Vector2(c.x - 16, c.y + 4), "%.1f" % cd_rem, HORIZONTAL_ALIGNMENT_CENTER, 32, 9, Color.WHITE)


static func draw_cast_button(canvas: CanvasItem, center: Vector2, radius: float, held: bool, pulse_t: float) -> void:
	var font := ThemeDB.fallback_font
	var cr: float = radius - (2.0 if held else 0.0)
	var gold := Color(1.0, 0.84, 0.28)
	var bronze := Color(0.68, 0.48, 0.18)
	var glow_pulse: float = 0.14 + 0.08 * sin(pulse_t)
	draw_octagon(canvas, center, cr + 4.5, Color(1.0, 0.76, 0.22, 0.28 if held else glow_pulse), Color(0, 0, 0, 0), 0.0)
	draw_octagon(canvas, center, cr + 2.0, Color(0.11, 0.08, 0.04, 0.96), bronze, 1.5)
	draw_octagon(canvas, center, cr, Color(0.24, 0.17, 0.05, 0.96 if held else 0.9), gold if not held else Color.WHITE, 2.0)
	for k in range(4):
		var a: float = PI * 0.5 * float(k)
		var dv: Vector2 = (center + Vector2(cos(a), sin(a)) * (cr + 2.0)).round()
		canvas.draw_rect(Rect2(dv - Vector2(2, 2), Vector2(4, 4)), gold)
		canvas.draw_rect(Rect2(dv - Vector2(1, 1), Vector2(2, 2)), Color(0.45, 0.95, 0.92))
	draw_octagon(canvas, center, cr - 5.0, Color(0, 0, 0, 0), Color(gold.r, gold.g, gold.b, 0.55), 1.0)
	canvas.draw_string_outline(font, Vector2(center.x - 24, center.y + 2), "CAST", HORIZONTAL_ALIGNMENT_CENTER, 48, 11, 2, Color(0.05, 0.03, 0.02, 1.0))
	canvas.draw_string(font, Vector2(center.x - 24, center.y + 2), "CAST", HORIZONTAL_ALIGNMENT_CENTER, 48, 11, Color(1.0, 0.98, 0.88))
	canvas.draw_string_outline(font, Vector2(center.x - 24, center.y + 13), "ĐÁNH", HORIZONTAL_ALIGNMENT_CENTER, 48, 7, 2, Color(0.05, 0.03, 0.02, 1.0))
	canvas.draw_string(font, Vector2(center.x - 24, center.y + 13), "ĐÁNH", HORIZONTAL_ALIGNMENT_CENTER, 48, 7, Color(gold.r, gold.g, gold.b, 0.98))


static func draw_radial_cd(canvas: CanvasItem, center: Vector2, radius: float, ratio: float, color: Color) -> void:
	if ratio <= 0.01:
		return
	var steps: int = maxi(3, int(round(ratio * 24.0)))
	var pts := PackedVector2Array()
	pts.append(center)
	var start_a: float = -PI * 0.5
	var end_a: float = start_a + TAU * ratio
	for i in range(steps + 1):
		var a: float = lerpf(start_a, end_a, float(i) / float(steps))
		pts.append(center + Vector2(cos(a), sin(a)) * radius)
	canvas.draw_colored_polygon(pts, color)


static func draw_octagon(canvas: CanvasItem, center: Vector2, radius: float, fill: Color, border: Color, border_w: float) -> void:
	var k: float = radius * 0.42
	var cx: float = roundf(center.x)
	var cy: float = roundf(center.y)
	var r: float = roundf(radius)
	var pts := PackedVector2Array([
		Vector2(cx - k, cy - r), Vector2(cx + k, cy - r),
		Vector2(cx + r, cy - k), Vector2(cx + r, cy + k),
		Vector2(cx + k, cy + r), Vector2(cx - k, cy + r),
		Vector2(cx - r, cy + k), Vector2(cx - r, cy - k),
	])
	if fill.a > 0.01:
		canvas.draw_colored_polygon(pts, fill)
	if border.a > 0.01 and border_w > 0.0:
		canvas.draw_polyline(pts + PackedVector2Array([pts[0]]), border, border_w)
