class_name CastOverlay
extends Control

signal direction_pressed(dir: int)

const DPAD_RADIUS: float = 25.0

var combo_matcher: ComboMatcher = null

var _is_open: bool = false
var _title: String = ""
var _accent: Color = Color.CYAN
var _combo: PackedInt32Array = PackedInt32Array()
var _max_grace: int = 0
var _crack_flash: float = 0.0
var _shake_x: float = 0.0
var _pressed_dir: int = -1
var _press_flash: float = 0.0


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_preset(Control.PRESET_FULL_RECT)


func open(title: String, accent: Color, combo: PackedInt32Array, max_grace: int) -> void:
	_title = title
	_accent = accent
	_combo = combo.duplicate()
	_max_grace = max_grace
	_crack_flash = 0.0
	_shake_x = 0.0
	_pressed_dir = -1
	_press_flash = 0.0
	_is_open = true
	visible = true
	queue_redraw()


func close_and_reset() -> void:
	_is_open = false
	visible = false
	_crack_flash = 0.0
	_shake_x = 0.0
	_pressed_dir = -1
	queue_redraw()


func trigger_crack_flash() -> void:
	_crack_flash = 0.35
	_shake_x = 6.0


func _get_dpad_centers() -> Dictionary:
	var cx: float = size.x * 0.5
	var cy: float = size.y - 108.0
	var spread: float = 54.0
	return {
		SkillData.DIR_UP: Vector2(cx, cy - spread),
		SkillData.DIR_DOWN: Vector2(cx, cy + spread),
		SkillData.DIR_LEFT: Vector2(cx - spread, cy),
		SkillData.DIR_RIGHT: Vector2(cx + spread, cy),
	}


func _gui_input(event: InputEvent) -> void:
	if not _is_open:
		return
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed:
			var pads: Dictionary = _get_dpad_centers()
			for dir_key in pads.keys():
				var center: Vector2 = pads[dir_key]
				if t.position.distance_to(center) <= DPAD_RADIUS + 8.0:
					_pressed_dir = int(dir_key)
					_press_flash = 0.14
					direction_pressed.emit(_pressed_dir)
					queue_redraw()
					return
		else:
			_pressed_dir = -1
			queue_redraw()


func _unhandled_key_input(event: InputEvent) -> void:
	if not _is_open:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var k := event as InputEventKey
		var dir: int = -1
		match k.keycode:
			KEY_UP, KEY_W: dir = SkillData.DIR_UP
			KEY_DOWN, KEY_S: dir = SkillData.DIR_DOWN
			KEY_LEFT, KEY_A: dir = SkillData.DIR_LEFT
			KEY_RIGHT, KEY_D: dir = SkillData.DIR_RIGHT
		if dir != -1:
			_pressed_dir = dir
			_press_flash = 0.12
			direction_pressed.emit(dir)
			queue_redraw()


func _process(delta: float) -> void:
	if not _is_open:
		return
	if _crack_flash > 0.0:
		_crack_flash = maxf(0.0, _crack_flash - delta)
	if _press_flash > 0.0:
		_press_flash = maxf(0.0, _press_flash - delta)
		if _press_flash == 0.0:
			_pressed_dir = -1
	if absf(_shake_x) > 0.2:
		_shake_x = -_shake_x * 0.72
	else:
		_shake_x = 0.0
	queue_redraw()


