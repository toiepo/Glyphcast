class_name LobbyToast
extends PanelContainer

var _lbl: Label = null
var _timer: float = 0.0
var _duration: float = 2.0


func _init() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	position = Vector2(110, 40)
	size = Vector2(260, 22)
	z_index = 60
	_set_border(Color(0.133, 0.827, 0.933, 0.88))

	_lbl = Label.new()
	_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lbl.clip_text = true
	_lbl.add_theme_font_size_override("font_size", 7)
	_lbl.add_theme_color_override("font_color", Color(0.98, 0.97, 0.92))
	_lbl.add_theme_constant_override("outline_size", 2)
	add_child(_lbl)


func show_toast(msg: String, accent: Color = Color(0.133, 0.827, 0.933), duration: float = 2.0) -> void:
	_lbl.text = msg
	_set_border(accent)
	_duration = maxf(0.6, duration)
	_timer = _duration
	modulate = Color(1, 1, 1, 1)
	visible = true


func _process(delta: float) -> void:
	if not visible or _timer <= 0.0:
		return
	_timer -= delta
	if _timer <= 0.0:
		visible = false
	elif _timer < 0.45:
		modulate.a = clampf(_timer / 0.45, 0.0, 1.0)


func _set_border(accent: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.051, 0.075, 0.129, 0.92)
	sb.border_color = accent
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 8.0
	sb.content_margin_right = 8.0
	sb.content_margin_top = 2.0
	sb.content_margin_bottom = 2.0
	add_theme_stylebox_override("panel", sb)
