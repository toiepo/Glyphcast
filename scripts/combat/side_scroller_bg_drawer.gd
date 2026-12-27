class_name SideScrollerBgDrawer
extends RefCounted

const GROUND_Y: float = 232.0
const PLATFORMS: Array[Rect2] = [
	Rect2(58.0, 174.0, 108.0, 9.0),
	Rect2(194.0, 134.0, 92.0, 9.0),
	Rect2(314.0, 174.0, 108.0, 9.0),
]

const STARS := [
	[24, 22, 1.2], [58, 44, 0.9], [92, 18, 1.4], [126, 60, 0.8], [148, 28, 1.1],
	[178, 52, 0.9], [208, 16, 1.3], [234, 40, 0.8], [268, 24, 1.2], [298, 56, 0.9],
	[332, 20, 1.0], [364, 46, 0.9], [404, 18, 1.3], [438, 38, 1.1], [462, 64, 0.9],
	[42, 86, 0.8], [116, 94, 1.1], [190, 82, 0.9], [260, 88, 1.2], [428, 92, 1.0],
	[76, 118, 0.8], [160, 112, 0.9], [312, 114, 0.9], [452, 122, 1.1],
	[28, 148, 0.9], [140, 142, 0.8], [398, 146, 1.0], [468, 160, 0.8],
]


static func get_palette(biome_id: int) -> Dictionary:
	if biome_id == 1:
		return {
			"sky_top": Color(0.11, 0.03, 0.06),
			"sky_mid": Color(0.24, 0.07, 0.11),
			"sky_bot": Color(0.14, 0.05, 0.09),
			"moon": Color(0.96, 0.42, 0.36),
			"moon_shade": Color(0.42, 0.10, 0.14),
			"rune": Color(1.0, 0.56, 0.28),
			"rune_dim": Color(0.95, 0.28, 0.30),
			"stone": Color(0.28, 0.21, 0.24),
			"stone_hi": Color(0.50, 0.34, 0.36),
			"trim": Color(0.98, 0.46, 0.28),
			"silhouette": Color(0.10, 0.04, 0.07, 0.88),
		}
	if biome_id == 2:
		return {
			"sky_top": Color(0.04, 0.02, 0.10),
			"sky_mid": Color(0.13, 0.06, 0.24),
			"sky_bot": Color(0.08, 0.05, 0.18),
			"moon": Color(0.76, 0.64, 1.0),
			"moon_shade": Color(0.20, 0.12, 0.38),
			"rune": Color(0.54, 0.92, 1.0),
			"rune_dim": Color(0.68, 0.42, 1.0),
			"stone": Color(0.20, 0.19, 0.32),
			"stone_hi": Color(0.38, 0.34, 0.56),
			"trim": Color(0.56, 0.88, 1.0),
			"silhouette": Color(0.05, 0.03, 0.12, 0.90),
		}
	return {
		"sky_top": Color(0.035, 0.04, 0.11),
		"sky_mid": Color(0.09, 0.11, 0.24),
		"sky_bot": Color(0.065, 0.085, 0.18),
		"moon": Color(0.84, 0.90, 1.0),
		"moon_shade": Color(0.24, 0.30, 0.48),
		"rune": Color(1.0, 0.84, 0.38),
		"rune_dim": Color(0.45, 0.84, 0.96),
		"stone": Color(0.25, 0.27, 0.36),
		"stone_hi": Color(0.46, 0.49, 0.62),
		"trim": Color(0.95, 0.78, 0.36),
		"silhouette": Color(0.05, 0.06, 0.13, 0.86),
	}


