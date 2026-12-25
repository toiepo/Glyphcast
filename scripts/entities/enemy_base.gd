class_name EnemyBase
extends CharacterBody2D

signal enemy_died(enemy: EnemyBase)

var data: EnemyData = null
var status: StatusComponent = null
var projectiles_parent: Node2D = null
var vfx_parent: Node2D = null
var arena_bounds: Rect2 = Rect2(10, 32, 460, 228)

var max_hp: float = 28.0
var hp: float = 28.0
var is_dead: bool = false
var vulnerable_2x_timer: float = 0.0

var _flash_timer: float = 0.0
var _attack_cd: float = 0.0
var _sniper_charge: float = 0.0
var _sniper_aiming: bool = false
var _bomber_fuse: float = -1.0
var _knockback_vel: Vector2 = Vector2.ZERO
var _sprite: AnimatedSprite2D = null
var _flash_mat: ShaderMaterial = null
var _bob_time: float = 0.0


func setup(p_data: EnemyData, hp_mult: float, pos: Vector2, p_proj: Node2D, p_vfx: Node2D) -> void:
	data = p_data
	max_hp = p_data.max_hp * hp_mult
	hp = max_hp
	global_position = pos
	projectiles_parent = p_proj
	vfx_parent = p_vfx
	add_to_group("enemies")
	if status == null:
		status = StatusComponent.new()
		add_child(status)
		status.burn_tick.connect(_on_burn_tick)
	_ensure_sprite()
	queue_redraw()


func _ensure_sprite() -> void:
	if _sprite == null:
		_sprite = AnimatedSprite2D.new()
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var sh := load("res://assets/shaders/hit_flash.gdshader") as Shader
		if sh != null:
			_flash_mat = ShaderMaterial.new()
			_flash_mat.shader = sh
			_sprite.material = _flash_mat
		add_child(_sprite)
	var spec: Array = _get_sheet_spec()
	if spec.size() == 4:
		var sf := SpriteSheetBuilder.build_frames(String(spec[0]), int(spec[1]), int(spec[2]), {"walk": [0, 4, 7.0, true]})
		_sprite.sprite_frames = sf
		_sprite.scale = Vector2(float(spec[3]), float(spec[3]))
		if sf != null:
			_sprite.play(&"walk")


func _get_sheet_spec() -> Array:
	match data.archetype:
		EnemyData.Archetype.SWARMER: return ["res://assets/sprites/sheets/enemy_goblin_sheet.png", 24, 24, 0.8]
		EnemyData.Archetype.SHIELDER: return ["res://assets/sprites/sheets/enemy_shielder_sheet.png", 28, 32, 0.8]
		EnemyData.Archetype.SNIPER: return ["res://assets/sprites/sheets/enemy_sniper_sheet.png", 24, 24, 0.8]
		EnemyData.Archetype.BOMBER: return ["res://assets/sprites/sheets/enemy_bomber_sheet.png", 24, 24, 0.8]
		EnemyData.Archetype.HEX_WEAVER: return ["res://assets/sprites/sheets/enemy_hex_weaver_sheet.png", 28, 32, 0.82]
		EnemyData.Archetype.BOSS_WARDEN: return ["res://assets/sprites/sheets/boss_iron_warden_sheet.png", 48, 48, 0.88]
		EnemyData.Archetype.BOSS_ARCHLICH: return ["res://assets/sprites/sheets/boss_archlich_sheet.png", 48, 64, 0.86]
		_: return []


func get_hit_radius() -> float:
	if data == null:
		return 8.0
	return maxf(data.box_size.x, data.box_size.y) * 0.5


func has_active_shield() -> bool:
	return data != null and data.has_front_shield and not status.shield_broken


func break_shield() -> void:
	if has_active_shield():
		status.shield_broken = true
		if vfx_parent != null:
			BoxVfx.spawn_text(vfx_parent, global_position + Vector2(0, -18), "BREAK!", Color(1.0, 0.72, 0.3))


func interrupt_action() -> void:
	_sniper_aiming = false
	_sniper_charge = 0.0


func apply_knockback(impulse: Vector2) -> void:
	if data != null and data.is_boss:
		return
	_knockback_vel = impulse


func _on_burn_tick(dmg: float) -> void:
	take_damage(dmg, true, false)


