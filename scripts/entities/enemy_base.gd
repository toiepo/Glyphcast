class_name EnemyBase
extends CharacterBody2D

signal enemy_died(enemy: EnemyBase)

const _Helper := preload("res://scripts/entities/enemy_combat_helper.gd")
const _SideBg := preload("res://scripts/combat/side_scroller_bg_drawer.gd")
const _SHEET_SPECS := {
	EnemyData.Archetype.SWARMER: ["res://assets/sprites/sheets/enemy_goblin_sheet.png", 24, 24, 0.8], EnemyData.Archetype.SHIELDER: ["res://assets/sprites/sheets/enemy_shielder_sheet.png", 28, 32, 0.8],
	EnemyData.Archetype.SNIPER: ["res://assets/sprites/sheets/enemy_sniper_sheet.png", 24, 24, 0.8], EnemyData.Archetype.BOMBER: ["res://assets/sprites/sheets/enemy_bomber_sheet.png", 24, 24, 0.8],
	EnemyData.Archetype.HEX_WEAVER: ["res://assets/sprites/sheets/enemy_hex_weaver_sheet.png", 28, 32, 0.82], EnemyData.Archetype.BOSS_WARDEN: ["res://assets/sprites/sheets/boss_iron_warden_sheet.png", 48, 48, 0.88],
	EnemyData.Archetype.BOSS_ARCHLICH: ["res://assets/sprites/sheets/boss_archlich_sheet.png", 48, 64, 0.86],
}
const _CHIBI_SPECS := {
	EnemyData.Archetype.SWARMER: ["res://assets/sprites/chibi/enemy_goblin_sheet.png", 128, 128, 0.23], EnemyData.Archetype.SHIELDER: ["res://assets/sprites/chibi/enemy_shielder_sheet.png", 128, 128, 0.25],
	EnemyData.Archetype.SNIPER: ["res://assets/sprites/chibi/enemy_sniper_sheet.png", 128, 128, 0.24], EnemyData.Archetype.BOMBER: ["res://assets/sprites/chibi/enemy_bomber_sheet.png", 128, 128, 0.23],
	EnemyData.Archetype.HEX_WEAVER: ["res://assets/sprites/chibi/enemy_hex_weaver_sheet.png", 128, 128, 0.25], EnemyData.Archetype.BOSS_WARDEN: ["res://assets/sprites/chibi/boss_iron_warden_sheet.png", 160, 160, 0.34],
	EnemyData.Archetype.BOSS_ARCHLICH: ["res://assets/sprites/chibi/boss_archlich_sheet.png", 160, 160, 0.36],
}

var data: EnemyData = null
var status: StatusComponent = null
var projectiles_parent: Node2D = null
var vfx_parent: Node2D = null
var arena_bounds: Rect2 = Rect2(10, 32, 460, 228)
var max_hp: float = 28.0; var hp: float = 28.0; var is_dead: bool = false; var vulnerable_2x_timer: float = 0.0
var _flash_timer: float = 0.0; var _attack_cd: float = 0.0; var _melee_windup_timer: float = -1.0
var _sniper_charge: float = 0.0; var _sniper_aiming: bool = false; var _bomber_fuse: float = -1.0
var _knockback_vel: Vector2 = Vector2.ZERO; var _vy: float = 0.0; var _sprite: AnimatedSprite2D = null; var _flash_mat: ShaderMaterial = null
var _bob_time: float = 0.0; var _base_scale: float = 0.23; var _attack_anim_timer: float = 0.0; var _using_chibi_sheet: bool = false

func setup(p_data: EnemyData, hp_mult: float, pos: Vector2, p_proj: Node2D, p_vfx: Node2D) -> void:
	data = p_data; max_hp = p_data.max_hp * hp_mult; hp = max_hp
	global_position = pos; projectiles_parent = p_proj; vfx_parent = p_vfx
	add_to_group("enemies")
	if status == null:
		status = StatusComponent.new()
		add_child(status)
		status.burn_tick.connect(_on_dot_tick)
		status.bleed_tick.connect(_on_dot_tick)
		status.poison_tick.connect(_on_dot_tick)
	_ensure_sprite()
	queue_redraw()

