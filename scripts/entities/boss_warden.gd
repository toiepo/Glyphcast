class_name BossWarden
extends EnemyBase

const _BossHelper := preload("res://scripts/entities/enemy_combat_helper.gd")
const SLAM_RADIUS: float = 46.0

var _slam_cd: float = 3.2
var _slam_active: bool = false
var _slam_timer: float = 0.0
var _slam_pos: Vector2 = Vector2.ZERO
var _enraged: bool = false


func setup(p_data: EnemyData, hp_mult: float, pos: Vector2, p_proj: Node2D, p_vfx: Node2D) -> void:
	super.setup(p_data, hp_mult, pos, p_proj, p_vfx)
	if _sprite != null and _using_chibi_sheet:
		_base_scale = 0.56
		_sprite.scale = Vector2(_base_scale, _base_scale)
		_sprite.position.y = -24.0
	EventBus.boss_hp_changed.emit(p_data.display_name, hp, max_hp, true)


func interrupt_action() -> void:
	super.interrupt_action()
	_slam_active = false
	_slam_timer = 0.0


func is_windup_charging() -> bool:
	return _slam_active or super.is_windup_charging()


func _get_slam_windup() -> float:
	return 1.3 if _enraged else 1.8


func _tick_ai(delta: float, player: PlayerEntity, speed_mult: float) -> void:
	if not _enraged and hp <= max_hp * 0.5:
		_enraged = true
		vulnerable_2x_timer = 0.0
		var line: Dictionary = StoryData.get_warden_enrage()
		EventBus.story_line_requested.emit(line["speaker"], line["text"], line["color"], bool(line["pause"]))
		if vfx_parent != null:
			BoxVfx.spawn_text(vfx_parent, global_position + Vector2(0, -24), "CUỒNG NỘ!", Color(1.0, 0.3, 0.4), 9)
			BoxVfx.spawn_ring(vfx_parent, global_position, 56.0, Color(1.0, 0.25, 0.38), 0.35)

	if _slam_active:
		_slam_timer += delta
		if _slam_timer >= _get_slam_windup():
			_execute_slam(player)
		return

	if _melee_windup_timer >= 0.0:
		_melee_windup_timer -= delta
		if _melee_windup_timer <= 0.0:
			_melee_windup_timer = -1.0
			if not is_dead and not status.is_stunned() and is_instance_valid(player):
				trigger_attack_anim(0.34)
				if global_position.distance_to(player.global_position) <= get_hit_radius() + player.hit_radius + 10.0:
					player.take_damage(data.contact_damage * 0.7, self)
					_attack_cd = 1.0 if _enraged else 1.2
		return

	_slam_cd -= delta
	if _slam_cd <= 0.0:
		_slam_active = true
		_slam_timer = 0.0
		_slam_pos = Vector2(player.global_position.x, _SideBg.GROUND_Y - 8.0)
		_slam_cd = 3.1 if _enraged else 4.6
		return

	var to_p: Vector2 = player.global_position - global_position
	var dist: float = to_p.length()
	var spd: float = data.move_speed * (1.28 if _enraged else 1.0) * speed_mult
	if dist > get_hit_radius() + player.hit_radius + 4.0:
		if not status.is_rooted():
			var horiz_dir := Vector2(signf(to_p.x) if absf(to_p.x) > 1.0 else -1.0, 0.0)
			_BossHelper.move_steered(self, horiz_dir, spd * delta)
	elif _attack_cd <= 0.0:
		_melee_windup_timer = 0.24


func _execute_slam(player: PlayerEntity) -> void:
	_slam_active = false
	_slam_timer = 0.0
	trigger_attack_anim(0.42)
	if vfx_parent != null:
		BoxVfx.spawn_light_pillar(vfx_parent, _slam_pos.x, _SideBg.GROUND_Y, 44.0, Color(1.0, 0.32, 0.24), 0.50)
		BoxVfx.spawn_shockwave_vfx(vfx_parent, Vector2(_slam_pos.x, _SideBg.GROUND_Y), Color(1.0, 0.42, 0.24), 0.32)
	# Launch 2 jumpable ground shockwave projectiles left & right!
	if projectiles_parent != null:
		for sx in [-1.0, 1.0]:
			var wave := Projectile.new()
			wave.setup(Vector2(_slam_pos.x, _SideBg.GROUND_Y - 10.0), Vector2(sx, 0.0), 145.0, data.contact_damage * 0.7, true, Color(1.0, 0.36, 0.22), self)
			projectiles_parent.add_child(wave)
	if player != null and is_instance_valid(player):
		if player.global_position.distance_to(_slam_pos) <= SLAM_RADIUS:
			if player.is_parrying():
				player.on_successful_parry(self, 45.0)
				status.apply_stun(2.0)
				if vfx_parent != null:
					BoxVfx.spawn_text(vfx_parent, global_position + Vector2(0, -24), "CHOÁNG!", Color(1.0, 0.85, 0.28))
			else:
				player.take_damage(data.contact_damage, self)


func take_damage(amount: float, is_skill: bool = false, is_basic: bool = true) -> void:
	super.take_damage(amount, is_skill, is_basic)
	if is_dead:
		EventBus.boss_hp_changed.emit("", 0.0, max_hp, false)
	else:
		EventBus.boss_hp_changed.emit(data.display_name, hp, max_hp, true)


func _draw() -> void:
	if _slam_active:
		var local_pos: Vector2 = _slam_pos - global_position
		var p: float = clampf(_slam_timer / _get_slam_windup(), 0.0, 1.0)
		draw_circle(local_pos, SLAM_RADIUS * p, Color(1.0, 0.18, 0.32, 0.28))
		draw_arc(local_pos, SLAM_RADIUS, 0.0, TAU, 32, Color(1.0, 0.22, 0.38, 0.9), 2.0)
		var f := ThemeDB.fallback_font
		draw_rect(Rect2(Vector2(-6, -36), Vector2(12, 12)), Color(0.18, 0.04, 0.06, 0.95))
		draw_rect(Rect2(Vector2(-6, -36), Vector2(12, 12)), Color(1.0, 0.86, 0.28), false, 1.2)
		draw_string(f, Vector2(-6, -26), "!", HORIZONTAL_ALIGNMENT_CENTER, 12, 10, Color(1.0, 0.92, 0.3))
	super._draw()
	if _enraged:
		draw_rect(Rect2(Vector2(-18, -18), Vector2(36, 36)), Color(1.0, 0.25, 0.38, 0.85), false, 1.8)
	if status != null and status.is_stunned():
		draw_rect(Rect2(Vector2(-6, -26), Vector2(12, 4)), Color(1.0, 0.9, 0.35))
