class_name HallWorld
extends Node2D

signal nearby_zone_changed(zone_id: StringName, prompt_text: String)
signal gate_entered

const HALL_BOUNDS := Rect2(34, 62, 412, 174)
const GATE_POS := Vector2(240, 62)
const HEROES_POS := Vector2(90, 150)
const SHOP_POS := Vector2(390, 150)
const INTERACT_RADIUS: float = 48.0
const WALK_SPEED: float = 96.0

var joystick: FloatingJoystick = null
var move_enabled: bool = true

var _tiles: Array[Texture2D] = []
var _torch_tex: Texture2D = null
var _embers: Array[Dictionary] = []
var _anim_t: float = 0.0
var _player_pos: Vector2 = Vector2(240, 166)
var _facing_left: bool = false
var _player_sprite: AnimatedSprite2D = null
var _loaded_hero_id: StringName = &""
var _pedestal_sprites: Dictionary = {}
var _current_zone: StringName = &""
var _gate_lock: bool = false


func _ready() -> void:
	for i in range(3):
		var t := load("res://assets/sprites/tile_floor_%d.png" % i) as Texture2D
		if t != null:
			_tiles.append(t)
	_torch_tex = load("res://assets/sprites/torch.png") as Texture2D
	for _i in range(18):
		_embers.append({
			"pos": Vector2(randf_range(HALL_BOUNDS.position.x + 8, HALL_BOUNDS.end.x - 8), randf_range(HALL_BOUNDS.position.y, HALL_BOUNDS.end.y)),
			"spd": randf_range(7.0, 16.0),
			"phase": randf_range(0.0, TAU),
		})
	_setup_pedestal_heroes()
	_setup_player_sprite()
	sync_active_hero()


func _setup_pedestal_heroes() -> void:
	var offsets := [
		[&"runebreaker", Vector2(72, 128)],
		[&"iron_paladin", Vector2(96, 152)],
		[&"frost_stalker", Vector2(72, 178)],
	]
	for pair in offsets:
		var hid: StringName = pair[0]
		var pos: Vector2 = pair[1]
		var spr := AnimatedSprite2D.new()
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.scale = Vector2(0.86, 0.86)
		spr.position = pos
		var sf := SpriteSheetBuilder.build_frames(
			"res://assets/sprites/sheets/hero_%s_sheet.png" % String(hid),
			32, 32,
			{"idle": [0, 4, 6.0, true], "walk": [4, 4, 10.0, true], "attack": [8, 3, 14.0, false]}
		)
		spr.sprite_frames = sf
		if sf != null:
			spr.play(&"idle")
		add_child(spr)
		_pedestal_sprites[hid] = spr


func _setup_player_sprite() -> void:
	_player_sprite = AnimatedSprite2D.new()
	_player_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_player_sprite.scale = Vector2(0.95, 0.95)
	_player_sprite.z_index = 5
	add_child(_player_sprite)


func sync_active_hero() -> void:
	var hid: StringName = GameState.get_selected_hero().id
	if _player_sprite != null and _loaded_hero_id != hid:
		_loaded_hero_id = hid
		var sf := SpriteSheetBuilder.build_frames(
			"res://assets/sprites/sheets/hero_%s_sheet.png" % String(hid),
			32, 32,
			{"idle": [0, 4, 6.0, true], "walk": [4, 4, 10.0, true], "attack": [8, 3, 14.0, false]}
		)
		_player_sprite.sprite_frames = sf
		if sf != null:
			_player_sprite.play(&"idle")
	for k in _pedestal_sprites.keys():
		var spr := _pedestal_sprites[k] as AnimatedSprite2D
		spr.visible = (k != hid)
	queue_redraw()


func reset_walk_lock() -> void:
	_gate_lock = false
	_player_pos.y = maxf(_player_pos.y, 92.0)


func get_current_zone() -> StringName:
	return _current_zone