func _ensure_sprite() -> void:
	if _sprite == null:
		_sprite = AnimatedSprite2D.new()
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		var sh := load("res://assets/shaders/hit_flash.gdshader") as Shader
		if sh != null:
			_flash_mat = ShaderMaterial.new(); _flash_mat.shader = sh; _sprite.material = _flash_mat
		add_child(_sprite)
	var arch_key: int = int(EnemyData.Archetype.BOSS_ARCHLICH) if (self is BossArchlich or data.id == &"archlich_malakor") else (int(EnemyData.Archetype.BOSS_WARDEN) if (self is BossWarden or data.is_boss or data.id == &"iron_warden") else int(data.archetype))
	var cspec: Array = _CHIBI_SPECS.get(arch_key, [])
	if cspec.size() == 4 and ResourceLoader.exists(String(cspec[0])):
		var is_boss_arch: bool = (arch_key == int(EnemyData.Archetype.BOSS_WARDEN) or arch_key == int(EnemyData.Archetype.BOSS_ARCHLICH))
		var walk_fps: float = 7.0 if is_boss_arch else 8.0
		var atk_fps: float = 10.0 if is_boss_arch else 11.0
		var csf := SpriteSheetBuilder.build_grid_frames(String(cspec[0]), int(cspec[1]), int(cspec[2]), {"walk": [0, 0, 4, walk_fps, true], "attack": [1, 0, 4, atk_fps, false]})
		_sprite.sprite_frames = csf; _base_scale = float(cspec[3]); _sprite.scale = Vector2(_base_scale, _base_scale); _sprite.position.y = -4.0
		_using_chibi_sheet = (csf != null)
		if csf != null: _sprite.play(&"walk")
		return
	_using_chibi_sheet = false
	var spec: Array = _SHEET_SPECS.get(arch_key, [])
	if spec.size() == 4:
		var sf := SpriteSheetBuilder.build_frames(String(spec[0]), int(spec[1]), int(spec[2]), {"walk": [0, 4, 7.0, true]})
		_sprite.sprite_frames = sf; _base_scale = float(spec[3]); _sprite.scale = Vector2(_base_scale, _base_scale)
		if sf != null: _sprite.play(&"walk")

func is_flying() -> bool:
	return self is BossArchlich or self is BossTombPriest or self is EnemyHexWeaver or self is TrainingDummy or (data != null and data.archetype == EnemyData.Archetype.BOSS_ARCHLICH)

func get_hit_radius() -> float: return maxf(data.box_size.x, data.box_size.y) * 0.5 if data != null else 8.0
func has_active_shield() -> bool: return data != null and data.has_front_shield and not status.shield_broken
func is_windup_charging() -> bool: return _melee_windup_timer >= 0.0 or _sniper_aiming or _bomber_fuse >= 0.0
func is_attack_animating() -> bool: return _attack_anim_timer > 0.0
func trigger_attack_anim(duration: float = 0.36) -> void:
	_attack_anim_timer = maxf(0.18, duration)
	if _sprite != null and _sprite.sprite_frames != null and _sprite.sprite_frames.has_animation(&"attack"):
		_sprite.play(&"attack")
		_sprite.frame = 1 if _sprite.sprite_frames.get_frame_count(&"attack") > 1 else 0
func interrupt_action() -> void: _sniper_aiming = false; _sniper_charge = 0.0; _melee_windup_timer = -1.0; _attack_anim_timer = 0.0
func _on_dot_tick(dmg: float) -> void: take_damage(dmg, true, false)
func apply_knockback(impulse: Vector2) -> void:
	if data != null and not data.is_boss: _knockback_vel = impulse

func break_shield() -> void:
	if has_active_shield():
		status.shield_broken = true
		if vfx_parent != null: BoxVfx.spawn_text(vfx_parent, global_position + Vector2(0, -18), "BREAK!", Color(1.0, 0.72, 0.3))

