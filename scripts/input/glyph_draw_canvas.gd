class_name GlyphDrawCanvas
extends Control

signal stroke_finished(points: PackedVector2Array)

const EDGE_GUARD_PX: float = 16.0
const MIN_POINT_DIST: float = 2.5
const MAX_POINTS: int = 256

var active: bool = false
var stroke_color: Color = Color.CYAN

var _touch_id: int = -1
var _points: PackedVector2Array = PackedVector2Array()
var _glow_line: Line2D = null
var _core_line: Line2D = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_glow_line = Line2D.new()
	_glow_line.width = 6.0
	_glow_line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	_glow_line.end_cap_mode = Line2D.LINE_CAP_ROUND
	_glow_line.joint_mode = Line2D.LINE_JOINT_ROUND
	add_child(_glow_line)

	_core_line = Line2D.new()
	_core_line.width = 2.0
	_core_line.default_color = Color.WHITE
	_core_line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	_core_line.end_cap_mode = Line2D.LINE_CAP_ROUND
	_core_line.joint_mode = Line2D.LINE_JOINT_ROUND
	add_child(_core_line)


func set_active(is_active: bool, color: Color = Color.CYAN) -> void:
	active = is_active
	stroke_color = color
	if _glow_line != null:
		_glow_line.default_color = Color(color.r, color.g, color.b, 0.85)
	reset_stroke()


func reset_stroke() -> void:
	_touch_id = -1
	_points.clear()
	_sync_lines()


func _sync_lines() -> void:
	if _glow_line != null:
		_glow_line.points = _points
	if _core_line != null:
		_core_line.points = _points


func _gui_input(event: InputEvent) -> void:
	if not active:
		return

	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed:
			if _touch_id == -1 and _inside_safe_zone(t.position):
				_touch_id = t.index
				_points.clear()
				_points.append(t.position)
				_sync_lines()
		elif t.index == _touch_id:
			var finished_pts: PackedVector2Array = _points.duplicate()
			reset_stroke()
			if finished_pts.size() >= 2:
				stroke_finished.emit(finished_pts)

	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index != _touch_id or _points.size() >= MAX_POINTS:
			return
		if _points.is_empty() or _points[_points.size() - 1].distance_to(d.position) >= MIN_POINT_DIST:
			_points.append(d.position)
			_sync_lines()


func _inside_safe_zone(pos: Vector2) -> bool:
	return pos.x >= EDGE_GUARD_PX and pos.x <= size.x - EDGE_GUARD_PX
