class_name HallRenderer
extends RefCounted

const _Prog := preload("res://scripts/data/progression_service.gd")

const HALL_BOUNDS := Rect2(34, 62, 412, 174)
const HERO_ALCOVE_RECT := Rect2(44, 68, 78, 80)
const HERO_PLAQUE_POS := Vector2(83, 158)

const PEDESTAL_COORDS := {
	&"runebreaker": Vector2(64, 94),
	&"iron_paladin": Vector2(102, 94),
	&"frost_stalker": Vector2(58, 124),
	&"sword_master": Vector2(83, 134),
	&"sylvan_ranger": Vector2(108, 124),
}


static func draw_hall(canvas: CanvasItem, ctx: Dictionary) -> void:
	var font: Font = ThemeDB.fallback_font
	var anim_t: float = float(ctx["anim_t"])
	var zone: StringName = ctx["zone"]
	var active_hid: StringName = ctx["active_hero_id"]
	var player_pos: Vector2 = ctx["player_pos"]
	var tiles: Array = ctx["tiles"]
	var hall_bg_tex: Texture2D = ctx.get("hall_bg_tex", null) as Texture2D
	var torch_tex: Texture2D = ctx["torch_tex"]
	var merchant_tex: Texture2D = ctx.get("merchant_tex", null) as Texture2D
	var embers: Array = ctx["embers"]
	var has_bg: bool = (hall_bg_tex != null)

	canvas.draw_rect(Rect2(Vector2.ZERO, Vector2(480, 270)), Color(0.05, 0.045, 0.08, 1.0))
	if has_bg:
		canvas.draw_texture_rect(hall_bg_tex, Rect2(Vector2.ZERO, Vector2(480, 270)), false)
	else:
		_draw_floor_and_walls(canvas, tiles)
	_draw_gate_and_banners(canvas, font, anim_t, zone, has_bg)
	_draw_hero_alcove(canvas, font, anim_t, zone, active_hid, has_bg)
	_draw_shop_wing(canvas, font, anim_t, zone, merchant_tex, has_bg)

	canvas.draw_circle(player_pos + Vector2(0, 2), 9.0, Color(0, 0, 0, 0.38))
	canvas.draw_arc(player_pos + Vector2(0, 1), 11.0, 0.0, TAU, 20, Color(1.0, 0.86, 0.32, 0.55), 1.2)

	if torch_tex != null:
		for i in range(4):
			var tx: float = [132.0, 194.0, 286.0, 348.0][i]
			var tp := Vector2(tx, 52.0)
			var fl: float = 0.85 + 0.15 * sin(anim_t * 6.5 + float(i) * 1.4)
			canvas.draw_circle(tp, 28.0 * fl, Color(1.0, 0.54, 0.18, 0.12 * fl))
			canvas.draw_texture(torch_tex, tp - Vector2(8, 8))

	for em in embers:
		var ea: float = 0.28 + 0.45 * absf(sin(anim_t * 2.5 + float(em["phase"])))
		canvas.draw_circle(em["pos"] as Vector2, 1.4, Color(1.0, 0.8, 0.34, ea))


static func _draw_floor_and_walls(canvas: CanvasItem, tiles: Array) -> void:
	if tiles.size() > 0:
		var y: float = HALL_BOUNDS.position.y - 16.0
		var ri: int = 0
		while y < HALL_BOUNDS.end.y:
			var x: float = HALL_BOUNDS.position.x
			var ci: int = 0
			while x < HALL_BOUNDS.end.x:
				var h: int = (ri * 5 + ci * 11) % 9
				var ti: int = 1 if h == 0 else (2 if h == 4 else 0)
				canvas.draw_texture(tiles[ti] as Texture2D, Vector2(x, y))
				x += 16.0
				ci += 1
			y += 16.0
			ri += 1

	canvas.draw_rect(Rect2(HALL_BOUNDS.position.x, HALL_BOUNDS.position.y - 26, HALL_BOUNDS.size.x, HALL_BOUNDS.size.y + 26), Color(0.28, 0.26, 0.4, 1.0), false, 4.0)
	canvas.draw_rect(Rect2(HALL_BOUNDS.position.x, HALL_BOUNDS.position.y - 26, HALL_BOUNDS.size.x, 22), Color(0.14, 0.12, 0.22, 1.0))
	canvas.draw_line(Vector2(HALL_BOUNDS.position.x, HALL_BOUNDS.position.y - 4), Vector2(HALL_BOUNDS.end.x, HALL_BOUNDS.position.y - 4), Color(0.86, 0.7, 0.3, 0.65), 1.5)

	canvas.draw_rect(Rect2(Vector2(214, 62), Vector2(52, 166)), Color(0.36, 0.11, 0.16, 0.92))
	canvas.draw_rect(Rect2(Vector2(214, 62), Vector2(52, 166)), Color(0.9, 0.72, 0.3, 0.85), false, 1.5)
	canvas.draw_rect(Rect2(Vector2(218, 66), Vector2(44, 158)), Color(0.75, 0.56, 0.22, 0.35), false, 1.0)