func _process(delta: float) -> void:
	_anim_t += delta
	for em in _embers:
		var p: Vector2 = em["pos"]
		p.y -= float(em["spd"]) * delta
		p.x += sin(_anim_t * 1.7 + float(em["phase"])) * 5.0 * delta
		if p.y < HALL_BOUNDS.position.y - 10.0:
			p.y = HALL_BOUNDS.end.y
			p.x = randf_range(HALL_BOUNDS.position.x + 8, HALL_BOUNDS.end.x - 8)
		em["pos"] = p

	var dir: Vector2 = _read_move() if move_enabled else Vector2.ZERO
	if dir.length() > 0.08:
		_facing_left = (dir.x < -0.1)
		_player_pos += dir * WALK_SPEED * delta
		_player_pos.x = clampf(_player_pos.x, HALL_BOUNDS.position.x + 10, HALL_BOUNDS.end.x - 10)
		_player_pos.y = clampf(_player_pos.y, HALL_BOUNDS.position.y + 4, HALL_BOUNDS.end.y - 6)
		if _player_sprite != null and _player_sprite.sprite_frames != null and _player_sprite.sprite_frames.has_animation(&"walk") and _player_sprite.animation != &"walk":
			_player_sprite.play(&"walk")
	else:
		if _player_sprite != null and _player_sprite.sprite_frames != null and _player_sprite.sprite_frames.has_animation(&"idle") and _player_sprite.animation != &"idle":
			_player_sprite.play(&"idle")

	if _player_sprite != null:
		_player_sprite.position = _player_pos + Vector2(0, -10)
		_player_sprite.flip_h = _facing_left

	_update_proximity()
	queue_redraw()


func _read_move() -> Vector2:
	if joystick != null and joystick.move_vector.length() > 0.05:
		return joystick.move_vector.normalized()
	var kb := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		kb.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		kb.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		kb.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		kb.y += 1.0
	return kb.normalized() if kb.length() > 0.0 else Vector2.ZERO


func _update_proximity() -> void:
	if move_enabled and not _gate_lock and _player_pos.y <= 70.0 and absf(_player_pos.x - GATE_POS.x) <= 26.0:
		_gate_lock = true
		gate_entered.emit()
		return
	var next_zone: StringName = &""
	var prompt: String = ""
	if _player_pos.distance_to(GATE_POS + Vector2(0, 14)) <= INTERACT_RADIUS:
		next_zone = &"gate"
		prompt = "VÀO CỔNG"
	elif _player_pos.distance_to(HEROES_POS + Vector2(18, 0)) <= INTERACT_RADIUS + 8.0:
		next_zone = &"heroes"
		prompt = "CHỌN TƯỚNG"
	elif _player_pos.distance_to(SHOP_POS - Vector2(18, 0)) <= INTERACT_RADIUS + 8.0:
		next_zone = &"shop"
		prompt = "MỞ SHOP"
	if next_zone != _current_zone:
		_current_zone = next_zone
		nearby_zone_changed.emit(next_zone, prompt)