static func get_theme_palette(theme_id: String, biome_id: int = 0) -> Dictionary:
	if theme_id == "bamboo_mist":
		return {
			"sky_top": Color(0.05, 0.03, 0.11), "sky_mid": Color(0.13, 0.07, 0.24), "sky_bot": Color(0.09, 0.05, 0.18),
			"moon": Color(0.84, 0.72, 1.0), "moon_shade": Color(0.24, 0.14, 0.42),
			"rune": Color(0.68, 0.48, 1.0), "rune_dim": Color(0.545, 0.361, 0.965),
			"stone": Color(0.19, 0.17, 0.28), "stone_hi": Color(0.36, 0.32, 0.50),
			"trim": Color(0.68, 0.46, 1.0), "silhouette": Color(0.05, 0.03, 0.11, 0.92),
		}
	if theme_id == "ancient_tomb":
		return {
			"sky_top": Color(0.06, 0.04, 0.03), "sky_mid": Color(0.15, 0.10, 0.06), "sky_bot": Color(0.10, 0.07, 0.04),
			"moon": Color(1.0, 0.80, 0.36), "moon_shade": Color(0.38, 0.24, 0.08),
			"rune": Color(1.0, 0.76, 0.22), "rune_dim": Color(0.961, 0.620, 0.043),
			"stone": Color(0.26, 0.22, 0.17), "stone_hi": Color(0.48, 0.40, 0.28),
			"trim": Color(0.98, 0.72, 0.18), "silhouette": Color(0.09, 0.06, 0.04, 0.90),
		}
	if theme_id == "blood_moon_peak":
		return {
			"sky_top": Color(0.11, 0.02, 0.05), "sky_mid": Color(0.25, 0.05, 0.09), "sky_bot": Color(0.14, 0.04, 0.07),
			"moon": Color(0.98, 0.28, 0.30), "moon_shade": Color(0.42, 0.06, 0.10),
			"rune": Color(1.0, 0.44, 0.36), "rune_dim": Color(0.937, 0.267, 0.267),
			"stone": Color(0.24, 0.16, 0.18), "stone_hi": Color(0.46, 0.28, 0.30),
			"trim": Color(0.98, 0.34, 0.32), "silhouette": Color(0.09, 0.02, 0.05, 0.92),
		}
	return get_palette(biome_id)


