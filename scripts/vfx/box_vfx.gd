class_name BoxVfx
extends Node2D

enum Kind { RING, BOLT, PILLAR, SHOCKWAVE }

var kind: Kind = Kind.RING
var color: Color = Color.WHITE
var radius: float = 24.0
var pillar_height: float = 232.0
var points: PackedVector2Array = PackedVector2Array()
var progress: float = 0.0
var duration: float = 0.22


func _ready() -> void:
	var tw := create_tween().set_ignore_time_scale(true)
	tw.tween_method(_set_progress, 0.0, 1.0, duration)
	tw.tween_callback(queue_free)


func _set_progress(v: float) -> void:
	progress = v
	queue_redraw()


func _draw() -> void:
	var alpha: float = clampf(1.0 - progress, 0.0, 1.0)
	if kind == Kind.RING:
		var r: float = radius * (0.25 + progress * 0.75)
		draw_circle(Vector2.ZERO, r, Color(color.r, color.g, color.b, alpha * 0.22))
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 28, Color(color.r, color.g, color.b, alpha * 0.95), 2.0 * (1.0 - progress * 0.4))
	elif kind == Kind.BOLT and points.size() >= 2:
		draw_polyline(points, Color(color.r, color.g, color.b, alpha), 2.5)
		draw_polyline(points, Color(1.0, 1.0, 1.0, alpha * 0.9), 1.0)
	elif kind == Kind.PILLAR:
		var env: float = sin(clampf(progress, 0.0, 1.0) * PI)
		var w_outer: float = radius * (0.65 + 0.55 * env)
		var w_core: float = w_outer * 0.42
		var top_y: float = -pillar_height
		draw_rect(Rect2(-w_outer * 0.5, top_y, w_outer, pillar_height), Color(color.r, color.g, color.b, env * 0.48))
		draw_rect(Rect2(-w_core * 0.5, top_y, w_core, pillar_height), Color(1.0, 0.98, 0.88, env * 0.92))
		# Horizontal energy bands racing up/down the beam
		for i in range(3):
			var by: float = -fmod(progress * 1.4 + float(i) * 0.33, 1.0) * pillar_height
			draw_rect(Rect2(-w_outer * 0.65, by - 2.0, w_outer * 1.3, 4.0), Color(1.0, 0.96, 0.72, env * 0.75))
		draw_circle(Vector2.ZERO, w_outer * 0.85, Color(1.0, 0.95, 0.68, env * 0.55))
	elif kind == Kind.SHOCKWAVE:
		var sr: float = radius * (0.4 + progress * 0.8)
		draw_arc(Vector2.ZERO, sr, PI, TAU, 20, Color(color.r, color.g, color.b, alpha * 0.95), 2.8)
		draw_arc(Vector2.ZERO, sr * 0.65, PI, TAU, 16, Color(1.0, 0.94, 0.72, alpha * 0.85), 1.5)


static func spawn_light_pillar(parent: Node2D, x_pos: float, ground_y: float, p_width: float, p_color: Color, p_duration: float = 0.55) -> void:
	if parent == null:
		return
	var fx := BoxVfx.new()
	fx.kind = Kind.PILLAR
	fx.global_position = Vector2(x_pos, ground_y)
	fx.radius = p_width
	fx.pillar_height = maxf(180.0, ground_y)
	fx.color = p_color
	fx.duration = p_duration
	parent.add_child(fx)


static func spawn_shockwave_vfx(parent: Node2D, pos: Vector2, p_color: Color, p_duration: float = 0.28) -> void:
	if parent == null:
		return
	var fx := BoxVfx.new()
	fx.kind = Kind.SHOCKWAVE
	fx.global_position = pos
	fx.radius = 28.0
	fx.color = p_color
	fx.duration = p_duration
	parent.add_child(fx)


static func spawn_ring(parent: Node2D, world_pos: Vector2, p_radius: float, p_color: Color, p_duration: float = 0.24) -> void:
	if parent == null:
		return
	var fx := BoxVfx.new()
	fx.kind = Kind.RING
	fx.global_position = world_pos
	fx.radius = p_radius
	fx.color = p_color
	fx.duration = p_duration
	parent.add_child(fx)


static func spawn_bolt(parent: Node2D, from_pos: Vector2, to_pos: Vector2, p_color: Color, p_duration: float = 0.2) -> void:
	if parent == null:
		return
	var fx := BoxVfx.new()
	fx.kind = Kind.BOLT
	fx.color = p_color
	fx.duration = p_duration
	var pts := PackedVector2Array()
	pts.append(from_pos)
	var mid1: Vector2 = from_pos.lerp(to_pos, 0.33) + Vector2(randf_range(-8, 8), randf_range(-8, 8))
	var mid2: Vector2 = from_pos.lerp(to_pos, 0.66) + Vector2(randf_range(-8, 8), randf_range(-8, 8))
	pts.append(mid1)
	pts.append(mid2)
	pts.append(to_pos)
	fx.points = pts
	parent.add_child(fx)


static func spawn_text(parent: Node2D, world_pos: Vector2, text: String, p_color: Color, font_size: int = 8) -> void:
	if parent == null:
		return
	if parent.get_child_count() > 28:
		return
	var lbl := Label.new()
	lbl.text = text
	lbl.global_position = world_pos - Vector2(24, 6)
	lbl.custom_minimum_size = Vector2(48, 12)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", p_color)
	lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.08, 1.0))
	lbl.add_theme_constant_override("outline_size", 2)
	parent.add_child(lbl)
	var tw := lbl.create_tween().set_ignore_time_scale(true).set_parallel(true)
	tw.tween_property(lbl, "global_position:y", lbl.global_position.y - 18.0, 0.55)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.55).set_delay(0.15)
	tw.chain().tween_callback(lbl.queue_free)
