class_name PickupOrb
extends Node2D

enum Kind { GOLD, HEAL }

const MAGNET_RADIUS: float = 72.0
const COLLECT_RADIUS: float = 13.0

var kind: Kind = Kind.GOLD
var value: float = 4.0
var vfx_parent: Node2D = null
var _vel: Vector2 = Vector2.ZERO
var _age: float = 0.0
var _collected: bool = false


func setup(p_kind: Kind, p_pos: Vector2, p_value: float, p_vfx: Node2D = null) -> void:
	kind = p_kind
	value = p_value
	vfx_parent = p_vfx
	global_position = p_pos
	var ang: float = randf_range(0.0, TAU)
	_vel = Vector2(cos(ang), sin(ang)) * randf_range(38.0, 62.0)
	add_to_group("pickups")
	z_index = 4


func _process(delta: float) -> void:
	if _collected:
		return
	_age += delta
	if _age < 0.22:
		global_position += _vel * delta
		_vel = _vel.move_toward(Vector2.ZERO, 200.0 * delta)
	else:
		var player := get_tree().get_first_node_in_group("player") as PlayerEntity
		if player != null and is_instance_valid(player):
			var d: float = global_position.distance_to(player.global_position)
			if d <= COLLECT_RADIUS:
				collect(player)
				return
			if d <= MAGNET_RADIUS:
				var dir: Vector2 = (player.global_position - global_position).normalized()
				var pull_spd: float = 135.0 + (MAGNET_RADIUS - d) * 2.2
				global_position += dir * pull_spd * delta
	if _age >= 16.0:
		queue_free()
		return
	queue_redraw()


func collect(player: PlayerEntity) -> void:
	if _collected:
		return
	_collected = true
	var cc := get_tree().root.find_child("CombatController", true, false) as CombatController
	if kind == Kind.GOLD:
		var gain: int = int(round(value))
		if GameState.kill_combo >= 10:
			gain = int(ceil(float(gain) * 1.1))
		GameState.add_gold(gain)
		if vfx_parent != null:
			BoxVfx.spawn_text(vfx_parent, global_position + Vector2(0, -10), "+%dV" % gain, Color(1.0, 0.88, 0.3), 7)
		if cc != null and cc.sfx != null:
			cc.sfx.play("coin", randf_range(0.95, 1.15))
	else:
		if player != null and is_instance_valid(player):
			var heal_amt: float = player.max_hp * value
			player.heal(heal_amt)
		if cc != null and cc.sfx != null:
			cc.sfx.play("heal", 1.0)
	queue_free()


func _draw() -> void:
	var bob: float = sin(_age * 7.0) * 1.6
	var p := Vector2(0, bob)
	if kind == Kind.GOLD:
		draw_circle(p, 5.5, Color(1.0, 0.84, 0.25, 0.28))
		draw_rect(Rect2(p - Vector2(3, 3), Vector2(6, 6)), Color(0.12, 0.08, 0.02, 1.0))
		draw_rect(Rect2(p - Vector2(2, 2), Vector2(4, 4)), Color(1.0, 0.86, 0.28, 1.0))
		draw_rect(Rect2(p - Vector2(1, 1), Vector2(2, 2)), Color(1.0, 0.98, 0.78, 1.0))
	else:
		draw_circle(p, 6.5, Color(0.35, 1.0, 0.62, 0.28))
		draw_rect(Rect2(p - Vector2(3.5, 3.5), Vector2(7, 7)), Color(0.06, 0.16, 0.1, 1.0))
		draw_rect(Rect2(p - Vector2(2.5, 1), Vector2(5, 2)), Color(0.4, 1.0, 0.62, 1.0))
		draw_rect(Rect2(p - Vector2(1, 2.5), Vector2(2, 5)), Color(0.4, 1.0, 0.62, 1.0))