static func draw_scene(canvas: CanvasItem, ctx: Dictionary) -> void:
	var biome_id: int = int(ctx.get("biome_id", 0))
	var theme_id: String = String(ctx.get("theme", "sword_ruins"))
	var t: float = float(ctx.get("t", 0.0))
	var px: float = float(ctx.get("parallax_x", 0.0))
	var boss_active: bool = bool(ctx.get("boss_active", false))
	var embers: Array = ctx.get("embers", [])
	var torch_tex: Texture2D = ctx.get("torch_tex", null) as Texture2D
	var temple_bg: Texture2D = ctx.get("temple_bg_tex", null) as Texture2D
	var pal: Dictionary = get_theme_palette(theme_id, biome_id)

	# 1. Cosmic vertical sky gradient (plus outer matte for ultrawide screens)
	canvas.draw_rect(Rect2(-260, -80, 1000, 440), pal["sky_top"] as Color)
	if temple_bg != null and theme_id == "sword_ruins":
		canvas.draw_texture_rect(temple_bg, Rect2(Vector2(-clampf(px * 0.04, -10.0, 10.0), 0.0), Vector2(490.0, 270.0)), false, Color.WHITE)
		_draw_magic_array(canvas, Vector2(240.0 - px * 0.05, 138.0), t, boss_active, pal)
		for plat in PLATFORMS:
			_draw_platform(canvas, plat, pal, t)
		_draw_stuck_swords(canvas, pal)
		var ec_t: Color = pal["rune"] as Color
		for em in embers:
			var ea_t: float = 0.25 + 0.45 * absf(sin(t * 2.6 + float(em["phase"])))
			canvas.draw_circle(em["pos"] as Vector2, float(em["size"]), Color(ec_t.r, ec_t.g, ec_t.b, ea_t))
		return
	for i in range(18):
		var frac: float = float(i) / 17.0
		var col: Color = (pal["sky_top"] as Color).lerp(pal["sky_mid"] as Color, minf(1.0, frac * 1.6))
		if frac > 0.6:
			col = (pal["sky_mid"] as Color).lerp(pal["sky_bot"] as Color, (frac - 0.6) / 0.4)
		canvas.draw_rect(Rect2(-40, float(i) * 14.0, 560, 15.0), col)

	# Nebula streaks (parallax 0.10x)
	var neb_c: Color = pal["rune_dim"] as Color
	canvas.draw_circle(Vector2(140.0 - px * 0.10, 72.0), 86.0, Color(neb_c.r, neb_c.g, neb_c.b, 0.055))
	canvas.draw_circle(Vector2(340.0 - px * 0.10, 108.0), 96.0, Color(neb_c.r, neb_c.g, neb_c.b, 0.065))

	# 2. Twinkling starfield (parallax 0.12x)
	for i in range(STARS.size()):
		var s: Array = STARS[i]
		var sx: float = fposmod(float(s[0]) - px * 0.12, 480.0)
		var tw: float = 0.45 + 0.55 * absf(sin(t * (1.8 + float(i % 4) * 0.4) + float(i) * 1.3))
		canvas.draw_circle(Vector2(sx, float(s[1])), float(s[2]), Color(0.95, 0.97, 1.0, tw * 0.85))

	# 3. Giant Shattered Moon (parallax 0.08x)
	_draw_shattered_moon(canvas, Vector2(348.0 - px * 0.08, 86.0), t, pal)

	# 4. Giant Rotating Ancient Magic Array (Trận Pháp) behind the combat floor
	_draw_magic_array(canvas, Vector2(240.0 - px * 0.05, 146.0), t, boss_active, pal)

	# 5. Distant Theme-Specific Landmarks (parallax 0.28x)
	if theme_id == "bamboo_mist":
		_draw_bamboo_forest(canvas, px * 0.28, t, pal)
	elif theme_id == "ancient_tomb":
		_draw_tomb_columns(canvas, px * 0.28, t, pal)
	elif theme_id == "blood_moon_peak":
		_draw_blood_peaks(canvas, px * 0.28, t, pal)
	else:
		_draw_ruins_silhouette(canvas, px * 0.28, pal)

	# 6. Three Elevated One-Way Stone Platforms
	for plat in PLATFORMS:
		_draw_platform(canvas, plat, pal, t)

	# 7. Carved Stone Brick Floor (y = GROUND_Y..270)
	_draw_stone_floor(canvas, pal, t)
	if theme_id == "sword_ruins":
		_draw_stuck_swords(canvas, pal)

	# 8. Floor torches + rising embers
	if torch_tex != null:
		for i in range(4):
			var tx: float = [46.0, 178.0, 302.0, 434.0][i]
			var tp := Vector2(tx, GROUND_Y - 12.0)
			var pulse: float = 0.85 + 0.15 * sin(t * 7.2 + float(i) * 1.5)
			var rc: Color = pal["rune"] as Color
			canvas.draw_circle(tp, 28.0 * pulse, Color(rc.r, rc.g, rc.b, 0.10 * pulse))
			canvas.draw_texture(torch_tex, tp - Vector2(8.0, 8.0))

	var ec: Color = pal["rune"] as Color
	for em in embers:
		var ea: float = 0.25 + 0.45 * absf(sin(t * 2.6 + float(em["phase"])))
		canvas.draw_circle(em["pos"] as Vector2, float(em["size"]), Color(ec.r, ec.g, ec.b, ea))


static func _draw_shattered_moon(canvas: CanvasItem, c: Vector2, t: float, pal: Dictionary) -> void:
	var mc: Color = pal["moon"] as Color
	var ms: Color = pal["moon_shade"] as Color
	canvas.draw_circle(c, 54.0, Color(mc.r, mc.g, mc.b, 0.08))
	canvas.draw_circle(c, 39.0, Color(mc.r, mc.g, mc.b, 0.86))
	# Craters & jagged crack shadows
	canvas.draw_circle(c + Vector2(-12, -8), 9.0, Color(ms.r, ms.g, ms.b, 0.35))
	canvas.draw_circle(c + Vector2(8, 12), 11.0, Color(ms.r, ms.g, ms.b, 0.30))
	canvas.draw_circle(c + Vector2(14, -12), 5.5, Color(ms.r, ms.g, ms.b, 0.28))
	# Carve crescent shadow bite on upper-left
	canvas.draw_circle(c + Vector2(-24, -6), 24.0, Color((pal["sky_mid"] as Color).r, (pal["sky_mid"] as Color).g, (pal["sky_mid"] as Color).b, 0.88))
	# Floating shattered moon shards
	for i in range(4):
		var dy: float = sin(t * 1.4 + float(i) * 1.7) * 3.0
		var sp: Vector2 = c + Vector2(-34.0 - float(i) * 6.0, -14.0 + float(i) * 11.0 + dy)
		var sz: float = 5.5 - float(i) * 0.8
		canvas.draw_colored_polygon(PackedVector2Array([
			sp + Vector2(0, -sz), sp + Vector2(sz * 1.1, 0), sp + Vector2(0, sz * 0.7), sp + Vector2(-sz * 0.8, 1.0)
		]), Color(mc.r, mc.g, mc.b, 0.78))