func _draw() -> void:
	var font := ThemeDB.fallback_font
	# Outer dark stone background
	draw_rect(Rect2(Vector2.ZERO, Vector2(480, 270)), Color(0.05, 0.045, 0.08, 1.0))

	# Stone floor tiles inside Hall
	if _tiles.size() > 0:
		var y: float = HALL_BOUNDS.position.y - 16.0
		var ri: int = 0
		while y < HALL_BOUNDS.end.y:
			var x: float = HALL_BOUNDS.position.x
			var ci: int = 0
			while x < HALL_BOUNDS.end.x:
				var h: int = (ri * 5 + ci * 11) % 9
				var ti: int = 1 if h == 0 else (2 if h == 4 else 0)
				draw_texture(_tiles[ti], Vector2(x, y))
				x += 16.0
				ci += 1
			y += 16.0
			ri += 1

	# Walls & gold trim
	draw_rect(Rect2(HALL_BOUNDS.position.x, HALL_BOUNDS.position.y - 26, HALL_BOUNDS.size.x, HALL_BOUNDS.size.y + 26), Color(0.28, 0.26, 0.4, 1.0), false, 4.0)
	draw_rect(Rect2(HALL_BOUNDS.position.x, HALL_BOUNDS.position.y - 26, HALL_BOUNDS.size.x, 22), Color(0.14, 0.12, 0.22, 1.0))
	draw_line(Vector2(HALL_BOUNDS.position.x, HALL_BOUNDS.position.y - 4), Vector2(HALL_BOUNDS.end.x, HALL_BOUNDS.position.y - 4), Color(0.86, 0.7, 0.3, 0.65), 1.5)

	# Crimson-gold royal carpet leading to the Dungeon Gate
	draw_rect(Rect2(Vector2(214, 62), Vector2(52, 166)), Color(0.36, 0.11, 0.16, 0.92))
	draw_rect(Rect2(Vector2(214, 62), Vector2(52, 166)), Color(0.9, 0.72, 0.3, 0.85), false, 1.5)
	draw_rect(Rect2(Vector2(218, 66), Vector2(44, 158)), Color(0.75, 0.56, 0.22, 0.35), false, 1.0)

	# 1. NORTH LANDMARK: DUNGEON GATE
	var pulse: float = 0.85 + 0.15 * sin(_anim_t * 3.5)
	draw_rect(Rect2(Vector2(204, 38), Vector2(72, 34)), Color(0.22, 0.2, 0.32, 1.0))
	draw_rect(Rect2(Vector2(204, 38), Vector2(72, 34)), Color(0.88, 0.72, 0.32, 1.0), false, 2.0)
	draw_circle(Vector2(240, 60), 24.0 * pulse, Color(0.3, 0.88, 0.92, 0.16))
	draw_rect(Rect2(Vector2(218, 44), Vector2(44, 28)), Color(0.08, 0.16, 0.28, 1.0))
	draw_circle(Vector2(240, 58), 14.0 * pulse, Color(0.32, 0.9, 0.96, 0.55))
	draw_circle(Vector2(240, 58), 8.0 * pulse, Color(0.72, 0.45, 1.0, 0.75))
	draw_arc(Vector2(240, 58), 12.0, _anim_t * 1.4, _anim_t * 1.4 + PI * 1.4, 20, Color(1, 1, 1, 0.7), 1.4)
	_draw_plaque(font, Vector2(240, 86), "CỔNG HẦM NGỤC", Color(0.38, 0.94, 0.9), _current_zone == &"gate")

	# Decorative wall banners & stone pillars
	for bx in [164.0, 316.0]:
		var bcol: Color = Color(0.46, 0.18, 0.52) if bx < 240.0 else Color(0.68, 0.2, 0.26)
		draw_rect(Rect2(Vector2(bx - 7, 36), Vector2(14, 24)), bcol)
		draw_rect(Rect2(Vector2(bx - 7, 36), Vector2(14, 24)), Color(0.92, 0.76, 0.32), false, 1.0)
		draw_rect(Rect2(Vector2(bx - 2, 42), Vector2(4, 10)), Color(1.0, 0.88, 0.42))
	for px in [186.0, 294.0]:
		draw_rect(Rect2(Vector2(px - 6, 36), Vector2(12, 32)), Color(0.26, 0.24, 0.36))
		draw_rect(Rect2(Vector2(px - 6, 36), Vector2(12, 32)), Color(0.46, 0.44, 0.6), false, 1.0)

	# 2. LEFT WING: HERO SANCTUARY ALCOVE (with glowing floor runes)
	draw_rect(Rect2(Vector2(48, 110), Vector2(68, 86)), Color(0.11, 0.12, 0.22, 0.72))
	draw_rect(Rect2(Vector2(48, 110), Vector2(68, 86)), Color(0.45, 0.82, 0.95, 0.65 if _current_zone == &"heroes" else 0.3), false, 1.4)
	draw_arc(Vector2(82, 152), 28.0, _anim_t * 0.4, _anim_t * 0.4 + TAU, 24, Color(0.38, 0.88, 1.0, 0.22), 1.0)
	for ped in [Vector2(72, 138), Vector2(96, 162), Vector2(72, 188)]:
		draw_circle(ped, 11.0, Color(0.22, 0.2, 0.32, 0.95))
		draw_arc(ped, 11.0, 0.0, TAU, 16, Color(0.88, 0.72, 0.3, 0.75), 1.2)
	_draw_plaque(font, Vector2(82, 208), "KHU ANH HÙNG", Color(0.55, 0.88, 1.0), _current_zone == &"heroes")

	# 3. RIGHT WING: SHOP & FORGE (handcrafted pixel merchant + weapon rack)
	draw_rect(Rect2(Vector2(364, 110), Vector2(68, 86)), Color(0.18, 0.12, 0.1, 0.78))
	draw_rect(Rect2(Vector2(364, 110), Vector2(68, 86)), Color(0.95, 0.76, 0.28, 0.8 if _current_zone == &"shop" else 0.35), false, 1.4)
	# Hooded pixel Merchant NPC behind counter
	var my: float = 122.0 + sin(_anim_t * 3.2) * 1.0
	draw_rect(Rect2(Vector2(392, my - 2), Vector2(14, 14)), Color(0.34, 0.18, 0.12)) # robe
	draw_rect(Rect2(Vector2(396, my), Vector2(6, 12)), Color(0.86, 0.68, 0.28)) # gold trim apron
	draw_rect(Rect2(Vector2(393, my - 10), Vector2(12, 9)), Color(0.26, 0.14, 0.22)) # hood
	draw_rect(Rect2(Vector2(395, my - 7), Vector2(8, 5)), Color(0.08, 0.06, 0.12)) # shadow face
	draw_rect(Rect2(Vector2(396, my - 5), Vector2(2, 2)), Color(1.0, 0.82, 0.28)) # amber eye L
	draw_rect(Rect2(Vector2(400, my - 5), Vector2(2, 2)), Color(1.0, 0.82, 0.28)) # amber eye R
	# Counter & glowing potion jars
	draw_rect(Rect2(Vector2(376, 132), Vector2(46, 14)), Color(0.38, 0.22, 0.12, 1.0))
	draw_rect(Rect2(Vector2(376, 132), Vector2(46, 14)), Color(0.88, 0.68, 0.28, 0.9), false, 1.0)
	draw_circle(Vector2(386, 132), 4.0, Color(0.95, 0.3, 0.42, 0.95))
	draw_circle(Vector2(398, 132), 4.0, Color(0.32, 0.88, 1.0, 0.95))
	draw_circle(Vector2(410, 132), 4.0, Color(0.45, 1.0, 0.6, 0.95))
	# Golden anvil & tiny weapon rack
	draw_rect(Rect2(Vector2(385, 166), Vector2(26, 12)), Color(0.32, 0.36, 0.46, 1.0))
	draw_rect(Rect2(Vector2(389, 162), Vector2(18, 6)), Color(0.88, 0.72, 0.32, 1.0))
	draw_line(Vector2(374, 158), Vector2(374, 178), Color(0.75, 0.82, 0.92), 2.0) # sword blade
	draw_line(Vector2(371, 164), Vector2(377, 164), Color(0.92, 0.74, 0.3), 2.0) # hilt
	_draw_plaque(font, Vector2(398, 208), "CỬA HÀNG", Color(1.0, 0.86, 0.3), _current_zone == &"shop")

	# Player ground shadow & golden selection ring
	draw_circle(_player_pos + Vector2(0, 2), 9.0, Color(0, 0, 0, 0.38))
	draw_arc(_player_pos + Vector2(0, 1), 11.0, 0.0, TAU, 20, Color(1.0, 0.86, 0.32, 0.55), 1.2)

	# Flickering wall torches
	if _torch_tex != null:
		for i in range(4):
			var tx: float = [132.0, 194.0, 286.0, 348.0][i]
			var tp := Vector2(tx, 52.0)
			var fl: float = 0.85 + 0.15 * sin(_anim_t * 6.5 + float(i) * 1.4)
			draw_circle(tp, 28.0 * fl, Color(1.0, 0.54, 0.18, 0.12 * fl))
			draw_texture(_torch_tex, tp - Vector2(8, 8))

	# Drifting golden embers
	for em in _embers:
		var ea: float = 0.28 + 0.45 * absf(sin(_anim_t * 2.5 + float(em["phase"])))
		draw_circle(em["pos"] as Vector2, 1.4, Color(1.0, 0.8, 0.34, ea))


func _draw_plaque(font: Font, center: Vector2, text: String, col: Color, highlighted: bool) -> void:
	var w: float = 96.0
	var r := Rect2(center - Vector2(w * 0.5, 8), Vector2(w, 15))
	draw_rect(r, Color(0.07, 0.06, 0.12, 0.96))
	draw_rect(r, col if highlighted else Color(col.r, col.g, col.b, 0.65), false, 1.5 if highlighted else 1.0)
	draw_string_outline(font, r.position + Vector2(0, 11), text, HORIZONTAL_ALIGNMENT_CENTER, w, 8, 2, Color(0.03, 0.025, 0.06, 1.0))
	draw_string(font, r.position + Vector2(0, 11), text, HORIZONTAL_ALIGNMENT_CENTER, w, 8, col if highlighted else Color(0.98, 0.98, 1.0))