static func _draw_gate_and_banners(canvas: CanvasItem, font: Font, anim_t: float, zone: StringName, has_bg: bool) -> void:
	var pulse: float = 0.85 + 0.15 * sin(anim_t * 3.5)
	if not has_bg:
		canvas.draw_rect(Rect2(Vector2(204, 38), Vector2(72, 34)), Color(0.22, 0.2, 0.32, 1.0))
		canvas.draw_rect(Rect2(Vector2(204, 38), Vector2(72, 34)), Color(0.88, 0.72, 0.32, 1.0), false, 2.0)
	canvas.draw_circle(Vector2(240, 60), 24.0 * pulse, Color(0.3, 0.88, 0.92, 0.16))
	if not has_bg:
		canvas.draw_rect(Rect2(Vector2(218, 44), Vector2(44, 28)), Color(0.08, 0.16, 0.28, 1.0))
	canvas.draw_circle(Vector2(240, 58), 14.0 * pulse, Color(0.32, 0.9, 0.96, 0.55))
	canvas.draw_circle(Vector2(240, 58), 8.0 * pulse, Color(0.72, 0.45, 1.0, 0.75))
	canvas.draw_arc(Vector2(240, 58), 12.0, anim_t * 1.4, anim_t * 1.4 + PI * 1.4, 20, Color(1, 1, 1, 0.7), 1.4)
	_draw_plaque(canvas, font, Vector2(240, 86), "CỔNG HẦM NGỤC", Color(0.38, 0.94, 0.9), zone == &"gate")

	if not has_bg:
		for bx in [164.0, 316.0]:
			var bcol: Color = Color(0.46, 0.18, 0.52) if bx < 240.0 else Color(0.68, 0.2, 0.26)
			canvas.draw_rect(Rect2(Vector2(bx - 7, 36), Vector2(14, 24)), bcol)
			canvas.draw_rect(Rect2(Vector2(bx - 7, 36), Vector2(14, 24)), Color(0.92, 0.76, 0.32), false, 1.0)
			canvas.draw_rect(Rect2(Vector2(bx - 2, 42), Vector2(4, 10)), Color(1.0, 0.88, 0.42))
		for px in [186.0, 294.0]:
			canvas.draw_rect(Rect2(Vector2(px - 6, 36), Vector2(12, 32)), Color(0.26, 0.24, 0.36))
			canvas.draw_rect(Rect2(Vector2(px - 6, 36), Vector2(12, 32)), Color(0.46, 0.44, 0.6), false, 1.0)


static func _draw_hero_alcove(canvas: CanvasItem, font: Font, anim_t: float, zone: StringName, active_hid: StringName, has_bg: bool) -> void:
	if not has_bg:
		canvas.draw_rect(HERO_ALCOVE_RECT, Color(0.11, 0.12, 0.22, 0.76))
		canvas.draw_rect(HERO_ALCOVE_RECT, Color(0.45, 0.82, 0.95, 0.72 if zone == &"heroes" else 0.34), false, 1.4)
	else:
		canvas.draw_rect(HERO_ALCOVE_RECT, Color(0.45, 0.82, 0.95, 0.75 if zone == &"heroes" else 0.22), false, 1.2)
	canvas.draw_arc(Vector2(83, 112), 27.0, anim_t * 0.4, anim_t * 0.4 + TAU, 24, Color(0.38, 0.88, 1.0, 0.22), 1.0)

	for hid in PEDESTAL_COORDS.keys():
		var ped: Vector2 = PEDESTAL_COORDS[hid]
		var unlocked: bool = _Prog.is_hero_unlocked(hid)
		var is_active: bool = (hid == active_hid)
		var base_col := Color(0.24, 0.22, 0.36, 0.96) if unlocked else Color(0.12, 0.11, 0.18, 0.92)
		var ring_col := Color(0.95, 0.82, 0.34, 0.95) if is_active else (Color(0.45, 0.88, 0.96, 0.75) if unlocked else Color(0.42, 0.36, 0.56, 0.45))
		canvas.draw_circle(ped, 9.0, base_col)
		canvas.draw_arc(ped, 9.0, 0.0, TAU, 16, ring_col, 1.2)
		if not unlocked:
			canvas.draw_circle(ped, 3.5, Color(0.55, 0.42, 0.72, 0.45))

	_draw_plaque(canvas, font, HERO_PLAQUE_POS, "KHU ANH HÙNG", Color(0.55, 0.88, 1.0), zone == &"heroes")


