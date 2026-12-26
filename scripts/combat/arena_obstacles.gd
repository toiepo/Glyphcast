class_name ArenaObstacles
extends Node2D

var arena_bounds: Rect2 = Rect2(10.0, 32.0, 460.0, 228.0)
var _layout: Dictionary = {}
var _obstacles: Array[Dictionary] = []
var _bodies: Array[StaticBody2D] = []

func _ready() -> void:
	add_to_group("arena_obstacles")

func setup_layout(layout: Dictionary, bounds: Rect2 = Rect2(10.0, 32.0, 460.0, 228.0)) -> void:
	add_to_group("arena_obstacles")
	arena_bounds = bounds
	_layout = layout
	_obstacles.clear()
	for body in _bodies:
		if is_instance_valid(body): body.queue_free()
	_bodies.clear()
	var raw_obs: Variant = layout.get("obstacles", [])
	if raw_obs is Array:
		for item in (raw_obs as Array):
			if item is Dictionary:
				var d: Dictionary = (item as Dictionary).duplicate()
				_obstacles.append(d)
				if bool(d.get("blocks_move", true)) and d.get("rect") is Rect2:
					_create_static_body(d["rect"] as Rect2)

func _create_static_body(rect: Rect2) -> void:
	var body := StaticBody2D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = rect.get_center()
	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = rect.size
	col.shape = shape
	body.add_child(col)
	add_child(body)
	_bodies.append(body)

func get_obstacles() -> Array[Dictionary]: return _obstacles
func get_layout() -> Dictionary: return _layout

func resolve_circle_collision(pos: Vector2, radius: float) -> Vector2:
	var p: Vector2 = pos
	for _pass in range(2):
		for obs in _obstacles:
			if not bool(obs.get("blocks_move", true)): continue
			var r: Rect2 = obs["rect"] as Rect2
			var closest := Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.y, r.position.y, r.end.y))
			var diff: Vector2 = p - closest
			var dist: float = diff.length()
			if dist < 0.001:
				var ld := p.x - r.position.x; var rd := r.end.x - p.x
				var td := p.y - r.position.y; var bd := r.end.y - p.y
				var md := minf(minf(ld, rd), minf(td, bd))
				if md == ld: p.x = r.position.x - radius
				elif md == rd: p.x = r.end.x + radius
				elif md == td: p.y = r.position.y - radius
				else: p.y = r.end.y + radius
			elif dist < radius:
				p = closest + (diff / dist) * radius
	p.x = clampf(p.x, arena_bounds.position.x + radius, arena_bounds.end.x - radius)
	p.y = clampf(p.y, arena_bounds.position.y + radius, arena_bounds.end.y - radius)
	return p

func steer_around(pos: Vector2, desired_dir: Vector2, radius: float) -> Vector2:
	var dir: Vector2 = desired_dir.normalized() if desired_dir.length_squared() > 0.0001 else Vector2.RIGHT
	var step: float = radius + 6.0
	if not _is_circle_blocked(pos + dir * step, radius): return dir
	var best_dir: Vector2 = dir
	var best_score: float = -2.0
	for ang in [0.65, -0.65, 1.25, -1.25, 1.85, -1.85, 2.5, -2.5]:
		var cand: Vector2 = dir.rotated(ang)
		if not _is_circle_blocked(pos + cand * step, radius):
			var score: float = cand.dot(dir)
			if score > best_score:
				best_score = score
				best_dir = cand
	return best_dir

func hit_obstacle(pos: Vector2, proj_radius: float = 2.0) -> Dictionary:
	for obs in _obstacles:
		if not bool(obs.get("blocks_proj", true)): continue
		var r: Rect2 = obs["rect"] as Rect2
		var closest := Vector2(clampf(pos.x, r.position.x, r.end.x), clampf(pos.y, r.position.y, r.end.y))
		if pos.distance_to(closest) <= proj_radius:
			return {"hit": true, "pos": pos, "kind": String(obs.get("kind", "wall"))}
	return {"hit": false, "pos": pos, "kind": ""}

func raycast_blocked(from_pos: Vector2, to_pos: Vector2) -> Dictionary:
	var best_t: float = 2.0
	var best_hit: Vector2 = to_pos
	var best_kind: String = ""
	var delta: Vector2 = to_pos - from_pos
	for obs in _obstacles:
		if not bool(obs.get("blocks_proj", true)): continue
		var r: Rect2 = obs["rect"] as Rect2
		var t: float = _segment_enter_t(from_pos, delta, r)
		if t <= 1.0 and t < best_t:
			best_t = t; best_hit = from_pos + delta * t; best_kind = String(obs.get("kind", "wall"))
	return {"hit": true, "pos": best_hit, "kind": best_kind} if best_t <= 1.0 else {"hit": false, "pos": to_pos, "kind": ""}

func find_clear_spawn_pos(desired_pos: Vector2, radius: float) -> Vector2:
	var clamped := Vector2(clampf(desired_pos.x, arena_bounds.position.x + radius, arena_bounds.end.x - radius), clampf(desired_pos.y, arena_bounds.position.y + radius, arena_bounds.end.y - radius))
	var first_try: Vector2 = resolve_circle_collision(clamped, radius)
	if not _is_circle_blocked(first_try, radius * 0.95): return first_try
	for ring in range(1, 7):
		var dist: float = float(ring) * maxf(14.0, radius + 4.0)
		for i in range(12):
			var ang: float = TAU * float(i) / 12.0
			var cand := Vector2(clampf(clamped.x + cos(ang) * dist, arena_bounds.position.x + radius, arena_bounds.end.x - radius), clampf(clamped.y + sin(ang) * dist, arena_bounds.position.y + radius, arena_bounds.end.y - radius))
			if not _is_circle_blocked(cand, radius): return cand
	return first_try

func _is_circle_blocked(pos: Vector2, radius: float) -> bool:
	if pos.x < arena_bounds.position.x + radius or pos.x > arena_bounds.end.x - radius or pos.y < arena_bounds.position.y + radius or pos.y > arena_bounds.end.y - radius:
		return true
	for obs in _obstacles:
		if not bool(obs.get("blocks_move", true)): continue
		var r: Rect2 = obs["rect"] as Rect2
		var closest := Vector2(clampf(pos.x, r.position.x, r.end.x), clampf(pos.y, r.position.y, r.end.y))
		if pos.distance_to(closest) < radius: return true
	return false

func _segment_enter_t(from_pos: Vector2, delta: Vector2, r: Rect2) -> float:
	var tmin := 0.0; var tmax := 1.0
	for axis in range(2):
		var d: float = delta.x if axis == 0 else delta.y
		var p: float = from_pos.x if axis == 0 else from_pos.y
		var bmin: float = r.position.x if axis == 0 else r.position.y
		var bmax: float = r.end.x if axis == 0 else r.end.y
		if absf(d) < 0.00001:
			if p < bmin or p > bmax: return 2.0
		else:
			var t1: float = (bmin - p) / d
			var t2: float = (bmax - p) / d
			if t1 > t2:
				var tmp: float = t1; t1 = t2; t2 = tmp
			tmin = maxf(tmin, t1); tmax = minf(tmax, t2)
			if tmin > tmax: return 2.0
	return clampf(tmin, 0.0, 1.0)