static func _draw_magic_array(canvas: CanvasItem, c: Vector2, t: float, boss_active: bool, pal: Dictionary) -> void:
	var rc: Color = pal["rune"] as Color
	var rd: Color = pal["rune_dim"] as Color
	var alpha: float = (0.34 if boss_active else 0.19) + 0.06 * sin(t * 2.2)
	var r_out: float = 96.0
	var r_mid: float = 78.0
	var rot: float = t * (0.28 if boss_active else 0.14)

	canvas.draw_arc(c, r_out, 0.0, TAU, 64, Color(rc.r, rc.g, rc.b, alpha * 0.85), 1.6)
	canvas.draw_arc(c, r_mid, 0.0, TAU, 56, Color(rd.r, rd.g, rd.b, alpha * 0.9), 1.1)
	canvas.draw_arc(c, 52.0, 0.0, TAU, 42, Color(rc.r, rc.g, rc.b, alpha * 0.55), 1.0)
	# Two counter-rotating squares forming an 8-point arcane star
	for sq_i in range(2):
		var a0: float = rot * (1.0 if sq_i == 0 else -1.0) + float(sq_i) * (PI * 0.25)
		var pts := PackedVector2Array()
		for k in range(5):
			var ang: float = a0 + float(k) * (PI * 0.5)
			pts.append(c + Vector2(cos(ang), sin(ang)) * r_mid)
		canvas.draw_polyline(pts, Color(rc.r, rc.g, rc.b, alpha * 0.65), 1.1)
	# Outer tick notches
	for i in range(16):
		var a: float = -rot * 0.7 + TAU * (float(i) / 16.0)
		canvas.draw_line(c + Vector2(cos(a), sin(a)) * (r_mid + 3.0), c + Vector2(cos(a), sin(a)) * (r_out - 2.0), Color(rd.r, rd.g, rd.b, alpha * 0.7), 1.0)


static func _draw_ruins_silhouette(canvas: CanvasItem, ox: float, pal: Dictionary) -> void:
	var sil: Color = pal["silhouette"] as Color
	var pillars := [
		[-12, 138, 28, 94], [52, 154, 20, 78], [116, 128, 22, 104], [190, 162, 18, 70],
		[276, 146, 24, 86], [356, 152, 22, 80], [420, 118, 30, 114], [472, 148, 24, 84],
	]
	for p in pillars:
		var rx: float = float(p[0]) - ox * 0.45
		var ry: float = float(p[1])
		var rw: float = float(p[2])
		var rh: float = float(p[3])
		canvas.draw_rect(Rect2(rx, ry, rw, rh), sil)
		# Broken battlement top
		canvas.draw_rect(Rect2(rx - 2, ry - 4, rw + 4, 5), sil.lightened(0.08))


