class_name ArenaRenderer
extends Node2D

@export var arena_bounds: Rect2 = Rect2(10, 32, 460, 228)

var _tiles: Array[Texture2D] = []
var _torch_tex: Texture2D = null
var _torch_positions: Array[Vector2] = []
var _embers: Array[Dictionary] = []
var _flicker_time: float = 0.0
var biome_id: int = 0
var _floor_tint: Color = Color.WHITE
var _rune_outer: Color = Color(0.76, 0.58, 0.3, 0.38)
var _rune_inner: Color = Color(0.45, 0.85, 0.82, 0.26)
var _ember_color: Color = Color(1.0, 0.78, 0.34, 1.0)
var _wall_color: Color = Color(0.32, 0.3, 0.44, 1.0)


func set_biome_for_stage(stage_idx: int, is_endless: bool) -> void:
	if is_endless or stage_idx >= 8:
		biome_id = 2  # Ngai Ấn Cổ / Endless (Frost-Violet)
		_floor_tint = Color(0.78, 0.82, 1.0)
		_rune_outer = Color(0.68, 0.44, 1.0, 0.42)
		_rune_inner = Color(0.42, 0.94, 1.0, 0.32)
		_ember_color = Color(0.48, 0.92, 1.0, 1.0)
		_wall_color = Color(0.32, 0.26, 0.52, 1.0)
	elif stage_idx >= 5:
		biome_id = 1  # Cổng Sắt & Thư Viện (Crimson-Obsidian)
		_floor_tint = Color(1.0, 0.82, 0.82)
		_rune_outer = Color(0.92, 0.32, 0.36, 0.42)
		_rune_inner = Color(0.95, 0.72, 0.3, 0.3)
		_ember_color = Color(1.0, 0.42, 0.24, 1.0)
		_wall_color = Color(0.46, 0.22, 0.26, 1.0)
	else:
		biome_id = 0  # Ngục Tro Tàn (Slate-Gold)
		_floor_tint = Color.WHITE
		_rune_outer = Color(0.76, 0.58, 0.3, 0.38)
		_rune_inner = Color(0.45, 0.85, 0.82, 0.26)
		_ember_color = Color(1.0, 0.78, 0.34, 1.0)
		_wall_color = Color(0.32, 0.3, 0.44, 1.0)
	queue_redraw()


func _ready() -> void:
	for i in range(3):
		var t := load("res://assets/sprites/tile_floor_%d.png" % i) as Texture2D
		if t != null:
			_tiles.append(t)
	_torch_tex = load("res://assets/sprites/torch.png") as Texture2D
	_torch_positions = [
		Vector2(arena_bounds.position.x + 12, arena_bounds.position.y + 4),
		Vector2(arena_bounds.get_center().x - 80, arena_bounds.position.y + 4),
		Vector2(arena_bounds.get_center().x + 80, arena_bounds.position.y + 4),
		Vector2(arena_bounds.end.x - 12, arena_bounds.position.y + 4),
		Vector2(arena_bounds.position.x + 12, arena_bounds.end.y - 10),
		Vector2(arena_bounds.end.x - 12, arena_bounds.end.y - 10),
	]
	for i in range(18):
		_embers.append({
			"pos": Vector2(randf_range(arena_bounds.position.x + 12, arena_bounds.end.x - 12), randf_range(arena_bounds.position.y + 8, arena_bounds.end.y - 8)),
			"spd": randf_range(7.0, 18.0),
			"phase": randf_range(0.0, TAU),
			"size": randf_range(1.0, 2.0),
		})


func _process(delta: float) -> void:
	_flicker_time += delta
	for em in _embers:
		var p: Vector2 = em["pos"]
		p.y -= float(em["spd"]) * delta
		p.x += sin(_flicker_time * 1.8 + float(em["phase"])) * 6.0 * delta
		if p.y < arena_bounds.position.y + 4.0:
			p.y = arena_bounds.end.y - 6.0
			p.x = randf_range(arena_bounds.position.x + 12, arena_bounds.end.x - 12)
		em["pos"] = p
	queue_redraw()


