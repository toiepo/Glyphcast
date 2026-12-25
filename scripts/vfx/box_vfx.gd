class_name BoxVfx
extends Node2D

enum Kind { RING, BOLT }

var kind: Kind = Kind.RING
var color: Color = Color.WHITE
var radius: float = 24.0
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