func _physics_process(delta: float) -> void:
	if is_dead or data == null:
		return
	_flash_timer = maxf(0.0, _flash_timer - delta)
	_attack_cd = maxf(0.0, _attack_cd - delta)
	vulnerable_2x_timer = maxf(0.0, vulnerable_2x_timer - delta)

	if _knockback_vel.length() > 4.0:
		global_position += _knockback_vel * delta
		_knockback_vel = _knockback_vel.move_toward(Vector2.ZERO, 220.0 * delta)

	var player := get_tree().get_first_node_in_group("player") as PlayerEntity
	if player != null and is_instance_valid(player) and not status.is_stunned():
		if not status.is_frozen() or data.is_boss:
			var speed_mult: float = 0.5 if (status.is_frozen() and data.is_boss) else 1.0
			_tick_ai(delta, player, speed_mult)
			_bob_time += delta * 9.0
			if _sprite != null:
				_sprite.flip_h = (player.global_position.x < global_position.x)
				_sprite.position.y = -absf(sin(_bob_time)) * 1.4
	if _sprite != null:
		if status.is_frozen():
			_sprite.modulate = Color(0.55, 0.92, 1.0)
		elif status.is_burning():
			_sprite.modulate = Color(1.0, 0.62, 0.35)
		elif _bomber_fuse >= 0.0 and int(_bomber_fuse * 14.0) % 2 == 0:
			_sprite.modulate = Color(1.0, 0.65, 0.25)
		else:
			_sprite.modulate = Color.WHITE
	if _flash_mat != null:
		_flash_mat.set_shader_parameter("flash_amount", 1.0 if _flash_timer > 0.0 else 0.0)

	global_position.x = clampf(global_position.x, arena_bounds.position.x + 8.0, arena_bounds.end.x - 8.0)
	global_position.y = clampf(global_position.y, arena_bounds.position.y + 8.0, arena_bounds.end.y - 8.0)
	queue_redraw()


func _tick_ai(delta: float, player: PlayerEntity, speed_mult: float) -> void:
	var to_p: Vector2 = player.global_position - global_position
	var dist: float = to_p.length()
	var dir: Vector2 = to_p.normalized() if dist > 0.1 else Vector2.DOWN

	match data.archetype:
		EnemyData.Archetype.SNIPER:
			_tick_sniper(delta, player, dir, dist, speed_mult)
		EnemyData.Archetype.BOMBER:
			_tick_bomber(delta, player, dir, dist, speed_mult)
		_:
			if dist > get_hit_radius() + player.hit_radius - 2.0:
				global_position += dir * data.move_speed * speed_mult * delta
			elif _attack_cd <= 0.0:
				player.take_damage(data.contact_damage, self)
				_attack_cd = 1.0


func _tick_sniper(delta: float, player: PlayerEntity, dir: Vector2, dist: float, speed_mult: float) -> void:
	if _sniper_aiming:
		_sniper_charge += delta
		if _sniper_charge >= 2.0:
			_sniper_aiming = false
			_sniper_charge = 0.0
			_attack_cd = 2.2
			if projectiles_parent != null:
				var p := Projectile.new()
				p.setup(global_position, dir, 175.0, data.contact_damage, true, Color(1.0, 0.23, 0.36), self)
				projectiles_parent.add_child(p)
		return
	if dist > 145.0:
		global_position += dir * data.move_speed * speed_mult * delta
	elif dist < 95.0:
		global_position -= dir * data.move_speed * speed_mult * 0.7 * delta
	if _attack_cd <= 0.0:
		_sniper_aiming = true
		_sniper_charge = 0.0


func _tick_bomber(delta: float, player: PlayerEntity, dir: Vector2, dist: float, speed_mult: float) -> void:
	if _bomber_fuse >= 0.0:
		_bomber_fuse -= delta
		if _bomber_fuse <= 0.0:
			_explode_bomber(player)
		return
	global_position += dir * data.move_speed * speed_mult * delta
	if dist <= 30.0:
		_bomber_fuse = 0.8


func _explode_bomber(player: PlayerEntity) -> void:
	if vfx_parent != null:
		BoxVfx.spawn_ring(vfx_parent, global_position, 34.0, Color(1.0, 0.45, 0.18), 0.22)
	if player != null and is_instance_valid(player):
		if global_position.distance_to(player.global_position) <= 34.0:
			player.take_damage(data.contact_damage, self)
	_die(false)


