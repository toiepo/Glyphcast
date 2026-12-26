class_name HallWorld
extends Node2D

signal nearby_zone_changed(zone_id: StringName, prompt_text: String)
signal gate_entered

const _Prog := preload("res://scripts/data/progression_service.gd")
const _Renderer := preload("res://scripts/lobby/hall_renderer.gd")
const _Cache := preload("res://scripts/vfx/procedural_sprite_cache.gd")

const HALL_BOUNDS := _Renderer.HALL_BOUNDS
const GATE_POS := Vector2(240, 108)
const HEROES_POS := Vector2(92, 158)
const HERO_PLAQUE_POS := _Renderer.HERO_PLAQUE_POS
const SHOP_POS := Vector2(342, 194)
const PLAYER_RADIUS: float = 11.0
const SOLID_RECTS: Array[Rect2] = [
	Rect2(0, 0, 198, 128),      # North-left stone wall & pillars
	Rect2(282, 0, 22, 128),     # Right portal pillar beside stairs
	Rect2(304, 0, 176, 208),    # North-right wall, merchant, wooden shop counter & weapon rack
	Rect2(0, 128, 32, 142),     # Far-left stone wall edge
	Rect2(448, 208, 32, 62),    # Far-right lower stone wall edge
]
const INTERACT_RADIUS: float = 48.0
const WALK_SPEED: float = 96.0

var joystick: FloatingJoystick = null
var move_enabled: bool = true

var _tiles: Array[Texture2D] = []
var _hall_bg_tex: Texture2D = null
var _torch_tex: Texture2D = null
var _merchant_tex: Texture2D = null
var _portal_vortex_tex: Texture2D = null
var _pedestal_rune_tex: Texture2D = null
var _plaque_frame_tex: Texture2D = null
var _embers: Array[Dictionary] = []
var _anim_t: float = 0.0
var _player_pos: Vector2 = Vector2(240, 186)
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
	if ResourceLoader.exists("res://assets/maps/hall_sanctuary.png"):
		_hall_bg_tex = load("res://assets/maps/hall_sanctuary.png") as Texture2D
	if ResourceLoader.exists("res://assets/sprites/chibi/merchant_npc.png"):
		_merchant_tex = load("res://assets/sprites/chibi/merchant_npc.png") as Texture2D
	if ResourceLoader.exists("res://assets/ui/portal_vortex.png"):
		_portal_vortex_tex = load("res://assets/ui/portal_vortex.png") as Texture2D
	if ResourceLoader.exists("res://assets/ui/pedestal_rune.png"):
		_pedestal_rune_tex = load("res://assets/ui/pedestal_rune.png") as Texture2D
	if ResourceLoader.exists("res://assets/ui/plaque_frame.png"):
		_plaque_frame_tex = load("res://assets/ui/plaque_frame.png") as Texture2D
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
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
	for hid in GameState.hero_order:
		var ped: Vector2 = _Renderer.PEDESTAL_COORDS.get(hid, HEROES_POS)
		var spr := AnimatedSprite2D.new()
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		var psc: float = 0.32 if ResourceLoader.exists("res://assets/sprites/chibi/hero_%s_sheet.png" % String(hid)) else 0.9
		spr.scale = Vector2(psc, psc)
		spr.position = ped - Vector2(0, 16); spr.z_index = 2
		var sf: SpriteFrames = _Cache.get_hero_frames(String(hid))
		spr.sprite_frames = sf
		if sf != null: spr.play(&"idle")
		add_child(spr); _pedestal_sprites[hid] = spr


func _setup_player_sprite() -> void:
	_player_sprite = AnimatedSprite2D.new()
	_player_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_player_sprite.scale = Vector2(0.42, 0.42); _player_sprite.z_index = 5
	add_child(_player_sprite)


func sync_active_hero() -> void:
	var hid: StringName = GameState.get_selected_hero().id
	if _player_sprite != null and _loaded_hero_id != hid:
		_loaded_hero_id = hid
		var sc: float = 0.42 if ResourceLoader.exists("res://assets/sprites/chibi/hero_%s_sheet.png" % String(hid)) else 1.15
		_player_sprite.scale = Vector2(sc, sc)
		var sf: SpriteFrames = _Cache.get_hero_frames(String(hid))
		_player_sprite.sprite_frames = sf
		if sf != null: _player_sprite.play(&"idle")
	for k in _pedestal_sprites.keys():
		var spr := _pedestal_sprites[k] as AnimatedSprite2D
		var unlocked: bool = _Prog.is_hero_unlocked(k)
		spr.visible = (k != hid)
		spr.modulate = Color.WHITE if unlocked else Color(0.14, 0.14, 0.22, 0.82)
		if unlocked and spr.sprite_frames != null and not spr.is_playing(): spr.play(&"idle")
		elif not unlocked: spr.pause()
	queue_redraw()