static func _draw_platform(canvas: CanvasItem, plat: Rect2, pal: Dictionary, t: float) -> void:
	var st: Color = pal["stone"] as Color
	var hi: Color = pal["stone_hi"] as Color
	var tr: Color = pal["trim"] as Color
	# Soft drop shadow
	canvas.draw_rect(Rect2(plat.position + Vector2(2, 4), plat.size), Color(0, 0, 0, 0.38))
	# Stone slab body
	canvas.draw_rect(plat, st)
	# Highlight top lip (clear walkable ledge!)
	canvas.draw_rect(Rect2(plat.position, Vector2(plat.size.x, 3.0)), hi)
	# Subtle glowing rune trim under lip
	var ga: float = 0.48 + 0.14 * sin(t * 2.4 + plat.position.x * 0.05)
	canvas.draw_line(Vector2(plat.position.x + 2, plat.position.y + 3.5), Vector2(plat.end.x - 2, plat.position.y + 3.5), Color(tr.r, tr.g, tr.b, ga), 1.0)
	# Brick joints
	var bx: float = plat.position.x + 18.0
	while bx < plat.end.x - 4.0:
		canvas.draw_line(Vector2(bx, plat.position.y + 3), Vector2(bx, plat.end.y), Color(0.08, 0.08, 0.14, 0.8), 1.0)
		bx += 18.0
	canvas.draw_rect(plat, Color(0.06, 0.05, 0.10, 0.92), false, 1.0)


static func _draw_stone_floor(canvas: CanvasItem, pal: Dictionary, t: float) -> void:
	var st: Color = pal["stone"] as Color
	var hi: Color = pal["stone_hi"] as Color
	var tr: Color = pal["trim"] as Color
	var dark: Color = st.darkened(0.35)
	canvas.draw_rect(Rect2(-40, GROUND_Y, 560, 48), dark)
	# 2 staggered brick courses
	for row in range(2):
		var ry: float = GROUND_Y + 4.0 + float(row) * 16.0
		var bx: float = -32.0 + (16.0 if row == 1 else 0.0)
		while bx < 520.0:
			var bcol: Color = st if (int(bx / 32.0) + row) % 2 == 0 else st.darkened(0.10)
			canvas.draw_rect(Rect2(bx, ry, 30.0, 14.0), bcol)
			canvas.draw_line(Vector2(bx, ry), Vector2(bx + 30.0, ry), hi.darkened(0.25), 1.0)
			bx += 32.0
	# Crisp walkable top stone ledge + faint rune edge
	canvas.draw_rect(Rect2(-40, GROUND_Y, 560, 4.0), hi)
	var edge_a: float = 0.55 + 0.15 * sin(t * 2.5)
	canvas.draw_line(Vector2(-40, GROUND_Y), Vector2(520, GROUND_Y), Color(tr.r, tr.g, tr.b, edge_a), 1.2)


static func _draw_bamboo_forest(canvas: CanvasItem, ox: float, t: float, pal: Dictionary) -> void:
	var sil: Color = pal["silhouette"] as Color
	# Cluster bamboo stalks organically along left & right flanks, leaving moon/center clear
	var stalks := [
		[14, 7.0, -4.0], [32, 5.0, 2.5], [48, 8.0, -2.0], [74, 4.5, 4.0], [96, 6.0, -1.5],
		[386, 5.5, 3.0], [412, 7.5, -2.5], [434, 5.0, 1.5], [454, 8.0, -3.0], [472, 6.0, 2.0],
	]
	for i in range(stalks.size()):
		var st: Array = stalks[i]
		var bx: float = float(st[0]) - ox * 0.35
		var w: float = float(st[1])
		var lean: float = float(st[2])
		var top_y: float = 18.0 + float(i % 3) * 14.0
		var bot := Vector2(bx, GROUND_Y)
		var top := Vector2(bx + lean, top_y)
		canvas.draw_line(bot, top, sil.lightened(0.06), w)
		for f in [0.22, 0.44, 0.66, 0.84]:
			var pt: Vector2 = bot.lerp(top, f)
			canvas.draw_line(pt + Vector2(-w * 0.55, 0), pt + Vector2(w * 0.55, 0), Color(0.55, 0.36, 0.96, 0.30), 1.0)
		# Small drooping bamboo leaf tufts
		var dir: float = 1.0 if (i % 2 == 0) else -1.0
		for ly in [top_y + 18.0, top_y + 42.0]:
			var lp := Vector2(bx + lean * 0.7, ly)
			canvas.draw_colored_polygon(PackedVector2Array([lp, lp + Vector2(dir * 16, 4), lp + Vector2(dir * 10, 8)]), sil.lightened(0.08))
	# Layered purple cemetery mist & distant gravestone silhouettes near floor
	var drift: float = sin(t * 0.6) * 14.0
	canvas.draw_rect(Rect2(-20, GROUND_Y - 28, 520, 28), Color(0.45, 0.22, 0.78, 0.14))
	for gx in [138.0, 162.0, 294.0, 326.0]:
		var rx: float = gx - ox * 0.45
		canvas.draw_rect(Rect2(rx - 5, GROUND_Y - 14, 10, 14), sil)
		canvas.draw_circle(Vector2(rx, GROUND_Y - 14), 5.0, sil)
	canvas.draw_circle(Vector2(140 + drift, GROUND_Y - 12), 54.0, Color(0.54, 0.36, 0.96, 0.08))
	canvas.draw_circle(Vector2(340 - drift, GROUND_Y - 14), 60.0, Color(0.54, 0.36, 0.96, 0.08))


