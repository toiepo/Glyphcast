class_name HallRenderer
extends RefCounted

const _Prog := preload("res://scripts/data/progression_service.gd")

const HALL_BOUNDS := Rect2(34, 108, 412, 136)
const HERO_ALCOVE_RECT := Rect2(38, 120, 108, 72)
const HERO_PLAQUE_POS := Vector2(92, 100)

const PEDESTAL_COORDS := {
	&"runebreaker": Vector2(66, 138),
	&"iron_paladin": Vector2(118, 138),
	&"frost_stalker": Vector2(54, 168),
	&"sword_master": Vector2(92, 178),
	&"sylvan_ranger": Vector2(130, 168),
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

	# Soft player ground shadow + subtle arcane foot rune (no raw flat yellow ring)
	canvas.draw_circle(player_pos + Vector2(0, 2), 12.5, Color(0, 0, 0, 0.36))
	if rune_tex != null:
		var aura_a: float = 0.24 + 0.06 * sin(anim_t * 3.0)
		canvas.draw_texture_rect(rune_tex, Rect2(player_pos + Vector2(-18, -7), Vector2(36, 19)), false, Color(1.0, 0.88, 0.45, aura_a))

	if torch_tex != null:
		for i in range(4):
			var tx: float = [132.0, 194.0, 286.0, 348.0][i]
			var tp := Vector2(tx, 52.0)
			var fl: float = 0.85 + 0.15 * sin(anim_t * 6.5 + float(i) * 1.4)
			canvas.draw_circle(tp, 28.0 * fl, Color(1.0, 0.54, 0.18, 0.12 * fl))
			canvas.draw_texture(torch_tex, tp - Vector2(8, 8))

	for em in embers:
		var ea: float = 0.26 + 0.42 * absf(sin(anim_t * 2.5 + float(em["phase"])))
		canvas.draw_circle(em["pos"] as Vector2, 1.3, Color(1.0, 0.8, 0.34, ea))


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


static func _draw_gate_and_banners(canvas: CanvasItem, font: Font, anim_t: float, zone: StringName, has_bg: bool, vortex_tex: Texture2D, plaque_tex: Texture2D) -> void:
	var pulse: float = 0.9 + 0.1 * sin(anim_t * 3.0)
	var arch_center := Vector2(240.5, 65.0)
	if not has_bg:
		canvas.draw_rect(Rect2(Vector2(204, 38), Vector2(72, 34)), Color(0.22, 0.2, 0.32, 1.0))
		canvas.draw_rect(Rect2(Vector2(204, 38), Vector2(72, 34)), Color(0.88, 0.72, 0.32, 1.0), false, 2.0)
		canvas.draw_rect(Rect2(Vector2(218, 44), Vector2(44, 28)), Color(0.06, 0.08, 0.16, 1.0))

	# Soft ambient portal glow inside stone arch cavity (no flat cyan/purple circles)
	canvas.draw_circle(arch_center, 27.0 * pulse, Color(0.28, 0.76, 0.94, 0.18 if zone == &"gate" else 0.11))
	if vortex_tex != null:
		var sc: float = 0.44 * pulse
		canvas.draw_set_transform(arch_center, anim_t * 0.45, Vector2(sc, sc * 1.08))
		canvas.draw_texture(vortex_tex, Vector2(-64, -64), Color(0.95, 0.98, 1.0, 0.92 if zone == &"gate" else 0.84))
		canvas.draw_set_transform(arch_center, -anim_t * 0.85, Vector2(sc * 0.68, sc * 0.74))
		canvas.draw_texture(vortex_tex, Vector2(-64, -64), Color(0.75, 0.95, 1.0, 0.42))
		canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		canvas.draw_circle(arch_center, 18.0 * pulse, Color(0.25, 0.65, 0.9, 0.25))

	# Rising arcane motes inside the portal arch
	for i in range(7):
		var phase: float = fmod(anim_t * (0.42 + float(i % 3) * 0.12) + float(i) * 0.19, 1.0)
		var mx: float = arch_center.x + sin(float(i) * 2.1 + anim_t * 1.6) * 18.0
		var my: float = 90.0 - phase * 44.0
		var ma: float = sin(phase * PI) * 0.78
		var mcol := Color(0.55, 0.94, 1.0, ma) if (i % 2 == 0) else Color(0.78, 0.56, 1.0, ma)
		canvas.draw_circle(Vector2(mx, my), 1.0 + (i % 2) * 0.4, mcol)

	_draw_plaque(canvas, font, Vector2(240, 96), "CỔNG HẦM NGỤC", Color(0.55, 0.94, 0.96), zone == &"gate", plaque_tex)

	if not has_bg:
		for bx in [164.0, 316.0]:
			var bcol: Color = Color(0.46, 0.18, 0.52) if bx < 240.0 else Color(0.68, 0.2, 0.26)
			canvas.draw_rect(Rect2(Vector2(bx - 7, 36), Vector2(14, 24)), bcol)
			canvas.draw_rect(Rect2(Vector2(bx - 7, 36), Vector2(14, 24)), Color(0.92, 0.76, 0.32), false, 1.0)
			canvas.draw_rect(Rect2(Vector2(bx - 2, 42), Vector2(4, 10)), Color(1.0, 0.88, 0.42))
		for px in [186.0, 294.0]:
			canvas.draw_rect(Rect2(Vector2(px - 6, 36), Vector2(12, 32)), Color(0.26, 0.24, 0.36))
			canvas.draw_rect(Rect2(Vector2(px - 6, 36), Vector2(12, 32)), Color(0.46, 0.44, 0.6), false, 1.0)


static func _draw_hero_alcove(canvas: CanvasItem, font: Font, anim_t: float, zone: StringName, active_hid: StringName, has_bg: bool, rune_tex: Texture2D, plaque_tex: Texture2D) -> void:
	if not has_bg:
		canvas.draw_rect(HERO_ALCOVE_RECT, Color(0.11, 0.12, 0.22, 0.65))

	# Subtle floor aura across dais when player is near Hero Alcove (no wireframe rectangle)
	if zone == &"heroes":
		canvas.draw_circle(Vector2(92, 156), 46.0, Color(0.35, 0.78, 0.96, 0.10))

	for hid in PEDESTAL_COORDS.keys():
		var ped: Vector2 = PEDESTAL_COORDS[hid]
		var unlocked: bool = _Prog.is_hero_unlocked(hid)
		var is_active: bool = (hid == active_hid)
		if rune_tex != null:
			var r_rect := Rect2(ped + Vector2(-17, -7), Vector2(34, 18))
			if is_active:
				var gp: float = 0.38 + 0.12 * sin(anim_t * 3.0)
				canvas.draw_texture_rect(rune_tex, r_rect, false, Color(1.0, 0.86, 0.36, gp))
			elif unlocked:
				var tp: float = 0.48 if zone == &"heroes" else 0.32
				canvas.draw_texture_rect(rune_tex, r_rect, false, Color(0.48, 0.88, 1.0, tp))
			else:
				canvas.draw_texture_rect(rune_tex, r_rect, false, Color(0.42, 0.45, 0.64, 0.16))
		else:
			var col := Color(0.95, 0.82, 0.34, 0.35) if is_active else Color(0.45, 0.88, 0.96, 0.25)
			canvas.draw_circle(ped, 7.0, col)

	_draw_plaque(canvas, font, HERO_PLAQUE_POS, "KHU ANH HÙNG", Color(0.62, 0.9, 1.0), zone == &"heroes", plaque_tex)


static func _draw_shop_wing(canvas: CanvasItem, font: Font, anim_t: float, zone: StringName, merchant_tex: Texture2D, has_bg: bool, plaque_tex: Texture2D) -> void:
	if not has_bg:
		canvas.draw_rect(Rect2(Vector2(360, 108), Vector2(76, 90)), Color(0.18, 0.12, 0.1, 0.78))
		canvas.draw_rect(Rect2(Vector2(360, 108), Vector2(76, 90)), Color(0.95, 0.76, 0.28, 0.45), false, 1.2)

	# Subtle warm golden lantern aura behind merchant when player enters shop zone
	if zone == &"shop":
		canvas.draw_circle(Vector2(384, 138), 26.0, Color(1.0, 0.78, 0.28, 0.14))

	if merchant_tex != null:
		# Merchant stands cleanly BEHIND the counter painted in hall_sanctuary.png.
		# Counter back top lip sits at y=155 in 480x270 space, centered behind red cloth at x=383.
		# Clip src_rect to top 92/128 (head, hood, eyes, potion, pouch, belt) anchored at y=155.5.
		var bob: float = sin(anim_t * 2.6) * 0.8
		var counter_lip_y: float = 155.5
		var draw_w: float = 54.0
		var draw_h: float = 39.0 - bob
		var dest_rect := Rect2(Vector2(383.0 - draw_w * 0.5, counter_lip_y - draw_h), Vector2(draw_w, draw_h))
		var src_rect := Rect2(Vector2(0, 0), Vector2(128, 92))
		canvas.draw_texture_rect_region(merchant_tex, dest_rect, src_rect)
		# Soft contact shadow right along counter lip where merchant leans behind counter
		canvas.draw_line(Vector2(368, counter_lip_y), Vector2(398, counter_lip_y), Color(0.05, 0.03, 0.04, 0.55), 1.5)
	else:
		var my: float = 132.0 + sin(anim_t * 3.2) * 1.0
		canvas.draw_rect(Rect2(Vector2(377, my - 10), Vector2(12, 9)), Color(0.26, 0.14, 0.22))
		canvas.draw_rect(Rect2(Vector2(376, my - 2), Vector2(14, 14)), Color(0.34, 0.18, 0.12))

	_draw_plaque(canvas, font, Vector2(384, 214), "CỬA HÀNG", Color(1.0, 0.88, 0.36), zone == &"shop", plaque_tex)


static func _draw_plaque(canvas: CanvasItem, font: Font, center: Vector2, text: String, col: Color, highlighted: bool, plaque_tex: Texture2D) -> void:
	var w: float = 98.0
	var h: float = 18.0
	var r := Rect2((center - Vector2(w * 0.5, h * 0.5)).round(), Vector2(w, h))
	# Soft drop shadow
	canvas.draw_rect(Rect2(r.position + Vector2(1, 2), r.size), Color(0.02, 0.02, 0.05, 0.55))
	if plaque_tex != null:
		var tint := Color(1.12, 1.08, 1.0, 1.0) if highlighted else Color(0.95, 0.94, 0.98, 0.96)
		canvas.draw_texture_rect(plaque_tex, r, false, tint)
		if highlighted:
			canvas.draw_rect(r.grow(-1.0), Color(col.r, col.g, col.b, 0.55), false, 1.0)
	else:
		PixelUiTheme.draw_pixel_box(canvas, r, Color(0.07, 0.06, 0.12, 0.95), col if highlighted else Color(0.68, 0.54, 0.26, 0.85), Color(1.0, 0.88, 0.48))

	var txt_col: Color = col if highlighted else Color(1.0, 0.97, 0.91)
	canvas.draw_string_outline(font, r.position + Vector2(0, 12.5), text, HORIZONTAL_ALIGNMENT_CENTER, w, 8, 2, Color(0.03, 0.025, 0.06, 1.0))
	canvas.draw_string(font, r.position + Vector2(0, 12.5), text, HORIZONTAL_ALIGNMENT_CENTER, w, 8, txt_col)
