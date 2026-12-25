class_name SkillExecutorHelpers
extends RefCounted


static func alive_enemies(tree: SceneTree) -> Array[EnemyBase]:
	var res: Array[EnemyBase] = []
	if tree == null:
		return res
	for n in tree.get_nodes_in_group("enemies"):
		var e := n as EnemyBase
		if e != null and is_instance_valid(e) and not e.is_dead:
			res.append(e)
	return res


static func find_cluster_center(enemies: Array[EnemyBase], radius: float) -> Vector2:
	var best_pos: Vector2 = enemies[0].global_position
	var best_count: int = 0
	for a in enemies:
		var cnt: int = 0
		for b in enemies:
			if a.global_position.distance_to(b.global_position) <= radius:
				cnt += 1
		if cnt > best_count:
			best_count = cnt
			best_pos = a.global_position
	return best_pos


static func find_priority_breaker(player_pos: Vector2, enemies: Array[EnemyBase]) -> Vector2:
	var best: EnemyBase = enemies[0]
	var best_score: float = -9999.0
	for e in enemies:
		var score: float = -player_pos.distance_to(e.global_position)
		if e.status.is_frozen():
			score += 220.0
		if e.has_active_shield():
			score += 120.0
		if score > best_score:
			best_score = score
			best = e
	return best.global_position


static func pick_arc_first(enemies: Array[EnemyBase]) -> EnemyBase:
	for e in enemies:
		if e.status.is_burning():
			return e
	for e in enemies:
		if e.data != null and e.data.archetype == EnemyData.Archetype.SNIPER:
			return e
	return enemies[0]


static func nearest_unhit(pos: Vector2, pool: Array[EnemyBase], hit_list: Array[EnemyBase]) -> EnemyBase:
	var best: EnemyBase = null
	var best_d: float = 95.0
	for e in pool:
		if e in hit_list or not is_instance_valid(e) or e.is_dead:
			continue
		var d: float = pos.distance_to(e.global_position)
		if d <= best_d:
			best_d = d
			best = e
	return best


static func dist_point_to_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab: Vector2 = b - a
	var len_sq: float = ab.length_squared()
	if len_sq < 0.001:
		return p.distance_to(a)
	var t: float = clampf((p - a).dot(ab) / len_sq, 0.0, 1.0)
	return p.distance_to(a + ab * t)


static func spawn_piercing_shuriken(
	parent: Node2D,
	vfx_parent: Node2D,
	origin: Vector2,
	dir: Vector2,
	dmg: float,
	shatter_mult: float
) -> void:
	if parent == null:
		return
	var node := PiercingIceShuriken.new()
	node.global_position = origin
	node.dir = dir.normalized()
	node.dmg = dmg
	node.shatter_mult = shatter_mult
	node.vfx_parent = vfx_parent
	node.rotation = dir.angle()
	parent.add_child(node)


static func spawn_ice_decoy(
	vfx_parent: Node2D,
	origin: Vector2,
	radius: float,
	dmg: float,
	freeze_sec: float
) -> void:
	if vfx_parent == null:
		return
	var decoy := IceDecoyNode.new()
	decoy.global_position = origin
	decoy.radius = radius
	decoy.dmg = dmg
	decoy.freeze_sec = freeze_sec
	decoy.vfx_parent = vfx_parent
	vfx_parent.add_child(decoy)


class PiercingIceShuriken extends Node2D:
	var dir: Vector2 = Vector2.RIGHT
	var speed: float = 240.0
	var dmg: float = 34.0
	var shatter_mult: float = 1.0
	var vfx_parent: Node2D = null
	var _life: float = 0.85
	var _hit_ids: Dictionary = {}

	func _process(delta: float) -> void:
		_life -= delta
		global_position += dir * speed * delta
		if _life <= 0.0:
			queue_free()
			return
		for n in get_tree().get_nodes_in_group("enemies"):
			var e := n as EnemyBase
			if e == null or not is_instance_valid(e) or e.is_dead:
				continue
			var oid: int = e.get_instance_id()
			if _hit_ids.has(oid):
				continue
			var e_rad: float = e.data.box_size.x * 0.5 if e.data != null else 10.0
			if global_position.distance_to(e.global_position) <= e_rad + 10.0:
				_hit_ids[oid] = true
				var was_frozen: bool = e.status.is_frozen()
				if was_frozen:
					e.status.frozen_time = 0.0
					var bonus_dmg: float = (dmg * 2.0) if (e.data != null and e.data.is_boss) else (dmg + e.max_hp * 0.15 * shatter_mult)
					e.take_damage(bonus_dmg, true, false)
					if vfx_parent != null:
						BoxVfx.spawn_text(vfx_parent, e.global_position + Vector2(0, -18), "SHATTER!", Color(0.55, 0.96, 1.0), 8)
						BoxVfx.spawn_ring(vfx_parent, e.global_position, 28.0, Color(0.55, 0.94, 1.0), 0.22)
						SkillVfxPlayer.spawn(vfx_parent, "impacts__crit-hit", e.global_position, Color(0.65, 0.95, 1.0), 0.4, 0.0, true, 1.7)
					EventBus.reaction_triggered.emit(&"shatter", e.global_position)
				else:
					e.take_damage(dmg, true, false)

	func _draw() -> void:
		var pts := PackedVector2Array([Vector2(9, 0), Vector2(-3, -3.5), Vector2(-7, 0), Vector2(-3, 3.5)])
		draw_colored_polygon(pts, Color(0.45, 0.88, 1.0, 0.95))
		draw_line(Vector2(-7, 0), Vector2(8, 0), Color(1, 1, 1, 0.9), 1.4)


class IceDecoyNode extends Node2D:
	var radius: float = 54.0
	var dmg: float = 42.0
	var freeze_sec: float = 1.2
	var vfx_parent: Node2D = null
	var _fuse: float = 0.42

	func _process(delta: float) -> void:
		_fuse -= delta
		queue_redraw()
		if _fuse <= 0.0:
			_explode()
			queue_free()

	func _explode() -> void:
		if vfx_parent != null:
			BoxVfx.spawn_ring(vfx_parent, global_position, radius, Color(0.58, 0.88, 1.0), 0.28)
			BoxVfx.spawn_text(vfx_parent, global_position + Vector2(0, -16), "BĂNG NỔ!", Color(0.65, 0.94, 1.0), 8)
			SkillVfxPlayer.spawn(vfx_parent, "ice__frost-nova", global_position, Color(0.68, 0.9, 1.0), 0.36, 0.0, true, 1.7)
		for e in SkillExecutorHelpers.alive_enemies(get_tree()):
			if e.global_position.distance_to(global_position) <= radius:
				e.take_damage(dmg, true, false)
				e.status.apply_frozen(freeze_sec)

	func _draw() -> void:
		var pulse: float = 0.45 + 0.55 * absf(sin(_fuse * 20.0))
		draw_arc(Vector2.ZERO, 10.0, 0.0, TAU, 16, Color(0.55, 0.88, 1.0, pulse), 1.8)
		var diamond := PackedVector2Array([Vector2(0, -10), Vector2(6, 0), Vector2(0, 10), Vector2(-6, 0)])
		draw_colored_polygon(diamond, Color(0.62, 0.88, 1.0, 0.55))
		draw_line(Vector2(0, -10), Vector2(0, 10), Color(1, 1, 1, 0.8), 1.0)
