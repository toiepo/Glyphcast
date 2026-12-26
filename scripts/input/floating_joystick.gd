class_name FloatingJoystick
extends Control

const DEADZONE_PX: float = 5.0

@export var rest_center: Vector2 = Vector2(58.0, 212.0)
@export var max_radius_px: float = 28.0

var enabled: bool = true
var move_vector: Vector2 = Vector2.ZERO

var _active_touch_id: int = -1
var _origin_pos: Vector2 = Vector2(58.0, 212.0)
var _knob_pos: Vector2 = Vector2(58.0, 212.0)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_origin_pos = rest_center
	_knob_pos = rest_center


func force_release() -> void:
	_active_touch_id = -1
	_origin_pos = rest_center
	_knob_pos = rest_center
	move_vector = Vector2.ZERO
	queue_redraw()


func _input(event: InputEvent) -> void:
	if not enabled:
		if _active_touch_id != -1:
			force_release()
		return

	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed:
			if _active_touch_id == -1 and t.position.x < size.x * 0.48 and t.position.y >= 36.0:
				_active_touch_id = t.index
				_origin_pos = t.position if t.position.distance_to(rest_center) > 46.0 else rest_center
				_update_knob(t.position)
		elif t.index == _active_touch_id:
			force_release()

	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == _active_touch_id:
			_update_knob(d.position)


func _update_knob(pos: Vector2) -> void:
	var offset: Vector2 = pos - _origin_pos
	var dist: float = offset.length()
	if dist > max_radius_px:
		offset = offset.normalized() * max_radius_px
	_knob_pos = _origin_pos + offset

	if dist < DEADZONE_PX:
		move_vector = Vector2.ZERO
	else:
		var strength: float = clampf((dist - DEADZONE_PX) / maxf(1.0, max_radius_px - DEADZONE_PX), 0.0, 1.0)
		move_vector = offset.normalized() * strength
	queue_redraw()


func _draw() -> void:
	var c: Vector2 = _origin_pos
	var active: bool = (_active_touch_id != -1)
	var tick_d: float = max_radius_px * 0.68
	var knob_r: float = clampf(max_radius_px * 0.39, 8.5, 11.0)
	draw_circle(c, max_radius_px, Color(0.1, 0.11, 0.16, 0.34 if not active else 0.48))
	draw_arc(c, max_radius_px, 0.0, TAU, 32, Color(0.72, 0.78, 0.88, 0.32 if not active else 0.65), 1.4)
	var tick_col := Color(0.75, 0.8, 0.9, 0.35 if not active else 0.6)
	draw_circle(c + Vector2(0, -tick_d), 1.8, tick_col)
	draw_circle(c + Vector2(0, tick_d), 1.8, tick_col)
	draw_circle(c + Vector2(-tick_d, 0), 1.8, tick_col)
	draw_circle(c + Vector2(tick_d, 0), 1.8, tick_col)
	draw_circle(_knob_pos, knob_r, Color(0.45, 0.5, 0.62, 0.45 if not active else 0.75))
	draw_arc(_knob_pos, knob_r, 0.0, TAU, 20, Color(0.88, 0.94, 1.0, 0.55 if not active else 0.92), 1.2)
