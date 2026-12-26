class_name EnemyHexWeaver
extends EnemyBase

const _HexHelper := preload("res://scripts/entities/enemy_combat_helper.gd")
const BUFF_INTERVAL: float = 4.2
const BUFF_WINDUP: float = 1.4

var _buff_cd: float = 2.6
var _buffing: bool = false
var _buff_timer: float = 0.0


func interrupt_action() -> void:
	super.interrupt_action()
	_buffing = false
	_buff_timer = 0.0


func is_windup_charging() -> bool:
	return _buffing or super.is_windup_charging()


func _tick_ai(delta: float, player: PlayerEntity, speed_mult: float) -> void:
	if _buffing:
		_buff_timer += delta
		if _buff_timer >= BUFF_WINDUP:
			_buffing = false
			_buff_timer = 0.0
			_buff_cd = BUFF_INTERVAL
			_cast_ally_buff()
		return

	_buff_cd -= delta
	if _buff_cd <= 0.0:
		_buffing = true
		_buff_timer = 0.0
		return

	if not status.is_rooted():
		var to_p: Vector2 = player.global_position - global_position
		var dist: float = to_p.length()
		var dir: Vector2 = to_p.normalized() if dist > 0.1 else Vector2.DOWN
		if dist > 165.0:
			_HexHelper.move_steered(self, dir, data.move_speed * speed_mult * delta)
		elif dist < 115.0:
			_HexHelper.move_steered(self, -dir, data.move_speed * 0.65 * speed_mult * delta)


func _cast_ally_buff() -> void:
	trigger_attack_anim(0.38)
	if vfx_parent != null:
		BoxVfx.spawn_ring(vfx_parent, global_position, 82.0, Color(0.82, 0.36, 1.0), 0.28)
		BoxVfx.spawn_text(vfx_parent, global_position + Vector2(0, -18), "BUFF!", Color(0.88, 0.45, 1.0))
	var healed: int = 0
	for n in get_tree().get_nodes_in_group("enemies"):
		var e := n as EnemyBase
		if e == null or e == self or not is_instance_valid(e) or e.is_dead:
			continue
		if global_position.distance_to(e.global_position) <= 130.0:
			e.hp = minf(e.max_hp, e.hp + 20.0)
			if vfx_parent != null:
				BoxVfx.spawn_bolt(vfx_parent, global_position, e.global_position, Color(0.82, 0.36, 1.0), 0.22)
			healed += 1
			if healed >= 3:
				break


func _draw() -> void:
	if _buffing:
		var p: float = clampf(_buff_timer / BUFF_WINDUP, 0.0, 1.0)
		draw_arc(Vector2.ZERO, 14.0 + 8.0 * p, 0.0, TAU, 20, Color(0.85, 0.35, 1.0, 0.8), 1.6)
	super._draw()
