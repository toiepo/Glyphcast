class_name SkillExecutorHelpers
extends RefCounted

static func is_combat_live(tree: SceneTree) -> bool:
	if tree == null: return false
	var p := tree.get_first_node_in_group("player") as PlayerEntity
	return p != null and is_instance_valid(p) and not p._is_dead and p.combat_active


static func alive_enemies(tree: SceneTree) -> Array[EnemyBase]:
	var res: Array[EnemyBase] = []
	if tree == null: return res
	for n in tree.get_nodes_in_group("enemies"):
		var e := n as EnemyBase
		if e != null and is_instance_valid(e) and not e.is_dead: res.append(e)
	return res

static func find_cluster_center(enemies: Array[EnemyBase], radius: float) -> Vector2:
	var best_pos: Vector2 = enemies[0].global_position; var best_count: int = 0
	for a in enemies:
		var cnt: int = 0
		for b in enemies:
			if a.global_position.distance_to(b.global_position) <= radius: cnt += 1
		if cnt > best_count: best_count = cnt; best_pos = a.global_position
	return best_pos

static func find_priority_breaker(player_pos: Vector2, enemies: Array[EnemyBase]) -> Vector2:
	var best: EnemyBase = enemies[0]; var best_score: float = -9999.0
	for e in enemies:
		var s: float = -player_pos.distance_to(e.global_position) + (220.0 if e.status.is_frozen() else 0.0) + (120.0 if e.has_active_shield() else 0.0)
		if s > best_score: best_score = s; best = e
	return best.global_position

static func pick_arc_first(enemies: Array[EnemyBase]) -> EnemyBase:
	for e in enemies:
		if e.status.is_burning(): return e
	for e in enemies:
		if e.data != null and e.data.archetype == EnemyData.Archetype.SNIPER: return e
	return enemies[0]

static func nearest_unhit(pos: Vector2, pool: Array[EnemyBase], hit_list: Array[EnemyBase]) -> EnemyBase:
	var best: EnemyBase = null; var best_d: float = 95.0
	for e in pool:
		if e in hit_list or not is_instance_valid(e) or e.is_dead: continue
		var d: float = pos.distance_to(e.global_position)
		if d <= best_d: best_d = d; best = e
	return best

static func dist_point_to_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab: Vector2 = b - a; var len_sq: float = ab.length_squared()
	return p.distance_to(a) if len_sq < 0.001 else p.distance_to(a + ab * clampf((p - a).dot(ab) / len_sq, 0.0, 1.0))

static func get_obstacles(controller: Node, tree: SceneTree = null) -> Node2D:
	var obs: Variant = controller.get("arena_obstacles") if controller != null else null
	if obs is Node2D and is_instance_valid(obs): return obs as Node2D
	return tree.get_first_node_in_group("arena_obstacles") as Node2D if tree != null else null

static func resolve_dash_dest(controller: Node, dest: Vector2, player: PlayerEntity) -> Vector2:
	var out := Vector2(clampf(dest.x, player.arena_bounds.position.x + 8.0, player.arena_bounds.end.x - 8.0), clampf(dest.y, player.arena_bounds.position.y + 8.0, player.arena_bounds.end.y - 8.0))
	var obs := get_obstacles(controller, player.get_tree())
	if obs != null and obs.has_method("resolve_circle_collision"):
		out = obs.call("resolve_circle_collision", out, player.hit_radius)
	return out

static func raycast_beam_end(controller: Node, from_pos: Vector2, to_pos: Vector2, vfx_parent: Node2D, spark_col: Color) -> Vector2:
	var obs := get_obstacles(controller, vfx_parent.get_tree() if vfx_parent != null else null)
	if obs != null and obs.has_method("raycast_blocked"):
		var res: Dictionary = obs.call("raycast_blocked", from_pos, to_pos)
		if bool(res.get("hit", false)):
			var hp: Vector2 = res.get("pos", to_pos)
			if vfx_parent != null: BoxVfx.spawn_ring(vfx_parent, hp, 14.0, spark_col, 0.16)
			return hp
	return to_pos

