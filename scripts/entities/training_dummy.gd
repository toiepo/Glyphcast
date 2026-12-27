class_name TrainingDummy
extends EnemyBase

signal damage_taken(amount: float)

const DUMMY_MAX_HP: float = 50000.0
const SHIELD_REGEN_SEC: float = 4.0

var shield_regen_timer: float = 0.0
var is_shielded_dummy: bool = false
var dummy_label: String = "Bù Nhìn"


func setup_dummy(p_data: EnemyData, pos: Vector2, p_proj: Node2D, p_vfx: Node2D, shielded: bool, p_label: String) -> void:
	setup(p_data, 500.0, pos, p_proj, p_vfx)
	is_shielded_dummy = shielded
	dummy_label = p_label
	max_hp = DUMMY_MAX_HP
	hp = max_hp
	shield_regen_timer = 0.0
	queue_redraw()


func _tick_ai(delta: float, _player: PlayerEntity, _speed_mult: float) -> void:
	if is_shielded_dummy and status != null and status.shield_broken:
		shield_regen_timer += delta
		if shield_regen_timer >= SHIELD_REGEN_SEC:
			status.shield_broken = false
			shield_regen_timer = 0.0
			if vfx_parent != null:
				BoxVfx.spawn_text(vfx_parent, global_position + Vector2(0, -20), "KHIÊN HỒI!", Color(1.0, 0.84, 0.36))


func apply_knockback(_impulse: Vector2) -> void:
	_knockback_vel = Vector2.ZERO


func take_damage(amount: float, is_skill: bool = false, is_basic: bool = true) -> void:
	if is_dead:
		return
	var final_dmg: float = amount
	if is_basic and has_active_shield():
		final_dmg *= 0.2
		if vfx_parent != null:
			BoxVfx.spawn_text(vfx_parent, global_position + Vector2(0, -14), "BLOCK", Color(0.8, 0.85, 0.95))
	if status != null and status.is_exposed() and is_basic:
		final_dmg *= 1.4
	if vulnerable_2x_timer > 0.0:
		final_dmg *= 2.0

	hp -= final_dmg
	_flash_timer = 0.08
	damage_taken.emit(final_dmg)
	if vfx_parent != null and (is_skill or final_dmg >= 1.0):
		BoxVfx.spawn_text(
			vfx_parent,
			global_position + Vector2(randf_range(-5, 5), -10),
			"%d" % int(round(final_dmg)),
			Color(1.0, 0.88, 0.4) if is_skill else Color(0.92, 0.92, 0.95)
		)
	if hp <= 0.0:
		hp = max_hp


func _die(_give_reward: bool) -> void:
	hp = max_hp
	is_dead = false


func fire_parry_orb(target_pos: Vector2) -> void:
	if projectiles_parent == null:
		return
	var to_t: Vector2 = target_pos - global_position
	var dir: Vector2 = to_t.normalized() if to_t.length() > 1.0 else Vector2.LEFT
	trigger_attack_anim(0.32)
	var orb := Projectile.new()
	orb.setup(global_position, dir, 95.0, 12.0, true, Color(1.0, 0.26, 0.38), self)
	projectiles_parent.add_child(orb)
	if vfx_parent != null:
		BoxVfx.spawn_text(vfx_parent, global_position + Vector2(0, -22), "PARRY!", Color(1.0, 0.45, 0.45))


func _draw() -> void:
	super._draw()
	if data == null:
		return
	var font: Font = ThemeDB.fallback_font
	var half_h: float = data.box_size.y * 0.5
	var pos := Vector2(-34.0, -half_h - 8.5)
	canvas_label(font, pos, dummy_label)


func canvas_label(font: Font, pos: Vector2, txt: String) -> void:
	draw_string_outline(font, pos, txt, HORIZONTAL_ALIGNMENT_CENTER, 68.0, 7, 2, Color(0.03, 0.02, 0.06, 1.0))
	draw_string(font, pos, txt, HORIZONTAL_ALIGNMENT_CENTER, 68.0, 7, Color(1.0, 0.94, 0.72))
