class_name Projectile
extends Area2D

const _ArenaObs := preload("res://scripts/combat/arena_obstacles.gd")

var direction: Vector2 = Vector2.UP
var speed: float = 220.0
var damage: float = 10.0
var is_enemy: bool = false
var can_be_parried: bool = false
var is_reflected: bool = false
var color: Color = Color(0.3, 0.92, 0.85, 1.0)
var box_size: float = 5.0
var source_node: Node2D = null
var lifetime: float = 2.6
var on_player_hit_callback: Callable = Callable()
var homing_strength: float = 0.0
var pierce_count: int = 1
var wave_visual: bool = false
var chill_sec: float = 0.0
var poison_dps: float = 0.0
var _hit_ids: Dictionary = {}


func setup(
	start_pos: Vector2,
	dir: Vector2,
	p_speed: float,
	p_damage: float,
	p_is_enemy: bool,
	p_color: Color,
	p_source: Node2D = null
) -> void:
	global_position = start_pos
	direction = dir.normalized()
	speed = p_speed
	damage = p_damage
	is_enemy = p_is_enemy
	can_be_parried = p_is_enemy
	color = p_color
	box_size = 7.0 if p_is_enemy else 5.0
	source_node = p_source
	if p_is_enemy:
		add_to_group("enemy_projectiles")
	queue_redraw()


func reflect(new_target: Node2D) -> void:
	if is_reflected:
		return
	is_reflected = true
	is_enemy = false
	can_be_parried = false
	remove_from_group("enemy_projectiles")
	if new_target != null and is_instance_valid(new_target):
		direction = (new_target.global_position - global_position).normalized()
	else:
		direction = -direction
	speed *= 1.45
	damage *= 1.5
	color = Color(1.0, 0.85, 0.25, 1.0)
	lifetime = 2.0
	queue_redraw()


func _process(delta: float) -> void:
	if not is_enemy and homing_strength > 0.0:
		var best: EnemyBase = null
		var best_d: float = 135.0
		for n in get_tree().get_nodes_in_group("enemies"):
			var cand := n as EnemyBase
			if cand != null and is_instance_valid(cand) and not cand.is_dead and not _hit_ids.has(cand.get_instance_id()):
				var d: float = global_position.distance_to(cand.global_position)
				if d < best_d:
					best_d = d
					best = cand
		if best != null:
			var desired: Vector2 = (best.global_position - global_position).normalized()
			direction = direction.lerp(desired, clampf(homing_strength * delta, 0.0, 1.0)).normalized()
			queue_redraw()
	global_position += direction * speed * delta
	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()
		return

	var obs := get_tree().get_first_node_in_group("arena_obstacles") as _ArenaObs
	if obs != null:
		var hit: Dictionary = obs.hit_obstacle(global_position, box_size * 0.4)
		if bool(hit.get("hit", false)):
			_spawn_obstacle_impact(String(hit.get("kind", "wall")))
			queue_free()
			return

	if is_enemy:
		var player := get_tree().get_first_node_in_group("player") as PlayerEntity
		if player != null and is_instance_valid(player):
			var valid_source: Node2D = source_node if is_instance_valid(source_node) else null
			var dist: float = global_position.distance_to(player.global_position)
			if can_be_parried and player.is_parrying() and dist <= player.parry_radius + 4.0:
				player.on_successful_parry(valid_source, 0.0)
				reflect(valid_source)
				return
			if dist <= player.hit_radius + 3.0:
				player.take_damage(damage, valid_source)
				queue_free()
	else:
		var hit_pad: float = 10.0 if wave_visual else 3.0
		for e in get_tree().get_nodes_in_group("enemies"):
			var enemy := e as EnemyBase
			if enemy == null or not is_instance_valid(enemy) or enemy.is_dead:
				continue
			var oid: int = enemy.get_instance_id()
			if _hit_ids.has(oid):
				continue
			if global_position.distance_to(enemy.global_position) <= enemy.get_hit_radius() + hit_pad:
				_hit_ids[oid] = true
				enemy.take_damage(damage, is_reflected, true)
				if chill_sec > 0.0 and not enemy.is_dead:
					enemy.status.apply_frozen(chill_sec)
				if poison_dps > 0.0 and not enemy.is_dead:
					enemy.status.apply_poison(3.0, poison_dps)
				if not is_reflected and on_player_hit_callback.is_valid():
					on_player_hit_callback.call()
				pierce_count -= 1
				if pierce_count <= 0:
					queue_free()
					return


func _spawn_obstacle_impact(kind: String) -> void:
	var vfx: Node2D = get_tree().current_scene.find_child("Vfx", true, false) as Node2D if get_tree().current_scene != null else null
	if vfx == null:
		vfx = get_parent() as Node2D
	if vfx != null:
		var col := Color(0.45, 0.88, 0.42) if kind == "tree" else Color(0.95, 0.86, 0.55)
		BoxVfx.spawn_ring(vfx, global_position, 9.0, col, 0.14)


func _draw() -> void:
	if wave_visual:
		var ang: float = direction.angle()
		draw_arc(Vector2.ZERO, 10.0, ang - 0.85, ang + 0.85, 14, Color(color.r, color.g, color.b, 0.92), 3.6)
		draw_arc(Vector2.ZERO, 10.5, ang - 0.72, ang + 0.72, 12, Color(1.0, 0.98, 0.85, 0.95), 1.6)
		return
	var r: float = box_size * 0.6
	var tail: Vector2 = -direction * (10.0 if is_enemy else 12.0)
	draw_line(tail, Vector2.ZERO, Color(color.r, color.g, color.b, 0.45), r * 1.8)
	draw_circle(Vector2.ZERO, r + 2.5, Color(color.r, color.g, color.b, 0.28))
	draw_circle(Vector2.ZERO, r, color)
	draw_circle(Vector2.ZERO, maxf(1.2, r * 0.48), Color(1.0, 1.0, 1.0, 0.96))
