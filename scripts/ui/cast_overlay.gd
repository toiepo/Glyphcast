class_name CastOverlay
extends Control

signal direction_pressed(dir: int)

const DPAD_RADIUS: float = 20.0
const DIR_UP: int = 0
const DIR_DOWN: int = 1
const DIR_LEFT: int = 2
const DIR_RIGHT: int = 3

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
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	position = Vector2.ZERO
	size = Vector2(480, 270)


func open(title: String, accent: Color, combo: PackedInt32Array, max_grace: int) -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		position = Vector2.ZERO
		size = Vector2(480, 270)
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
	var view_sz: Vector2 = size if (size.x > 10.0 and size.y > 10.0) else Vector2(480.0, 270.0)
	var cx: float = view_sz.x * 0.5
	var cy: float = view_sz.y - 72.0
	var spread: float = 42.0
	return {
		DIR_UP: Vector2(cx, cy - spread),
		DIR_DOWN: Vector2(cx, cy + spread),
		DIR_LEFT: Vector2(cx - spread, cy),
		DIR_RIGHT: Vector2(cx + spread, cy),
	}


func _gui_input(event: InputEvent) -> void:
	if not _is_open:
		return
	var tap_pos := Vector2.ZERO
	var is_press := false
	var is_release := false
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		tap_pos = t.position
		is_press = t.pressed
		is_release = not t.pressed
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			tap_pos = mb.position
			is_press = mb.pressed
			is_release = not mb.pressed
	else:
		return

	if is_press:
		var pads: Dictionary = _get_dpad_centers()
		for dir_key in pads.keys():
			var center: Vector2 = pads[dir_key]
			if tap_pos.distance_to(center) <= DPAD_RADIUS + 6.0:
				_pressed_dir = int(dir_key)
				_press_flash = 0.14
				direction_pressed.emit(_pressed_dir)
				queue_redraw()
				return
	elif is_release:
		_pressed_dir = -1
		queue_redraw()