static func _draw_shop_wing(canvas: CanvasItem, font: Font, anim_t: float, zone: StringName, merchant_tex: Texture2D, has_bg: bool) -> void:
	if not has_bg:
		canvas.draw_rect(Rect2(Vector2(360, 108), Vector2(76, 90)), Color(0.18, 0.12, 0.1, 0.78))
		canvas.draw_rect(Rect2(Vector2(360, 108), Vector2(76, 90)), Color(0.95, 0.76, 0.28, 0.8 if zone == &"shop" else 0.35), false, 1.4)
	elif zone == &"shop":
		canvas.draw_rect(Rect2(Vector2(360, 108), Vector2(76, 90)), Color(0.95, 0.76, 0.28, 0.8), false, 1.4)
	if merchant_tex != null:
		var bob: float = sin(anim_t * 2.8) * 1.2
		canvas.draw_texture_rect(merchant_tex, Rect2(Vector2(362, 114 + bob), Vector2(72, 72)), false)
	else:
		var my: float = 122.0 + sin(anim_t * 3.2) * 1.0
		canvas.draw_rect(Rect2(Vector2(392, my - 2), Vector2(14, 14)), Color(0.34, 0.18, 0.12))
		canvas.draw_rect(Rect2(Vector2(396, my), Vector2(6, 12)), Color(0.86, 0.68, 0.28))
		canvas.draw_rect(Rect2(Vector2(393, my - 10), Vector2(12, 9)), Color(0.26, 0.14, 0.22))
		canvas.draw_rect(Rect2(Vector2(395, my - 7), Vector2(8, 5)), Color(0.08, 0.06, 0.12))
		canvas.draw_rect(Rect2(Vector2(396, my - 5), Vector2(2, 2)), Color(1.0, 0.82, 0.28))
		canvas.draw_rect(Rect2(Vector2(400, my - 5), Vector2(2, 2)), Color(1.0, 0.82, 0.28))
		canvas.draw_rect(Rect2(Vector2(376, 132), Vector2(46, 14)), Color(0.38, 0.22, 0.12, 1.0))
		canvas.draw_rect(Rect2(Vector2(376, 132), Vector2(46, 14)), Color(0.88, 0.68, 0.28, 0.9), false, 1.0)
		canvas.draw_circle(Vector2(386, 132), 4.0, Color(0.95, 0.3, 0.42, 0.95))
		canvas.draw_circle(Vector2(398, 132), 4.0, Color(0.32, 0.88, 1.0, 0.95))
		canvas.draw_circle(Vector2(410, 132), 4.0, Color(0.45, 1.0, 0.6, 0.95))
		canvas.draw_rect(Rect2(Vector2(385, 180), Vector2(26, 10)), Color(0.32, 0.36, 0.46, 1.0))
		canvas.draw_rect(Rect2(Vector2(389, 176), Vector2(18, 5)), Color(0.88, 0.72, 0.32, 1.0))
	_draw_plaque(canvas, font, Vector2(398, 208), "CỬA HÀNG", Color(1.0, 0.86, 0.3), zone == &"shop")


static func _draw_plaque(canvas: CanvasItem, font: Font, center: Vector2, text: String, col: Color, highlighted: bool) -> void:
	var w: float = 96.0
	var r := Rect2(center - Vector2(w * 0.5, 8), Vector2(w, 15))
	canvas.draw_rect(r, Color(0.07, 0.06, 0.12, 0.96))
	canvas.draw_rect(r, col if highlighted else Color(col.r, col.g, col.b, 0.65), false, 1.5 if highlighted else 1.0)
	canvas.draw_string_outline(font, r.position + Vector2(0, 11), text, HORIZONTAL_ALIGNMENT_CENTER, w, 8, 2, Color(0.03, 0.025, 0.06, 1.0))
	canvas.draw_string(font, r.position + Vector2(0, 11), text, HORIZONTAL_ALIGNMENT_CENTER, w, 8, col if highlighted else Color(0.98, 0.98, 1.0))