static func check_obs_hit(obs: Node2D, tree: SceneTree, pos: Vector2, vfx_parent: Node2D, col: Color) -> bool:
	var target_obs: Node2D = obs if (obs != null and is_instance_valid(obs)) else (tree.get_first_node_in_group("arena_obstacles") as Node2D if tree != null else null)
	if target_obs != null and target_obs.has_method("hit_obstacle"):
		var res: Dictionary = target_obs.call("hit_obstacle", pos, 2.0)
		if bool(res.get("hit", false)):
			if vfx_parent != null: BoxVfx.spawn_ring(vfx_parent, pos, 10.0, col, 0.14)
			return true
	return false

static func spawn_piercing_shuriken(parent: Node2D, vfx_parent: Node2D, obs: Node2D, origin: Vector2, dir: Vector2, dmg: float, shatter_mult: float) -> void:
	if parent == null: return
	var n := PiercingIceShuriken.new()
	n.global_position = origin; n.dir = dir.normalized(); n.dmg = dmg; n.shatter_mult = shatter_mult
	n.vfx_parent = vfx_parent; n.arena_obstacles = obs; n.rotation = dir.angle()
	parent.add_child(n)

static func spawn_gale_arrow(parent: Node2D, vfx_parent: Node2D, obs: Node2D, origin: Vector2, dir: Vector2, spd: float, dmg: float, pierce: int, breaks_shield: bool, poison_dps: float, range_bonus: float, cb: Callable) -> void:
	if parent == null: return
	var a := GaleArrow.new()
	a.global_position = origin; a.origin_pos = origin; a.dir = dir.normalized(); a.speed = spd; a.dmg = dmg
	a.pierce_left = pierce; a.breaks_shield = breaks_shield; a.poison_dps = poison_dps
	a.long_range_bonus = range_bonus; a.vfx_parent = vfx_parent; a.arena_obstacles = obs; a.on_hit_cb = cb; a.rotation = dir.angle()
	parent.add_child(a)

static func spawn_ice_decoy(vfx_parent: Node2D, controller: Node, player: PlayerEntity, origin: Vector2, radius: float, dmg: float) -> void:
	if vfx_parent == null: return
	var d := IceDecoyNode.new()
	d.global_position = origin; d.radius = radius; d.dmg = dmg; d.vfx_parent = vfx_parent; d.controller = controller; d.player = player
	vfx_parent.add_child(d)

class IceDecoyNode extends Node2D:
	var radius := 54.0; var dmg := 42.0; var vfx_parent: Node2D = null
	var controller: Node = null; var player: PlayerEntity = null; var _fuse := 0.42
	func _process(delta: float) -> void:
		_fuse -= delta; queue_redraw()
		if _fuse <= 0.0: _explode(); queue_free()
	func _explode() -> void:
		if not is_instance_valid(player) or player._is_dead: return
		if controller != null and controller.get("state") != CombatController.State.NORMAL: return
		if vfx_parent != null:
			BoxVfx.spawn_ring(vfx_parent, global_position, radius, Color(0.58, 0.88, 1.0), 0.28)
			BoxVfx.spawn_text(vfx_parent, global_position + Vector2(0, -16), "BĂNG NỔ!", Color(0.65, 0.94, 1.0), 8)
			SkillVfxPlayer.spawn(vfx_parent, "ice__frost-nova", global_position, Color(0.68, 0.9, 1.0), 0.36, 0.0, true, 1.7)
		var hits: int = 0
		for e in SkillExecutorHelpers.alive_enemies(get_tree()):
			if e.global_position.distance_to(global_position) <= radius:
				e.take_damage(dmg, true, false); e.status.apply_frozen(1.2); hits += 1
		EventBus.skill_impact_applied.emit(&"shadow_blink", global_position, hits)
	func _draw() -> void:
		draw_arc(Vector2.ZERO, 10.0, 0.0, TAU, 16, Color(0.55, 0.88, 1.0, 0.45 + 0.55 * absf(sin(_fuse * 20.0))), 1.8)
		draw_colored_polygon(PackedVector2Array([Vector2(0, -10), Vector2(6, 0), Vector2(0, 10), Vector2(-6, 0)]), Color(0.62, 0.88, 1.0, 0.55))