func _unhandled_key_input(event: InputEvent) -> void:
	if not _is_open:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var k := event as InputEventKey
		var dir: int = -1
		match k.keycode:
			KEY_UP, KEY_W: dir = DIR_UP
			KEY_DOWN, KEY_S: dir = DIR_DOWN
			KEY_LEFT, KEY_A: dir = DIR_LEFT
			KEY_RIGHT, KEY_D: dir = DIR_RIGHT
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
	var view_sz: Vector2 = size if (size.x > 10.0 and size.y > 10.0) else Vector2(480.0, 270.0)
	var dim_color := Color(0.03, 0.03, 0.06, 0.68)
	if _crack_flash > 0.0:
		dim_color = dim_color.lerp(Color(0.55, 0.08, 0.14, 0.75), minf(1.0, _crack_flash))
	draw_rect(Rect2(Vector2.ZERO, view_sz), dim_color)

	var cx: float = view_sz.x * 0.5 + _shake_x
	var font := ThemeDB.fallback_font

	# Upper band (y=12..124) completely clear of D-pad (y>=136)
	var card_rect := Rect2(cx - 128.0, 12.0, 256.0, 114.0 if _max_grace > 0 else 96.0)
	PixelUiTheme.draw_pixel_box(self, card_rect, Color(0.07, 0.06, 0.12, 0.92), _accent, Color(0.95, 0.82, 0.4, 0.85))

	draw_string_outline(font, Vector2(cx - 120, 30.0), _title, HORIZONTAL_ALIGNMENT_CENTER, 240, 12, 2, Color(0.03, 0.02, 0.06, 1.0))
	draw_string(font, Vector2(cx - 120, 30.0), _title, HORIZONTAL_ALIGNMENT_CENTER, 240, 12, _accent)
	draw_string_outline(font, Vector2(cx - 120, 44.0), "BẤM ĐÚNG CHUỖI HƯỚNG (100% CHUẨN)", HORIZONTAL_ALIGNMENT_CENTER, 240, 8, 2, Color(0.03, 0.02, 0.06, 1.0))
	draw_string(font, Vector2(cx - 120, 44.0), "BẤM ĐÚNG CHUỖI HƯỚNG (100% CHUẨN)", HORIZONTAL_ALIGNMENT_CENTER, 240, 8, Color(0.96, 0.97, 1.0, 0.95))

	var count: int = _combo.size()
	var step_w: float = 40.0 if count <= 4 else 36.0
	var start_x: float = cx - (float(count - 1) * step_w) * 0.5
	var cur_idx: int = combo_matcher.current_index if combo_matcher != null else 0
	var combo_y: float = 70.0

	for i in range(count):
		var pos := Vector2(start_x + float(i) * step_w, combo_y)
		var is_done: bool = i < cur_idx
		var is_cur: bool = (i == cur_idx)
		var box_col: Color = _accent if is_done else (Color(1.0, 0.92, 0.45) if is_cur else Color(0.75, 0.78, 0.86))
		if _crack_flash > 0.0 and is_cur:
			box_col = Color(1.0, 0.25, 0.35)
		var half: float = 15.0 if is_cur else 13.0
		draw_rect(Rect2(pos - Vector2(half, half), Vector2(half * 2.0, half * 2.0)), Color(0.08, 0.08, 0.14, 0.94))
		draw_rect(Rect2(pos - Vector2(half, half), Vector2(half * 2.0, half * 2.0)), box_col, false, 2.0 if is_cur else 1.2)
		_draw_arrow(pos, _combo[i], 8.5, box_col)

	# Countdown bar + 50% PERFECT marker
	var bar_w: float = 190.0
	var bar_h: float = 7.0
	var bar_pos := Vector2(cx - bar_w * 0.5, 93.0)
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
		draw_rect(Rect2(Vector2(cx - 102, 108.0), Vector2(6, 6)), pip_col)
		draw_string_outline(font, Vector2(cx - 94, 118.0), txt, HORIZONTAL_ALIGNMENT_CENTER, 196, 8, 2, Color(0.03, 0.02, 0.06, 1.0))
		draw_string(font, Vector2(cx - 94, 118.0), txt, HORIZONTAL_ALIGNMENT_CENTER, 196, 8, pip_col)

	# 4 D-pad buttons in lower thumb band (y=136..260), zero overlap with prompt card
	var pads: Dictionary = _get_dpad_centers()
	for dir_key in pads.keys():
		var dir: int = int(dir_key)
		var c: Vector2 = pads[dir_key]
		var pressed: bool = (_pressed_dir == dir)
		var r: float = DPAD_RADIUS - (2.0 if pressed else 0.0)
		var bg := Color(_accent.r, _accent.g, _accent.b, 0.45) if pressed else Color(0.1, 0.1, 0.17, 0.88)
		var rim := Color.WHITE if pressed else Color(_accent.r, _accent.g, _accent.b, 0.88)
		draw_circle(c, r, bg)
		draw_arc(c, r, 0.0, TAU, 28, rim, 2.0 if pressed else 1.5)
		_draw_arrow(c, dir, 8.5, Color.WHITE if pressed else rim)


func _draw_arrow(center: Vector2, dir: int, r: float, color: Color) -> void:
	var pts := PackedVector2Array()
	match dir:
		DIR_UP:
			pts = PackedVector2Array([Vector2(0, -r), Vector2(r * 0.8, r * 0.55), Vector2(-r * 0.8, r * 0.55)])
		DIR_DOWN:
			pts = PackedVector2Array([Vector2(0, r), Vector2(r * 0.8, -r * 0.55), Vector2(-r * 0.8, -r * 0.55)])
		DIR_LEFT:
			pts = PackedVector2Array([Vector2(-r, 0), Vector2(r * 0.55, -r * 0.8), Vector2(r * 0.55, r * 0.8)])
		DIR_RIGHT:
			pts = PackedVector2Array([Vector2(r, 0), Vector2(-r * 0.55, -r * 0.8), Vector2(-r * 0.55, r * 0.8)])
	for i in range(pts.size()):
		pts[i] += center
	draw_colored_polygon(pts, color)
