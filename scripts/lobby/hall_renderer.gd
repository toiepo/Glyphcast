class_name HallRenderer
extends RefCounted

const _Prog := preload("res://scripts/data/progression_service.gd")

const HALL_BOUNDS := Rect2(26, 108, 428, 138)
const HERO_ALCOVE_RECT := Rect2(34, 114, 114, 46)
const HERO_PLAQUE_POS := Vector2(92, 66)

const PEDESTAL_COORDS := {
	&"runebreaker": Vector2(54, 137),
	&"frost_stalker": Vector2(71, 118),
	&"iron_paladin": Vector2(95, 139),
	&"sylvan_ranger": Vector2(122, 122),
	&"sword_master": Vector2(118, 138),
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
	var vortex_tex: Texture2D = ctx.get("portal_vortex_tex", null) as Texture2D
	var rune_tex: Texture2D = ctx.get("pedestal_rune_tex", null) as Texture2D
	var plaque_tex: Texture2D = ctx.get("plaque_frame_tex", null) as Texture2D
	var embers: Array = ctx["embers"]
	var has_bg: bool = (hall_bg_tex != null)

	canvas.draw_rect(Rect2(Vector2(-320, -120), Vector2(1120, 520)), Color(0.04, 0.035, 0.065, 1.0))
	if has_bg:
		canvas.draw_texture_rect(hall_bg_tex, Rect2(Vector2.ZERO, Vector2(480, 270)), false)
	else:
		_draw_floor_and_walls(canvas, tiles)

	_draw_gate_and_banners(canvas, font, anim_t, zone, has_bg, vortex_tex, plaque_tex)
	_draw_hero_alcove(canvas, font, anim_t, zone, active_hid, has_bg, rune_tex, plaque_tex)
	_draw_shop_wing(canvas, font, anim_t, zone, merchant_tex, has_bg, plaque_tex)
	_draw_extra_zone_auras(canvas, anim_t, zone)

	# Flat perspective oval ground shadow hugging hero boots + subtle arcane foot rune
	canvas.draw_set_transform(player_pos + Vector2(0, -4.0), 0.0, Vector2(1.0, 0.36))
	canvas.draw_circle(Vector2.ZERO, 12.0, Color(0, 0, 0, 0.34))
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if rune_tex != null:
		var aura_a: float = 0.22 + 0.06 * sin(anim_t * 3.0)
		canvas.draw_texture_rect(rune_tex, Rect2(player_pos + Vector2(-15, -10), Vector2(30, 12)), false, Color(1.0, 0.88, 0.45, aura_a))

	if not has_bg and torch_tex != null:
		for i in range(4):
			var tx: float = [132.0, 194.0, 286.0, 348.0][i]
			var tp := Vector2(tx, 52.0)
			var fl: float = 0.85 + 0.15 * sin(anim_t * 6.5 + float(i) * 1.4)
			canvas.draw_circle(tp, 28.0 * fl, Color(1.0, 0.54, 0.18, 0.12 * fl))
			canvas.draw_texture(torch_tex, tp - Vector2(8, 8))

	for em in embers:
		var ea: float = 0.24 + 0.40 * absf(sin(anim_t * 2.5 + float(em["phase"])))
		canvas.draw_circle(em["pos"] as Vector2, 1.2, Color(1.0, 0.8, 0.34, ea))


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
	canvas.draw_rect(Rect2(Vector2(214, 62), Vector2(52, 166)), Color(0.36, 0.11, 0.16, 0.92))


static func _draw_gate_and_banners(canvas: CanvasItem, font: Font, anim_t: float, zone: StringName, has_bg: bool, vortex_tex: Texture2D, plaque_tex: Texture2D) -> void:
	var pulse: float = 0.92 + 0.08 * sin(anim_t * 3.0)
	var arch_center := Vector2(240.0, 78.0)
	if not has_bg:
		canvas.draw_rect(Rect2(Vector2(204, 38), Vector2(72, 34)), Color(0.22, 0.2, 0.32, 1.0))
		canvas.draw_rect(Rect2(Vector2(218, 44), Vector2(44, 28)), Color(0.06, 0.08, 0.16, 1.0))

	canvas.draw_circle(arch_center, 31.0 * pulse, Color(0.28, 0.76, 0.98, 0.16 if zone == &"gate" else 0.09))
	if vortex_tex != null:
		var sc: float = 0.46 * pulse
		canvas.draw_set_transform(arch_center, anim_t * 0.48, Vector2(sc, sc * 1.05))
		canvas.draw_texture(vortex_tex, Vector2(-64, -64), Color(0.95, 0.98, 1.0, 0.48 if has_bg else 0.92))
		canvas.draw_set_transform(arch_center, -anim_t * 0.9, Vector2(sc * 0.66, sc * 0.72))
		canvas.draw_texture(vortex_tex, Vector2(-64, -64), Color(0.75, 0.95, 1.0, 0.28 if has_bg else 0.45))
		canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Rising arcane motes inside the portal arch
	for i in range(8):
		var phase: float = fmod(anim_t * (0.40 + float(i % 3) * 0.12) + float(i) * 0.17, 1.0)
		var mx: float = arch_center.x + sin(float(i) * 2.1 + anim_t * 1.6) * 20.0
		var my: float = 95.0 - phase * 48.0
		var ma: float = sin(phase * PI) * 0.72
		var mcol := Color(0.55, 0.94, 1.0, ma) if (i % 2 == 0) else Color(0.78, 0.56, 1.0, ma)
		canvas.draw_circle(Vector2(mx, my), 1.0 + (i % 2) * 0.4, mcol)

	if not has_bg:
		_draw_plaque(canvas, font, Vector2(240, 96), "CỔNG HẦM NGỤC", Color(0.55, 0.94, 0.96), zone == &"gate", plaque_tex)
		var sub_r := Rect2(Vector2(201, 103), Vector2(78, 11))
		var sub_border := Color(0.56, 0.96, 0.98, 0.95) if zone == &"gate" else Color(0.86, 0.72, 0.34, 0.85)
		canvas.draw_rect(sub_r, Color(0.05, 0.08, 0.14, 0.88))
		canvas.draw_rect(sub_r, sub_border, false, 1.0)
		canvas.draw_string_outline(font, sub_r.position + Vector2(0, 8.5), "VÀO THÁM HIỂM", HORIZONTAL_ALIGNMENT_CENTER, sub_r.size.x, 7, 2, Color(0.02, 0.02, 0.05, 1.0))
		canvas.draw_string(font, sub_r.position + Vector2(0, 8.5), "VÀO THÁM HIỂM", HORIZONTAL_ALIGNMENT_CENTER, sub_r.size.x, 7, Color(1.0, 0.92, 0.56))


static func _draw_hero_alcove(canvas: CanvasItem, font: Font, anim_t: float, zone: StringName, active_hid: StringName, has_bg: bool, rune_tex: Texture2D, plaque_tex: Texture2D) -> void:
	if not has_bg:
		canvas.draw_rect(HERO_ALCOVE_RECT, Color(0.11, 0.12, 0.22, 0.65))
	if zone == &"heroes":
		canvas.draw_circle(Vector2(92, 130), 46.0, Color(0.35, 0.78, 0.96, 0.12))

	for hid in PEDESTAL_COORDS.keys():
		var ped: Vector2 = PEDESTAL_COORDS[hid]
		var unlocked: bool = _Prog.is_hero_unlocked(hid)
		var is_active: bool = (hid == active_hid)
		if rune_tex != null:
			var r_rect := Rect2(ped + Vector2(-16, -6), Vector2(32, 16))
			if is_active:
				var gp: float = 0.42 + 0.14 * sin(anim_t * 3.0)
				canvas.draw_texture_rect(rune_tex, r_rect, false, Color(1.0, 0.86, 0.36, gp))
			elif unlocked:
				var tp: float = 0.58 if zone == &"heroes" else 0.38
				canvas.draw_texture_rect(rune_tex, r_rect, false, Color(0.48, 0.88, 1.0, tp))
			else:
				canvas.draw_texture_rect(rune_tex, r_rect, false, Color(0.42, 0.45, 0.64, 0.18))
		else:
			var col := Color(0.95, 0.82, 0.34, 0.35) if is_active else Color(0.45, 0.88, 0.96, 0.25)
			canvas.draw_circle(ped, 7.0, col)

	if not has_bg:
		_draw_plaque(canvas, font, HERO_PLAQUE_POS, "KHU ANH HÙNG", Color(0.62, 0.9, 1.0), zone == &"heroes", plaque_tex)


static func _draw_shop_wing(canvas: CanvasItem, font: Font, anim_t: float, zone: StringName, merchant_tex: Texture2D, has_bg: bool, plaque_tex: Texture2D) -> void:
	if not has_bg:
		canvas.draw_rect(Rect2(Vector2(360, 108), Vector2(76, 90)), Color(0.18, 0.12, 0.1, 0.78))
		if merchant_tex != null:
			var bob: float = sin(anim_t * 2.6) * 0.8
			canvas.draw_texture_rect_region(merchant_tex, Rect2(Vector2(356, 116 - bob), Vector2(54, 39)), Rect2(0, 0, 128, 92))
		_draw_plaque(canvas, font, Vector2(384, 214), "CỬA HÀNG", Color(1.0, 0.88, 0.36), zone == &"shop", plaque_tex)
	elif zone == &"shop":
		canvas.draw_circle(Vector2(386, 116), 34.0, Color(1.0, 0.78, 0.28, 0.15))


static func _draw_extra_zone_auras(canvas: CanvasItem, anim_t: float, zone: StringName) -> void:
	var p: float = 0.85 + 0.15 * sin(anim_t * 4.0)
	if zone == &"summon":
		canvas.draw_circle(Vector2(126, 192), 36.0 * p, Color(0.98, 0.82, 0.34, 0.14))
		# Soft floating golden sparkles around cards
		for i in range(4):
			var a: float = anim_t * 1.4 + float(i) * PI * 0.5
			canvas.draw_circle(Vector2(126 + cos(a) * 26.0, 174 + sin(a) * 10.0), 1.4, Color(1.0, 0.92, 0.5, 0.65))
	elif zone == &"forge":
		canvas.draw_circle(Vector2(416, 206), 38.0 * p, Color(1.0, 0.52, 0.20, 0.14))
		for i in range(4):
			var t: float = fmod(anim_t * 0.9 + float(i) * 0.25, 1.0)
			canvas.draw_circle(Vector2(422 + sin(anim_t * 5.0 + float(i)) * 6.0, 198 - t * 26.0), 1.2, Color(1.0, 0.68, 0.24, (1.0 - t) * 0.8))


static func _draw_plaque(canvas: CanvasItem, font: Font, center: Vector2, text: String, col: Color, highlighted: bool, plaque_tex: Texture2D) -> void:
	var w: float = 98.0
	var h: float = 18.0
	var r := Rect2((center - Vector2(w * 0.5, h * 0.5)).round(), Vector2(w, h))
	canvas.draw_rect(Rect2(r.position + Vector2(1, 2), r.size), Color(0.02, 0.02, 0.05, 0.55))
	if plaque_tex != null:
		canvas.draw_texture_rect(plaque_tex, r, false, Color(1.12, 1.08, 1.0, 1.0) if highlighted else Color(0.95, 0.94, 0.98, 0.96))
	else:
		PixelUiTheme.draw_pixel_box(canvas, r, Color(0.07, 0.06, 0.12, 0.95), col if highlighted else Color(0.68, 0.54, 0.26, 0.85), Color(1.0, 0.88, 0.48))
	canvas.draw_string_outline(font, r.position + Vector2(0, 12.5), text, HORIZONTAL_ALIGNMENT_CENTER, w, 8, 2, Color(0.03, 0.025, 0.06, 1.0))
	canvas.draw_string(font, r.position + Vector2(0, 12.5), text, HORIZONTAL_ALIGNMENT_CENTER, w, 8, col if highlighted else Color(1.0, 0.97, 0.91))