func _physics_process(delta: float) -> void:
	if is_dead or data == null: return
	_flash_timer = maxf(0.0, _flash_timer - delta); _attack_cd = maxf(0.0, _attack_cd - delta); vulnerable_2x_timer = maxf(0.0, vulnerable_2x_timer - delta); _attack_anim_timer = maxf(0.0, _attack_anim_timer - delta)
	if _knockback_vel.length() > 4.0:
		global_position += _knockback_vel * delta
		_knockback_vel = _knockback_vel.move_toward(Vector2.ZERO, 220.0 * delta)
		_Helper.resolve_obstacles(self)

	var player := get_tree().get_first_node_in_group("player") as PlayerEntity
	var can_act: bool = not status.is_stunned() and (not status.is_frozen() or data.is_boss)
	if not can_act: _melee_windup_timer = -1.0
	elif player != null and is_instance_valid(player):
		_tick_ai(delta, player, 0.5 if (status.is_frozen() and data.is_boss) else 1.0)
		if not status.is_rooted(): _bob_time += delta * 9.0
		if _sprite != null:
			_sprite.flip_h = (player.global_position.x < global_position.x)
			var windup: bool = is_windup_charging()
			var attacking_anim: bool = is_attack_animating()
			if _using_chibi_sheet:
				_sprite.scale = Vector2(_base_scale, _base_scale); _sprite.position.y = -4.0
			else:
				var hop: float = absf(sin(_bob_time)) if not status.is_rooted() else 0.0
				_sprite.position.y = -3.0 - hop * 2.2
				_sprite.scale = Vector2(_base_scale * 1.1, _base_scale * 0.94) if (windup or attacking_anim) else Vector2(_base_scale * (0.97 + hop * 0.06), _base_scale * (1.03 - hop * 0.06))
			if _sprite.sprite_frames != null:
				if attacking_anim and _sprite.sprite_frames.has_animation(&"attack"):
					if _sprite.animation != &"attack":
						_sprite.play(&"attack")
						_sprite.frame = 1 if _sprite.sprite_frames.get_frame_count(&"attack") > 1 else 0
				elif windup and _sprite.sprite_frames.has_animation(&"attack"):
					if _sprite.animation != &"attack": _sprite.animation = &"attack"
					_sprite.pause(); _sprite.frame = 0
				elif _sprite.sprite_frames.has_animation(&"walk") and (_sprite.animation != &"walk" or not _sprite.is_playing()):
					_sprite.play(&"walk")

	if _sprite != null:
		if status.is_frozen(): _sprite.modulate = Color(0.55, 0.92, 1.0)
		elif status.is_burning(): _sprite.modulate = Color(1.0, 0.62, 0.35)
		elif is_windup_charging() and not is_attack_animating(): _sprite.modulate = Color(1.0, 0.78, 0.52) if (int(Time.get_ticks_msec() / 90) % 2 == 0) else Color(1.0, 0.95, 0.82)
		else: _sprite.modulate = Color.WHITE
	if _flash_mat != null: _flash_mat.set_shader_parameter("flash_amount", 1.0 if _flash_timer > 0.0 else 0.0)
	var clamp_y_max: float = _SideBg.GROUND_Y - get_hit_radius()
	if not is_flying():
		var on_plat: bool = false
		var prev_foot: float = global_position.y + get_hit_radius()
		for plat in _SideBg.PLATFORMS:
			if global_position.x >= plat.position.x and global_position.x <= plat.end.x and prev_foot <= plat.position.y + 5.0 and prev_foot + maxf(0.0, _vy * delta) >= plat.position.y - 2.0 and _vy >= 0.0:
				global_position.y = plat.position.y - get_hit_radius()
				_vy = 0.0
				on_plat = true
				break
		if not on_plat:
			if global_position.y < clamp_y_max:
				_vy = minf(420.0, _vy + 680.0 * delta)
				global_position.y = minf(clamp_y_max, global_position.y + _vy * delta)
				if global_position.y >= clamp_y_max: _vy = 0.0
			else:
				_vy = 0.0
	global_position = Vector2(clampf(global_position.x, arena_bounds.position.x + 8.0, arena_bounds.end.x - 8.0), clampf(global_position.y, arena_bounds.position.y + 8.0, clamp_y_max))
	queue_redraw()

