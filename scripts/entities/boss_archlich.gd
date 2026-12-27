class_name BossArchlich
extends EnemyBase

const _BossHelper := preload("res://scripts/entities/enemy_combat_helper.gd")

enum Phase { P1_FAN, P2_ICE_SHIELD, P3_TEMPEST }

var _phase: Phase = Phase.P1_FAN
var _orb_cd: float = 2.6
var _nova_cd: float = 3.8
var _ice_shield_hp: float = 0.0
var _p2_done: bool = false
var _p3_done: bool = false


func setup(p_data: EnemyData, hp_mult: float, pos: Vector2, p_proj: Node2D, p_vfx: Node2D) -> void:
	super.setup(p_data, hp_mult, pos, p_proj, p_vfx)
	if _sprite != null and _using_chibi_sheet:
		_base_scale = 0.58
		_sprite.scale = Vector2(_base_scale, _base_scale)
		_sprite.position.y = -18.0
	EventBus.boss_hp_changed.emit(p_data.display_name, hp, max_hp, true)


func _tick_ai(delta: float, player: PlayerEntity, speed_mult: float) -> void:
	if not _p2_done and hp <= max_hp * 0.65:
		_p2_done = true
		_phase = Phase.P2_ICE_SHIELD
		_ice_shield_hp = 200.0
		var line: Dictionary = StoryData.get_archlich_phase_line(2, GameState.get_selected_hero().id)
		EventBus.story_line_requested.emit(line["speaker"], line["text"], line["color"], false)
		if vfx_parent != null:
			BoxVfx.spawn_ring(vfx_parent, global_position, 56.0, Color(0.45, 0.9, 1.0), 0.32)
			BoxVfx.spawn_text(vfx_parent, global_position + Vector2(0, -30), "GIÁP BĂNG!", Color(0.45, 0.94, 1.0), 9)

	if not _p3_done and hp <= max_hp * 0.32:
		_p3_done = true
		_phase = Phase.P3_TEMPEST
		var line3: Dictionary = StoryData.get_archlich_phase_line(3, GameState.get_selected_hero().id)
		EventBus.story_line_requested.emit(line3["speaker"], line3["text"], line3["color"], false)
		if vfx_parent != null:
			BoxVfx.spawn_ring(vfx_parent, global_position, 72.0, Color(1.0, 0.3, 0.45), 0.35)
			BoxVfx.spawn_text(vfx_parent, global_position + Vector2(0, -30), "CUỒNG NỘ!", Color(1.0, 0.35, 0.45), 9)

	# Lơ lửng uy nghi phía trên bên phải màn hình dưới mặt trăng vỡ
	if not status.is_rooted():
		var target_pos := Vector2(368.0 + sin(Time.get_ticks_msec() * 0.001) * 44.0, 108.0 + cos(Time.get_ticks_msec() * 0.0015) * 14.0)
		var to_t: Vector2 = target_pos - global_position
		if to_t.length() > 4.0:
			_BossHelper.move_steered(self, to_t.normalized(), data.move_speed * speed_mult * delta)

	_orb_cd -= delta
	if _orb_cd <= 0.0:
		_fire_dark_fan(player)
		_orb_cd = 1.9 if _phase == Phase.P3_TEMPEST else 2.7

	if _phase == Phase.P3_TEMPEST:
		_nova_cd -= delta
		if _nova_cd <= 0.0:
			_nova_cd = 3.5
			_fire_ring_burst()


func _fire_dark_fan(player: PlayerEntity) -> void:
	trigger_attack_anim(0.42)
	if projectiles_parent == null:
		return
	var base_dir: Vector2 = (player.global_position - global_position).normalized()
	var count: int = 5 if _phase == Phase.P3_TEMPEST else 3
	var spread: float = 0.24
	for i in range(count):
		var ang: float = (float(i) - float(count - 1) * 0.5) * spread
		var p := Projectile.new()
		p.setup(global_position, base_dir.rotated(ang), 145.0, 20.0, true, Color(0.85, 0.32, 1.0), self)
		projectiles_parent.add_child(p)


func _fire_ring_burst() -> void:
	trigger_attack_anim(0.42)
	var player := get_tree().get_first_node_in_group("player") as Node2D if is_inside_tree() else null
	if vfx_parent != null and player != null and is_instance_valid(player):
		BoxVfx.spawn_light_pillar(vfx_parent, player.global_position.x, _SideBg.GROUND_Y, 36.0, Color(0.68, 0.36, 1.0), 0.55)
	if projectiles_parent == null:
		return
	for i in range(8):
		var a: float = TAU * (float(i) / 8.0)
		var p := Projectile.new()
		p.setup(global_position, Vector2(cos(a), sin(a)), 118.0, 18.0, true, Color(1.0, 0.28, 0.45), self)
		projectiles_parent.add_child(p)


func break_shield() -> void:
	if _ice_shield_hp > 0.0:
		_ice_shield_hp = 0.0
		if vfx_parent != null:
			BoxVfx.spawn_text(vfx_parent, global_position + Vector2(0, -28), "VỠ GIÁP BĂNG!", Color(0.45, 0.96, 1.0), 9)


func take_damage(amount: float, is_skill: bool = false, is_basic: bool = true) -> void:
	var dmg: float = amount
	if _ice_shield_hp > 0.0:
		if is_basic:
			dmg *= 0.3
		_ice_shield_hp = maxf(0.0, _ice_shield_hp - dmg)
		if vfx_parent != null and _ice_shield_hp == 0.0:
			BoxVfx.spawn_text(vfx_parent, global_position + Vector2(0, -28), "VỠ GIÁP BĂNG!", Color(0.45, 0.96, 1.0), 9)
		if is_basic:
			return
	super.take_damage(dmg, is_skill, is_basic)
	if is_dead:
		EventBus.boss_hp_changed.emit("", 0.0, max_hp, false)
	else:
		EventBus.boss_hp_changed.emit(data.display_name, hp, max_hp, true)


func _draw() -> void:
	super._draw()
	if _ice_shield_hp > 0.0:
		draw_arc(Vector2.ZERO, 28.0, 0.0, TAU, 28, Color(0.45, 0.94, 1.0, 0.9), 2.5)
	elif _phase == Phase.P3_TEMPEST:
		draw_arc(Vector2.ZERO, 26.0, 0.0, TAU, 28, Color(1.0, 0.25, 0.42, 0.85), 2.0)