func take_damage(amount: float, is_skill: bool = false, is_basic: bool = true) -> void:
	if is_dead:
		return
	var final_dmg: float = amount
	if is_basic and has_active_shield():
		final_dmg *= 0.2
		if vfx_parent != null:
			BoxVfx.spawn_text(vfx_parent, global_position + Vector2(0, -14), "BLOCK", Color(0.8, 0.85, 0.95))
	if status.is_exposed() and is_basic:
		final_dmg *= 1.4
	if vulnerable_2x_timer > 0.0:
		final_dmg *= 2.0

	hp -= final_dmg
	_flash_timer = 0.08
	if vfx_parent != null and (is_skill or final_dmg >= 12.0):
		var c := Color(1.0, 0.88, 0.4) if is_skill else Color(0.92, 0.92, 0.95)
		BoxVfx.spawn_text(vfx_parent, global_position + Vector2(randf_range(-5, 5), -10), "%d" % int(round(final_dmg)), c)
	if hp <= 0.0:
		var player := get_tree().get_first_node_in_group("player") as PlayerEntity
		if data.archetype == EnemyData.Archetype.BOMBER and not status.is_frozen() and player != null:
			if global_position.distance_to(player.global_position) <= 34.0:
				_explode_bomber(player)
				return
		_die(true)


func _die(give_reward: bool) -> void:
	if is_dead:
		return
	is_dead = true
	if give_reward and data != null:
		GameState.register_kill()
		if vfx_parent != null:
			var gold_orb := PickupOrb.new()
			vfx_parent.add_child(gold_orb)
			gold_orb.setup(PickupOrb.Kind.GOLD, global_position, float(data.gold_reward), vfx_parent)
			if data.is_boss or randf() < 0.15:
				var heal_orb := PickupOrb.new()
				vfx_parent.add_child(heal_orb)
				heal_orb.setup(PickupOrb.Kind.HEAL, global_position, 0.18 if data.is_boss else 0.12, vfx_parent)
		else:
			GameState.add_gold(data.gold_reward)
	if vfx_parent != null and data != null:
		BoxVfx.spawn_ring(vfx_parent, global_position, get_hit_radius() + 6.0, data.body_color, 0.16)
	enemy_died.emit(self)
	queue_free()


func _draw() -> void:
	if data == null:
		return
	var sz: Vector2 = data.box_size
	var half: Vector2 = sz * 0.5
	var player := get_tree().get_first_node_in_group("player") as PlayerEntity
	if _sniper_aiming and player != null:
		var ratio: float = clampf(_sniper_charge / 2.0, 0.0, 1.0)
		draw_line(Vector2.ZERO, player.global_position - global_position, Color(1.0, 0.2, 0.35, 0.3 + ratio * 0.6), 1.0 + ratio * 1.4)
	if _bomber_fuse >= 0.0:
		draw_arc(Vector2.ZERO, 34.0, 0.0, TAU, 24, Color(1.0, 0.4, 0.15, 0.75), 1.5)
	draw_circle(Vector2(0, half.y), half.x * 0.75, Color(0, 0, 0, 0.32))
	if _sprite == null or _sprite.sprite_frames == null:
		var col := Color.WHITE if _flash_timer > 0.0 else (Color(0.45, 0.88, 1.0) if status.is_frozen() else data.body_color)
		if _bomber_fuse >= 0.0 and int(_bomber_fuse * 14.0) % 2 == 0:
			col = Color(1.0, 0.55, 0.15)
		draw_rect(Rect2(-half - Vector2.ONE, sz + Vector2(2, 2)), Color(0.06, 0.05, 0.09, 1.0))
		draw_rect(Rect2(-half, sz), col)
	if has_active_shield():
		draw_rect(Rect2(Vector2(-half.x, half.y - 3.0), Vector2(sz.x, 4.0)), Color(1.0, 0.82, 0.35))
	if status.is_burning():
		draw_rect(Rect2(-half - Vector2(2, 2), sz + Vector2(4, 4)), Color(1.0, 0.45, 0.15, 0.85), false, 1.2)
	if status.is_exposed():
		draw_rect(Rect2(Vector2(-2, -half.y - 9), Vector2(4, 4)), Color(1.0, 0.88, 0.3))
	var hp_ratio: float = clampf(hp / maxf(1.0, max_hp), 0.0, 1.0)
	draw_rect(Rect2(Vector2(-half.x, -half.y - 5.0), Vector2(sz.x, 2.5)), Color(0.1, 0.08, 0.14))
	draw_rect(Rect2(Vector2(-half.x, -half.y - 5.0), Vector2(sz.x * hp_ratio, 2.5)), Color(0.95, 0.3, 0.38))