class PiercingIceShuriken extends Node2D:
	var dir := Vector2.RIGHT; var speed := 240.0; var dmg := 34.0; var shatter_mult := 1.0
	var vfx_parent: Node2D = null; var arena_obstacles: Node2D = null
	var _life := 0.85; var _hit_ids := {}
	func _process(delta: float) -> void:
		if not SkillExecutorHelpers.is_combat_live(get_tree()): return
		_life -= delta; global_position += dir * speed * delta
		if _life <= 0.0 or SkillExecutorHelpers.check_obs_hit(arena_obstacles, get_tree(), global_position, vfx_parent, Color(0.55, 0.9, 1.0)):
			queue_free(); return
		for e in SkillExecutorHelpers.alive_enemies(get_tree()):
			var oid: int = e.get_instance_id()
			if _hit_ids.has(oid) or global_position.distance_to(e.global_position) > e.get_hit_radius() + 10.0: continue
			_hit_ids[oid] = true
			if e.status.is_frozen():
				e.status.frozen_time = 0.0
				var bd: float = (dmg * 2.0) if (e.data != null and e.data.is_boss) else (dmg + e.max_hp * 0.15 * shatter_mult)
				e.take_damage(bd, true, false)
				if vfx_parent != null:
					BoxVfx.spawn_text(vfx_parent, e.global_position + Vector2(0, -18), "SHATTER!", Color(0.55, 0.96, 1.0), 8)
					BoxVfx.spawn_ring(vfx_parent, e.global_position, 28.0, Color(0.55, 0.94, 1.0), 0.22)
					SkillVfxPlayer.spawn(vfx_parent, "impacts__crit-hit", e.global_position, Color(0.65, 0.95, 1.0), 0.4, 0.0, true, 1.7)
				EventBus.reaction_triggered.emit(&"shatter", e.global_position)
			else:
				e.take_damage(dmg, true, false)
	func _draw() -> void:
		draw_colored_polygon(PackedVector2Array([Vector2(9, 0), Vector2(-3, -3.5), Vector2(-7, 0), Vector2(-3, 3.5)]), Color(0.45, 0.88, 1.0, 0.95))
		draw_line(Vector2(-7, 0), Vector2(8, 0), Color(1, 1, 1, 0.9), 1.4)

class GaleArrow extends Node2D:
	var origin_pos := Vector2.ZERO; var dir := Vector2.RIGHT; var speed := 290.0; var dmg := 40.0
	var pierce_left := 1; var breaks_shield := false; var poison_dps := 4.0; var long_range_bonus := 0.0
	var vfx_parent: Node2D = null; var arena_obstacles: Node2D = null; var on_hit_cb := Callable()
	var _life := 0.9; var _hit_ids := {}
	func _process(delta: float) -> void:
		if not SkillExecutorHelpers.is_combat_live(get_tree()): return
		_life -= delta; global_position += dir * speed * delta
		if _life <= 0.0 or SkillExecutorHelpers.check_obs_hit(arena_obstacles, get_tree(), global_position, vfx_parent, Color(0.45, 0.95, 0.55)):
			queue_free(); return
		for e in SkillExecutorHelpers.alive_enemies(get_tree()):
			var oid: int = e.get_instance_id()
			if _hit_ids.has(oid) or global_position.distance_to(e.global_position) > e.get_hit_radius() + 6.0: continue
			_hit_ids[oid] = true
			if breaks_shield: e.break_shield()
			e.take_damage(dmg * (1.0 + long_range_bonus if origin_pos.distance_to(e.global_position) > 95.0 else 1.0), breaks_shield, not breaks_shield)
			if poison_dps > 0.0 and not e.is_dead: e.status.apply_poison(3.5, poison_dps)
			if on_hit_cb.is_valid(): on_hit_cb.call()
			pierce_left -= 1
			if pierce_left <= 0: queue_free(); return
	func _draw() -> void:
		draw_line(Vector2(-10, 0), Vector2(8, 0), Color(0.46, 0.96, 0.56, 0.95), 2.0)
		draw_colored_polygon(PackedVector2Array([Vector2(10, 0), Vector2(4, -3), Vector2(4, 3)]), Color(0.92, 1.0, 0.8))
