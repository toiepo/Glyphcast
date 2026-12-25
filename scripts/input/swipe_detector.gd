class_name SwipeDetector
extends Control

signal direction_swiped(dir: int)

const MIN_SWIPE_PX: float = 18.0
const EDGE_GUARD_PX: float = 16.0
const ANGLE_TOLERANCE_DEG: float = 35.0
const MAX_TRAIL_POINTS: int = 16

var active: bool = false
var trail_color: Color = Color.CYAN

var _touch_id: int = -1
var _anchor_pos: Vector2 = Vector2.ZERO
var _trail: Line2D = null
var _trail_points: PackedVector2Array = PackedVector2Array()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_trail = Line2D.new()
	_trail.width = 3.0
	_trail.default_color = trail_color
	_trail.begin_cap_mode = Line2D.LINE_CAP_ROUND
	_trail.end_cap_mode = Line2D.LINE_CAP_ROUND
	_trail.joint_mode = Line2D.LINE_JOINT_ROUND
	add_child(_trail)


func set_active(is_active: bool, color: Color = Color.CYAN) -> void:
	active = is_active
	trail_color = color
	if _trail != null:
		_trail.default_color = color
	reset_touch()


func reset_touch() -> void:
	_touch_id = -1
	_trail_points.clear()
	if _trail != null:
		_trail.points = _trail_points


func _gui_input(event: InputEvent) -> void:
	if not active:
		return

	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed:
			if _touch_id == -1 and _inside_safe_swipe_zone(t.position):
				_touch_id = t.index
				_anchor_pos = t.position
				_trail_points.clear()
				_push_trail_point(t.position)
		elif t.index == _touch_id:
			reset_touch()

	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index != _touch_id:
			return
		_push_trail_point(d.position)
		var delta: Vector2 = d.position - _anchor_pos
		if delta.length() >= MIN_SWIPE_PX:
			var dir: int = _angle_to_direction(delta.angle())
			if dir != -1:
				_anchor_pos = d.position
				direction_swiped.emit(dir)


func _unhandled_key_input(event: InputEvent) -> void:
	if not active:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var k := event as InputEventKey
		match k.keycode:
			KEY_UP, KEY_W:
				direction_swiped.emit(SkillData.DIR_UP)
			KEY_DOWN, KEY_S:
				direction_swiped.emit(SkillData.DIR_DOWN)
			KEY_LEFT, KEY_A:
				direction_swiped.emit(SkillData.DIR_LEFT)
			KEY_RIGHT, KEY_D:
				direction_swiped.emit(SkillData.DIR_RIGHT)


func _inside_safe_swipe_zone(pos: Vector2) -> bool:
	return pos.x >= EDGE_GUARD_PX and pos.x <= size.x - EDGE_GUARD_PX


func _push_trail_point(pos: Vector2) -> void:
	_trail_points.append(pos)
	if _trail_points.size() > MAX_TRAIL_POINTS:
		_trail_points.remove_at(0)
	if _trail != null:
		_trail.points = _trail_points


func _angle_to_direction(angle_rad: float) -> int:
	var deg: float = rad_to_deg(angle_rad)
	if absf(deg) <= ANGLE_TOLERANCE_DEG:
		return SkillData.DIR_RIGHT
	if absf(deg - 90.0) <= ANGLE_TOLERANCE_DEG:
		return SkillData.DIR_DOWN
	if absf(deg + 90.0) <= ANGLE_TOLERANCE_DEG:
		return SkillData.DIR_UP
	if absf(absf(deg) - 180.0) <= ANGLE_TOLERANCE_DEG:
		return SkillData.DIR_LEFT
	return -1