func reset_walk_lock() -> void:
	_gate_lock = false
	_player_pos.y = maxf(_player_pos.y, 142.0)


func resolve_walk_pos(pos: Vector2) -> Vector2:
	var p: Vector2 = pos
	for _pass in range(2):
		for r in SOLID_RECTS:
			var closest := Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.y, r.position.y, r.end.y))
			var diff: Vector2 = p - closest
			var dist: float = diff.length()
			if dist < 0.001:
				var ld := p.x - r.position.x; var rd := r.end.x - p.x
				var td := p.y - r.position.y; var bd := r.end.y - p.y
				var md := minf(minf(ld, rd), minf(td, bd))
				if md == ld: p.x = r.position.x - PLAYER_RADIUS
				elif md == rd: p.x = r.end.x + PLAYER_RADIUS
				elif md == td: p.y = r.position.y - PLAYER_RADIUS
				else: p.y = r.end.y + PLAYER_RADIUS
			elif dist < PLAYER_RADIUS:
				p = closest + (diff / dist) * PLAYER_RADIUS
	p.x = clampf(p.x, HALL_BOUNDS.position.x + PLAYER_RADIUS, HALL_BOUNDS.end.x - PLAYER_RADIUS)
	p.y = clampf(p.y, HALL_BOUNDS.position.y, HALL_BOUNDS.end.y - PLAYER_RADIUS)
	return p


func get_current_zone() -> StringName:
	return _current_zone


func get_hero_plaque_rect() -> Rect2:
	return Rect2(HERO_PLAQUE_POS - Vector2(49.0, 9.0), Vector2(98.0, 18.0))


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
		_player_pos = resolve_walk_pos(_player_pos + dir * WALK_SPEED * delta)
		if _player_sprite != null and _player_sprite.sprite_frames != null and _player_sprite.sprite_frames.has_animation(&"walk") and _player_sprite.animation != &"walk":
			_player_sprite.play(&"walk")
	else:
		if _player_sprite != null and _player_sprite.sprite_frames != null and _player_sprite.sprite_frames.has_animation(&"idle") and _player_sprite.animation != &"idle":
			_player_sprite.play(&"idle")

	if _player_sprite != null:
		_player_sprite.position = _player_pos + Vector2(0, -21)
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
	if move_enabled and not _gate_lock and _player_pos.y <= 116.0 and absf(_player_pos.x - GATE_POS.x) <= 32.0:
		_gate_lock = true
		gate_entered.emit()
		return
	var next_zone: StringName = &""
	var prompt: String = ""
	if _player_pos.distance_to(GATE_POS + Vector2(0, 16)) <= 46.0:
		next_zone = &"gate"
		prompt = "VÀO CỔNG"
	elif _player_pos.distance_to(HEROES_POS + Vector2(20, 10)) <= 64.0:
		next_zone = &"heroes"
		prompt = "CHỌN TƯỚNG"
	elif _player_pos.distance_to(SHOP_POS) <= 68.0:
		next_zone = &"shop"
		prompt = "MỞ SHOP"
	if next_zone != _current_zone:
		_current_zone = next_zone
		nearby_zone_changed.emit(next_zone, prompt)


func _draw() -> void:
	_Renderer.draw_hall(self, {
		"anim_t": _anim_t,
		"zone": _current_zone,
		"active_hero_id": _loaded_hero_id,
		"player_pos": _player_pos,
		"hall_bg_tex": _hall_bg_tex,
		"tiles": _tiles,
		"torch_tex": _torch_tex,
		"merchant_tex": _merchant_tex,
		"portal_vortex_tex": _portal_vortex_tex,
		"pedestal_rune_tex": _pedestal_rune_tex,
		"plaque_frame_tex": _plaque_frame_tex,
		"embers": _embers,
	})