func _tick_ai(delta: float, player: PlayerEntity, speed_mult: float) -> void:
	var to_p: Vector2 = player.global_position - global_position
	var dist: float = to_p.length()
	var dir: Vector2 = to_p.normalized() if dist > 0.1 else Vector2.LEFT
	var walk_dir: Vector2 = Vector2(signf(to_p.x) if absf(to_p.x) > 1.0 else -1.0, 0.0) if not is_flying() else dir
	var can_move: bool = not status.is_rooted()
	if data.archetype == EnemyData.Archetype.SNIPER: _tick_sniper(delta, dir, dist, speed_mult, can_move); return
	if data.archetype == EnemyData.Archetype.BOMBER: _tick_bomber(delta, player, walk_dir, dist, speed_mult, can_move); return
	if _melee_windup_timer >= 0.0:
		_melee_windup_timer -= delta
		if _melee_windup_timer <= 0.0:
			_melee_windup_timer = -1.0
			if not is_dead and not status.is_stunned() and not status.is_frozen() and is_instance_valid(player):
				trigger_attack_anim(0.32)
				if global_position.distance_to(player.global_position) <= get_hit_radius() + player.hit_radius + 10.0:
					player.take_damage(data.contact_damage, self); _attack_cd = 1.0
		return
	if dist > get_hit_radius() + player.hit_radius - 2.0:
		if can_move: _Helper.move_steered(self, walk_dir, data.move_speed * speed_mult * delta)
	elif _attack_cd <= 0.0:
		_melee_windup_timer = 0.24

func _tick_sniper(delta: float, dir: Vector2, dist: float, speed_mult: float, can_move: bool) -> void:
	if _sniper_aiming:
		_sniper_charge += delta
		if _sniper_charge >= 2.0:
			_sniper_aiming = false; _sniper_charge = 0.0; _attack_cd = 2.2
			trigger_attack_anim(0.36)
			if projectiles_parent != null:
				var p := Projectile.new(); p.setup(global_position, dir, 175.0, data.contact_damage, true, Color(1.0, 0.23, 0.36), self); projectiles_parent.add_child(p)
		return
	if can_move:
		if dist > 145.0: _Helper.move_steered(self, dir, data.move_speed * speed_mult * delta)
		elif dist < 95.0: _Helper.move_steered(self, -dir, data.move_speed * speed_mult * 0.7 * delta)
	if _attack_cd <= 0.0: _sniper_aiming = true; _sniper_charge = 0.0

func _tick_bomber(delta: float, player: PlayerEntity, dir: Vector2, dist: float, speed_mult: float, can_move: bool) -> void:
	if _bomber_fuse >= 0.0:
		_bomber_fuse -= delta
		if _bomber_fuse <= 0.30 and not is_attack_animating(): trigger_attack_anim(0.32)
		if _bomber_fuse <= 0.0: _explode_bomber(player)
		return
	if can_move: _Helper.move_steered(self, dir, data.move_speed * speed_mult * delta)
	if dist <= 30.0: _bomber_fuse = 0.8

func _explode_bomber(player: PlayerEntity) -> void:
	if vfx_parent != null: BoxVfx.spawn_ring(vfx_parent, global_position, 34.0, Color(1.0, 0.45, 0.18), 0.22)
	if player != null and is_instance_valid(player) and global_position.distance_to(player.global_position) <= 34.0:
		player.take_damage(data.contact_damage, self)
	_die(false)