static func _draw_tomb_columns(canvas: CanvasItem, ox: float, t: float, pal: Dictionary) -> void:
	var sil: Color = pal["silhouette"] as Color
	var gold: Color = pal["rune"] as Color
	for cx in [32.0, 118.0, 240.0, 362.0, 448.0]:
		var rx: float = cx - ox * 0.35
		canvas.draw_rect(Rect2(rx - 10, 46, 20, GROUND_Y - 46), sil)
		canvas.draw_rect(Rect2(rx - 14, 42, 28, 6), sil.lightened(0.14))
		var pulse: float = 0.35 + 0.35 * absf(sin(t * 2.0 + cx * 0.05))
		for gy in [74.0, 108.0, 142.0, 176.0]:
			canvas.draw_rect(Rect2(rx - 3, gy, 6, 12), Color(gold.r, gold.g, gold.b, pulse), false, 1.0)


static func _draw_blood_peaks(canvas: CanvasItem, ox: float, t: float, pal: Dictionary) -> void:
	var sil: Color = pal["silhouette"] as Color
	var cr: Color = pal["rune_dim"] as Color
	var peaks := [
		[-20, 232, 65, 110, 150, 232], [90, 232, 185, 86, 280, 232],
		[220, 232, 315, 102, 410, 232], [350, 232, 435, 92, 520, 232],
	]
	for p in peaks:
		canvas.draw_colored_polygon(PackedVector2Array([
			Vector2(float(p[0]) - ox * 0.3, float(p[1])),
			Vector2(float(p[2]) - ox * 0.3, float(p[3])),
			Vector2(float(p[4]) - ox * 0.3, float(p[5])),
		]), sil)
	# Cracked lightning rods
	for lx in [72.0, 240.0, 408.0]:
		var rx: float = lx - ox * 0.15
		canvas.draw_rect(Rect2(rx - 4, 152, 8, GROUND_Y - 152), sil.lightened(0.12))
		canvas.draw_line(Vector2(rx, 130), Vector2(rx, 152), cr.lightened(0.3), 1.6)
		if int(t * 2.5 + lx) % 5 == 0:
			canvas.draw_circle(Vector2(rx, 130), 6.0, Color(1.0, 0.45, 0.35, 0.65))


static func _draw_stuck_swords(canvas: CanvasItem, pal: Dictionary) -> void:
	var tr: Color = pal["trim"] as Color
	var spots := [Vector2(76, 174), Vector2(146, 174), Vector2(218, 134), Vector2(342, 174), Vector2(404, 174)]
	for i in range(spots.size()):
		var b: Vector2 = spots[i]
		var tilt: float = -3.0 if (i % 2 == 0) else 3.0
		canvas.draw_line(b, b + Vector2(tilt, -16.0), Color(0.75, 0.88, 0.96, 0.72), 1.8)
		canvas.draw_line(b + Vector2(tilt - 4.0, -12.0), b + Vector2(tilt + 4.0, -12.0), tr, 1.4)