func set_aim_preview(_pos: Vector2, _radius: float, _color: Color) -> void:
	pass


func clear_aim_preview() -> void:
	pass


func _draw() -> void:
	# Nền hầm ngục ngoài tối
	draw_rect(Rect2(Vector2(-120, -40), Vector2(720, 360)), Color(0.055, 0.05, 0.085, 1.0))

	# Sàn đá Pixel Art 16x16 đồng nhất texel
	if _tiles.size() > 0:
		var y: float = arena_bounds.position.y
		var row_i: int = 0
		while y < arena_bounds.end.y:
			var x: float = arena_bounds.position.x
			var col_i: int = 0
			while x < arena_bounds.end.x:
				var h: int = (row_i * 7 + col_i * 13) % 11
				var ti: int = 1 if h == 0 else (2 if h == 5 else 0)
				draw_texture(_tiles[ti], Vector2(x, y), _floor_tint)
				x += 16.0
				col_i += 1
			y += 16.0
			row_i += 1
	else:
		draw_rect(arena_bounds, Color(0.105, 0.1, 0.15, 1.0))

	# Vòng ấn cổ xoay chậm theo biome
	var c: Vector2 = arena_bounds.get_center()
	var rot: float = _flicker_time * 0.18
	draw_circle(c, 52.0, Color(_rune_outer.r, _rune_outer.g, _rune_outer.b, 0.05))
	draw_arc(c, 48.0, 0.0, TAU, 48, _rune_outer, 1.6)
	draw_arc(c, 36.0, 0.0, TAU, 36, _rune_inner, 1.1)
	for i in range(8):
		var a: float = rot + TAU * (float(i) / 8.0)
		var p1: Vector2 = c + Vector2(cos(a), sin(a)) * 36.0
		var p2: Vector2 = c + Vector2(cos(a), sin(a)) * 48.0
		draw_line(p1, p2, Color(_rune_outer.r, _rune_outer.g, _rune_outer.b, 0.45), 1.1)
		if i % 2 == 0:
			var gp: Vector2 = c + Vector2(cos(a + 0.39), sin(a + 0.39)) * 42.0
			draw_rect(Rect2(gp - Vector2(1.5, 1.5), Vector2(3, 3)), Color(_rune_inner.r, _rune_inner.g, _rune_inner.b, 0.55))

	# Tường bao hầm ngục + cột góc nổi khối
	draw_rect(arena_bounds, _wall_color, false, 4.5)
	draw_rect(arena_bounds.grow(2.5), Color(0.05, 0.045, 0.08, 1.0), false, 1.8)
	for corner in [
		arena_bounds.position,
		Vector2(arena_bounds.end.x - 10, arena_bounds.position.y),
		Vector2(arena_bounds.position.x, arena_bounds.end.y - 10),
		arena_bounds.end - Vector2(10, 10),
	]:
		draw_rect(Rect2(corner, Vector2(10, 10)), Color(0.24, 0.22, 0.34, 1.0))
		draw_rect(Rect2(corner, Vector2(10, 10)), _wall_color.lightened(0.2), false, 1.0)

	# Đuốc tường lập lòe ánh sáng ấm + bụi lửa theo biome
	if _torch_tex != null:
		for i in range(_torch_positions.size()):
			var tp: Vector2 = _torch_positions[i]
			var pulse: float = 0.85 + 0.15 * sin(_flicker_time * 7.0 + float(i) * 1.7)
			draw_circle(tp, 34.0 * pulse, Color(_ember_color.r, _ember_color.g, _ember_color.b, 0.09 * pulse))
			draw_circle(tp, 16.0 * pulse, Color(_ember_color.r, _ember_color.g, _ember_color.b, 0.16 * pulse))
			draw_texture(_torch_tex, tp - Vector2(8, 8))
	for em in _embers:
		var ea: float = 0.25 + 0.45 * absf(sin(_flicker_time * 2.5 + float(em["phase"])))
		draw_circle(em["pos"] as Vector2, float(em["size"]), Color(_ember_color.r, _ember_color.g, _ember_color.b, ea))