func take_damage(amount: float, is_skill: bool = false, is_basic: bool = true) -> void:
	if is_dead: return
	var final_dmg: float = amount
	if is_basic and has_active_shield():
		final_dmg *= 0.2
		if vfx_parent != null: BoxVfx.spawn_text(vfx_parent, global_position + Vector2(0, -14), "BLOCK", Color(0.8, 0.85, 0.95))
	if status.is_exposed() and is_basic: final_dmg *= 1.4
	if vulnerable_2x_timer > 0.0: final_dmg *= 2.0
	hp -= final_dmg; _flash_timer = 0.08
	if vfx_parent != null and (is_skill or final_dmg >= 12.0):
		BoxVfx.spawn_text(vfx_parent, global_position + Vector2(randf_range(-5, 5), -10), "%d" % int(round(final_dmg)), Color(1.0, 0.88, 0.4) if is_skill else Color(0.92, 0.92, 0.95))
	if hp <= 0.0:
		var player := get_tree().get_first_node_in_group("player") as PlayerEntity
		if data.archetype == EnemyData.Archetype.BOMBER and not status.is_frozen() and player != null and global_position.distance_to(player.global_position) <= 34.0:
			_explode_bomber(player); return
		_die(true)

func _die(give_reward: bool) -> void:
	if is_dead: return
	is_dead = true
	_Helper.handle_death_rewards(self, give_reward)
	if vfx_parent != null and data != null: BoxVfx.spawn_ring(vfx_parent, global_position, get_hit_radius() + 6.0, data.body_color, 0.16)
	enemy_died.emit(self); queue_free()

func _draw() -> void:
	if data == null: return
	var sz: Vector2 = data.box_size; var half: Vector2 = sz * 0.5
	var player := get_tree().get_first_node_in_group("player") as PlayerEntity
	if _sniper_aiming and player != null:
		var ratio: float = clampf(_sniper_charge / 2.0, 0.0, 1.0)
		draw_line(Vector2.ZERO, player.global_position - global_position, Color(1.0, 0.2, 0.35, 0.3 + ratio * 0.6), 1.0 + ratio * 1.4)
	if _melee_windup_timer >= 0.0: draw_arc(Vector2.ZERO, get_hit_radius() + 4.0, 0.0, TAU, 18, Color(1.0, 0.42, 0.2, 0.85), 1.5)
	if _bomber_fuse >= 0.0: draw_arc(Vector2.ZERO, 34.0, 0.0, TAU, 24, Color(1.0, 0.4, 0.15, 0.75), 1.5)
	draw_circle(Vector2(0, half.y), half.x * 0.75, Color(0, 0, 0, 0.32))
	if _sprite == null or _sprite.sprite_frames == null:
		var col := Color.WHITE if _flash_timer > 0.0 else (Color(0.45, 0.88, 1.0) if status.is_frozen() else data.body_color)
		draw_rect(Rect2(-half - Vector2.ONE, sz + Vector2(2, 2)), Color(0.06, 0.05, 0.09, 1.0)); draw_rect(Rect2(-half, sz), col)
	if has_active_shield(): draw_rect(Rect2(Vector2(-half.x, half.y - 3.0), Vector2(sz.x, 4.0)), Color(1.0, 0.82, 0.35))
	if status.is_burning(): draw_rect(Rect2(-half - Vector2(2, 2), sz + Vector2(4, 4)), Color(1.0, 0.45, 0.15, 0.85), false, 1.2)
	if status.is_bleeding(): draw_rect(Rect2(-half - Vector2(3, 3), sz + Vector2(6, 6)), Color(0.95, 0.18, 0.28, 0.75), false, 1.0)
	if status.is_poisoned(): draw_circle(Vector2(half.x, -half.y), 2.5, Color(0.35, 0.92, 0.42))
	if status.is_rooted(): draw_rect(Rect2(Vector2(-half.x, half.y - 2.0), Vector2(sz.x, 3.0)), Color(0.35, 0.78, 0.28, 0.9))
	if status.is_exposed(): draw_rect(Rect2(Vector2(-2, -half.y - 9), Vector2(4, 4)), Color(1.0, 0.88, 0.3))
	var hp_ratio: float = clampf(hp / maxf(1.0, max_hp), 0.0, 1.0)
	draw_rect(Rect2(Vector2(-half.x, -half.y - 5.0), Vector2(sz.x, 2.5)), Color(0.1, 0.08, 0.14))
	draw_rect(Rect2(Vector2(-half.x, -half.y - 5.0), Vector2(sz.x * hp_ratio, 2.5)), Color(0.95, 0.3, 0.38))
