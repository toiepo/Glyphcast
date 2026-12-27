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
		var pulse_a: float = 0.20 + 0.12 * sin(pulse_t * 1.4)
		draw_octagon(canvas, c, r + 3.0, Color(arcane_rim.r, arcane_rim.g, arcane_rim.b, pulse_a if ready else 0.08), Color(0, 0, 0, 0), 0.0)
		draw_octagon(canvas, c, r + 1.5, Color(0.08, 0.05, 0.15, 0.80), Color(gold_rim.r, gold_rim.g, gold_rim.b, 0.88 if ready else 0.36), 1.0)
		draw_octagon(canvas, c, r, Color(0.11, 0.07, 0.20, 0.78 if ready else 0.42), Color(arcane_rim.r, arcane_rim.g, arcane_rim.b, 0.90 if ready else 0.38), 1.1)
	else:
		draw_octagon(canvas, c, r + 1.2, Color(0.05, 0.06, 0.11, 0.78), Color(0.68, 0.58, 0.32, 0.65 if ready else 0.25), 0.8)
		draw_octagon(canvas, c, r, Color(0.07, 0.08, 0.14, 0.72 if ready else 0.40), Color(col.r, col.g, col.b, 0.88 if ready else 0.35), 1.4 if over_cinder else 1.0)

	if icon_tex != null:
		var t_col := Color(1, 1, 1, 0.94 if ready else 0.36)
		var inset: float = r - 2.5
		canvas.draw_texture_rect(icon_tex, Rect2((c - Vector2(inset, inset)).round(), Vector2(inset * 2.0, inset * 2.0).round()), false, t_col)
	else:
		canvas.draw_string_outline(font, Vector2(c.x - 14, c.y + 2), s.short_label, HORIZONTAL_ALIGNMENT_CENTER, 28, 7, 2, Color(0.03, 0.02, 0.06, 1.0))
		canvas.draw_string(font, Vector2(c.x - 14, c.y + 2), s.short_label, HORIZONTAL_ALIGNMENT_CENTER, 28, 7, Color(1, 1, 1, 0.95 if ready else 0.4))

	if is_hidden:
		var tag_rect := Rect2((c + Vector2(-8, -r - 5.0)).round(), Vector2(16, 8))
		canvas.draw_rect(tag_rect, Color(0.10, 0.06, 0.18, 0.88))
		canvas.draw_rect(tag_rect, gold_rim, false, 0.8)
		canvas.draw_string_outline(font, tag_rect.position + Vector2(0, 7), "ẤN", HORIZONTAL_ALIGNMENT_CENTER, 16, 7, 2, Color(0.03, 0.02, 0.06, 1.0))
		canvas.draw_string(font, tag_rect.position + Vector2(0, 7), "ẤN", HORIZONTAL_ALIGNMENT_CENTER, 16, 7, gold_rim)

	if cd_rem <= 0.0:
		var mp_str: String = "%d" % int(round(s.mana_cost))
		var mp_rect := Rect2((c + Vector2(-7, r - 4.0)).round(), Vector2(14, 8))
		canvas.draw_rect(mp_rect, Color(0.04, 0.06, 0.12, 0.86))
		canvas.draw_rect(mp_rect, gold_rim if is_hidden else Color(0.68, 0.60, 0.34, 0.78), false, 0.8)
		canvas.draw_string_outline(font, mp_rect.position + Vector2(0, 7), mp_str, HORIZONTAL_ALIGNMENT_CENTER, 14, 7, 2, Color(0.02, 0.02, 0.05, 1.0))
		canvas.draw_string(font, mp_rect.position + Vector2(0, 7), mp_str, HORIZONTAL_ALIGNMENT_CENTER, 14, 7, Color(0.68, 0.96, 1.0) if ready else Color(0.85, 0.62, 0.66))
	else:
		draw_radial_cd(canvas, c, r - 1.0, clampf(cd_rem / maxf(0.5, cd_total), 0.0, 1.0), Color(0.03, 0.03, 0.06, 0.78))
		canvas.draw_string_outline(font, Vector2(c.x - 12, c.y + 3), "%.1f" % cd_rem, HORIZONTAL_ALIGNMENT_CENTER, 24, 7, 2, Color(0.02, 0.02, 0.05, 1.0))
		canvas.draw_string(font, Vector2(c.x - 12, c.y + 3), "%.1f" % cd_rem, HORIZONTAL_ALIGNMENT_CENTER, 24, 7, Color.WHITE)


static func draw_cast_button(canvas: CanvasItem, center: Vector2, radius: float, held: bool, pulse_t: float) -> void:
	var font := ThemeDB.fallback_font
	var cr: float = radius - (1.5 if held else 0.0)
	var gold := Color(0.96, 0.84, 0.42)
	var glow_pulse: float = 0.09 + 0.06 * sin(pulse_t)
	draw_octagon(canvas, center, cr + 2.5, Color(1.0, 0.82, 0.32, 0.22 if held else glow_pulse), Color(0, 0, 0, 0), 0.0)
	draw_octagon(canvas, center, cr, Color(0.10, 0.11, 0.16, 0.76 if not held else 0.92), gold if not held else Color.WHITE, 1.2)
	# Crisp crossed sword glyph above compact "ĐÁNH" label
	canvas.draw_line(center + Vector2(-5, 0), center + Vector2(5, -10), Color(0.98, 0.98, 1.0, 0.92), 1.6)
	canvas.draw_line(center + Vector2(-3, -4), center + Vector2(1, 0), gold, 1.2)
	canvas.draw_string_outline(font, Vector2(center.x - 18, center.y + 10), "ĐÁNH", HORIZONTAL_ALIGNMENT_CENTER, 36, 7, 2, Color(0.04, 0.03, 0.06, 1.0))
	canvas.draw_string(font, Vector2(center.x - 18, center.y + 10), "ĐÁNH", HORIZONTAL_ALIGNMENT_CENTER, 36, 7, gold)


static func draw_jump_button(canvas: CanvasItem, center: Vector2, r: float, pressed: bool) -> void:
	var font := ThemeDB.fallback_font
	var cr: float = r - (1.2 if pressed else 0.0)
	var rim := Color(0.55, 0.94, 1.0) if not pressed else Color.WHITE
	draw_octagon(canvas, center, cr, Color(0.08, 0.12, 0.19, 0.72 if not pressed else 0.90), rim, 1.1)
	var arrow := PackedVector2Array([
		center + Vector2(-4, -1), center + Vector2(0, -6), center + Vector2(4, -1),
		center + Vector2(1.5, -1), center + Vector2(1.5, 2), center + Vector2(-1.5, 2), center + Vector2(-1.5, -1)
	])
	canvas.draw_colored_polygon(arrow, Color(0.86, 0.98, 1.0, 0.92))
	canvas.draw_string_outline(font, Vector2(center.x - 16, center.y + 9), "NHẢY", HORIZONTAL_ALIGNMENT_CENTER, 32, 7, 2, Color(0.03, 0.02, 0.06, 1.0))
	canvas.draw_string(font, Vector2(center.x - 16, center.y + 9), "NHẢY", HORIZONTAL_ALIGNMENT_CENTER, 32, 7, rim)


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