func _draw() -> void:
	if not _is_open:
		return
	var dim_color := Color(0.03, 0.03, 0.06, 0.64)
	if _crack_flash > 0.0:
		dim_color = dim_color.lerp(Color(0.55, 0.08, 0.14, 0.72), minf(1.0, _crack_flash))
	draw_rect(Rect2(Vector2.ZERO, size), dim_color)

	var cx: float = size.x * 0.5 + _shake_x
	var cy: float = 152.0
	var font := ThemeDB.fallback_font

	# Header + dãy mũi tên mục tiêu kiểu Helldivers Stratagem
	draw_string(font, Vector2(cx - 120, cy - 52), _title, HORIZONTAL_ALIGNMENT_CENTER, 240, 14, _accent)
	draw_string(font, Vector2(cx - 120, cy - 34), "BẤM ĐÚNG CHUỖI HƯỚNG (100% CHUẨN)", HORIZONTAL_ALIGNMENT_CENTER, 240, 7, Color(0.85, 0.88, 0.96, 0.88))

	var count: int = _combo.size()
	var step_w: float = 42.0 if count <= 4 else 38.0
	var start_x: float = cx - (float(count - 1) * step_w) * 0.5
	var cur_idx: int = combo_matcher.current_index if combo_matcher != null else 0

	for i in range(count):
		var pos := Vector2(start_x + float(i) * step_w, cy)
		var is_done: bool = i < cur_idx
		var is_cur: bool = (i == cur_idx)
		var box_col: Color = _accent if is_done else (Color(1.0, 0.92, 0.45) if is_cur else Color(0.75, 0.78, 0.86))
		if _crack_flash > 0.0 and is_cur:
			box_col = Color(1.0, 0.25, 0.35)
		var half: float = 16.5 if is_cur else 14.0
		draw_rect(Rect2(pos - Vector2(half, half), Vector2(half * 2.0, half * 2.0)), Color(0.08, 0.08, 0.14, 0.92))
		draw_rect(Rect2(pos - Vector2(half, half), Vector2(half * 2.0, half * 2.0)), box_col, false, 2.2 if is_cur else 1.2)
		_draw_arrow(pos, _combo[i], 9.0, box_col)

	# Thanh đếm ngược thời gian thực + vạch mốc 50% PERFECT
	var bar_w: float = 190.0
	var bar_h: float = 8.0
	var bar_pos := Vector2(cx - bar_w * 0.5, cy + 32.0)
	var ratio: float = combo_matcher.get_remaining_ratio() if combo_matcher != null else 0.0
	var errors: int = combo_matcher.errors_used if combo_matcher != null else 0
	var bar_col := Color(1.0, 0.85, 0.28) if (ratio > 0.5 and errors == 0) else (_accent if ratio > 0.2 else Color(1.0, 0.28, 0.35))
	draw_rect(Rect2(bar_pos, Vector2(bar_w, bar_h)), Color(0.12, 0.12, 0.18, 0.95))
	draw_rect(Rect2(bar_pos, Vector2(bar_w * ratio, bar_h)), bar_col)
	draw_line(Vector2(bar_pos.x + bar_w * 0.5, bar_pos.y - 2.0), Vector2(bar_pos.x + bar_w * 0.5, bar_pos.y + bar_h + 2.0), Color.WHITE, 1.5)

	if _max_grace > 0:
		var grace_left: int = combo_matcher.grace_left if combo_matcher != null else 0
		var pip_col := Color(0.45, 0.95, 1.0) if grace_left > 0 else Color(1.0, 0.25, 0.35)
		var txt: String = "NỨT ẤN: CÒN 1 LẦN SAI (-0.3s)" if grace_left > 0 else "ĐÃ NỨT ẤN!"
		draw_rect(Rect2(Vector2(cx - 4, cy + 48.0), Vector2(8, 8)), pip_col)
		draw_string(font, Vector2(cx - 105, cy + 68.0), txt, HORIZONTAL_ALIGNMENT_CENTER, 210, 7, pip_col)

	# 4 nút D-pad tròn ở vùng ngón cái tự nhiên phía dưới
	var pads: Dictionary = _get_dpad_centers()
	for dir_key in pads.keys():
		var dir: int = int(dir_key)
		var c: Vector2 = pads[dir_key]
		var pressed: bool = (_pressed_dir == dir)
		var r: float = DPAD_RADIUS - (2.0 if pressed else 0.0)
		var bg := Color(_accent.r, _accent.g, _accent.b, 0.45) if pressed else Color(0.1, 0.1, 0.17, 0.85)
		var rim := Color.WHITE if pressed else Color(_accent.r, _accent.g, _accent.b, 0.85)
		draw_circle(c, r, bg)
		draw_arc(c, r, 0.0, TAU, 28, rim, 2.0 if pressed else 1.5)
		_draw_arrow(c, dir, 10.0, Color.WHITE if pressed else rim)


func _draw_arrow(center: Vector2, dir: int, r: float, color: Color) -> void:
	var pts := PackedVector2Array()
	match dir:
		SkillData.DIR_UP:
			pts = PackedVector2Array([Vector2(0, -r), Vector2(r * 0.8, r * 0.55), Vector2(-r * 0.8, r * 0.55)])
		SkillData.DIR_DOWN:
			pts = PackedVector2Array([Vector2(0, r), Vector2(r * 0.8, -r * 0.55), Vector2(-r * 0.8, -r * 0.55)])
		SkillData.DIR_LEFT:
			pts = PackedVector2Array([Vector2(-r, 0), Vector2(r * 0.55, -r * 0.8), Vector2(r * 0.55, r * 0.8)])
		SkillData.DIR_RIGHT:
			pts = PackedVector2Array([Vector2(r, 0), Vector2(-r * 0.55, -r * 0.8), Vector2(-r * 0.55, r * 0.8)])
	for i in range(pts.size()):
		pts[i] += center
	draw_colored_polygon(pts, color)
