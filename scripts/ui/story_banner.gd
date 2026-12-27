class_name StoryBanner
extends Control

signal story_closed

var _active: bool = false
var _blocking: bool = false
var _speaker: String = ""
var _full_text: String = ""
var _shown_chars: float = 0.0
var _accent: Color = Color.CYAN
var _auto_hide_timer: float = 0.0
var _portrait_cache: Dictionary = {}


func _ready() -> void:
	PixelUiTheme.apply_to_tree(self)
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	if size.x <= 0.0 or size.y <= 0.0:
		position = Vector2.ZERO
		size = Vector2(480, 270)


func show_line(speaker: String, text: String, accent: Color, blocking: bool) -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		position = Vector2.ZERO
		size = Vector2(480, 270)
	_speaker = speaker
	_full_text = text
	_accent = accent
	_blocking = blocking
	_shown_chars = 0.0
	_auto_hide_timer = 3.8 if not blocking else 0.0
	_active = true
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP if blocking else Control.MOUSE_FILTER_IGNORE
	queue_redraw()


func close_now() -> void:
	if not _active:
		return
	_active = false
	_blocking = false
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	story_closed.emit()


func _process(delta: float) -> void:
	if not _active:
		return
	if _shown_chars < float(_full_text.length()):
		_shown_chars = minf(float(_full_text.length()), _shown_chars + delta * 46.0)
		queue_redraw()
	elif not _blocking:
		_auto_hide_timer -= delta
		if _auto_hide_timer <= 0.0:
			close_now()


func _gui_input(event: InputEvent) -> void:
	if not _active or not _blocking:
		return
	if event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		_advance_or_close()
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		_advance_or_close()


func _unhandled_key_input(event: InputEvent) -> void:
	if not _active or not _blocking:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var k := event as InputEventKey
		if k.keycode == KEY_SPACE or k.keycode == KEY_ENTER or k.keycode == KEY_ESCAPE:
			_advance_or_close()


func _advance_or_close() -> void:
	if _shown_chars < float(_full_text.length()):
		_shown_chars = float(_full_text.length())
		queue_redraw()
	else:
		close_now()


func _draw() -> void:
	if not _active:
		return
	var font := ThemeDB.fallback_font
	var visible_text: String = _full_text.substr(0, int(_shown_chars))

	if _blocking:
		# Cinematic letterbox bars (top + bottom) with centered speaker & subtitle
		draw_rect(Rect2(0.0, 0.0, size.x, 22.0), Color(0.02, 0.02, 0.04, 0.96))
		draw_line(Vector2(0.0, 22.0), Vector2(size.x, 22.0), Color(0.95, 0.80, 0.36, 0.55), 1.0)
		var bar_y: float = size.y - 56.0
		draw_rect(Rect2(0.0, bar_y, size.x, 56.0), Color(0.02, 0.02, 0.04, 0.96))
		draw_line(Vector2(0.0, bar_y), Vector2(size.x, bar_y), Color(_accent.r, _accent.g, _accent.b, 0.82), 1.2)

		var portrait := Rect2(Vector2(14.0, bar_y + 8.0), Vector2(40.0, 40.0))
		PixelUiTheme.draw_pixel_box(self, portrait, Color(0.05, 0.05, 0.09, 1.0), _accent, Color(1.0, 0.88, 0.48))
		var ptex: Texture2D = _get_portrait_for_speaker(_speaker)
		if ptex != null:
			draw_texture_rect(ptex, portrait.grow(-2.0), false)

		var text_x: float = portrait.end.x + 12.0
		var text_w: float = size.x - text_x - 20.0
		draw_string_outline(font, Vector2(text_x, bar_y + 15.0), _speaker.to_upper(), HORIZONTAL_ALIGNMENT_CENTER, text_w, 9, 2, Color(0.0, 0.0, 0.0, 1.0))
		draw_string(font, Vector2(text_x, bar_y + 15.0), _speaker.to_upper(), HORIZONTAL_ALIGNMENT_CENTER, text_w, 9, Color(1.0, 0.88, 0.42))
		draw_multiline_string(font, Vector2(text_x, bar_y + 28.0), visible_text, HORIZONTAL_ALIGNMENT_CENTER, text_w, 8, -1, Color(1.0, 0.98, 0.94))

		if _shown_chars >= float(_full_text.length()):
			draw_string_outline(font, Vector2(0.0, size.y - 6.0), "Chạm để tiếp tục ▶", HORIZONTAL_ALIGNMENT_RIGHT, size.x - 10.0, 7, 2, Color(0.0, 0.0, 0.0, 1.0))
			draw_string(font, Vector2(0.0, size.y - 6.0), "Chạm để tiếp tục ▶", HORIZONTAL_ALIGNMENT_RIGHT, size.x - 10.0, 7, Color(1.0, 0.92, 0.48))
		return

	var box_h: float = 44.0
	var box_w: float = minf(size.x - 44.0, 368.0)
	var box_x: float = (size.x - box_w) * 0.5
	var box := Rect2(box_x, 38.0, box_w, box_h)
	PixelUiTheme.draw_pixel_box(self, box, Color(0.08, 0.07, 0.14, 0.94), Color(_accent.r, _accent.g, _accent.b, 0.90), Color(0.95, 0.82, 0.4, 0.88))

	var portrait_s := Rect2(box.position + Vector2(6, 6), Vector2(32, 32))
	PixelUiTheme.draw_pixel_box(self, portrait_s, Color(0.04, 0.04, 0.08, 1.0), _accent, Color(1.0, 0.88, 0.48))
	var ptex_s: Texture2D = _get_portrait_for_speaker(_speaker)
	if ptex_s != null:
		draw_texture_rect(ptex_s, portrait_s.grow(-2.0), false)
	else:
		draw_rect(portrait_s.grow(-5.0), Color(_accent.r, _accent.g, _accent.b, 0.25))

	var sx: float = portrait_s.end.x + 8.0
	var sw: float = box.end.x - sx - 8.0
	draw_string_outline(font, Vector2(sx, box.position.y + 15.0), _speaker, HORIZONTAL_ALIGNMENT_LEFT, sw, 9, 2, Color(0.03, 0.025, 0.06, 1.0))
	draw_string(font, Vector2(sx, box.position.y + 15.0), _speaker, HORIZONTAL_ALIGNMENT_LEFT, sw, 9, _accent)
	draw_multiline_string(font, Vector2(sx, box.position.y + 28.0), visible_text, HORIZONTAL_ALIGNMENT_LEFT, sw, 8, -1, Color(1.0, 0.98, 0.95))


func _get_portrait_for_speaker(speaker: String) -> Texture2D:
	var key: String = ""
	if speaker.contains("Mang Ấn"):
		key = "runebreaker"
	elif speaker.contains("Hậu Duệ Thép"):
		key = "iron_paladin"
	elif speaker.contains("Gác Bắc"):
		key = "frost_stalker"
	elif speaker.contains("Lãng Kiếm Khách"):
		key = "sword_master"
	elif speaker.contains("Xạ Thủ Rừng Cổ"):
		key = "sylvan_ranger"
	elif speaker.contains("Iron Warden"):
		key = "iron_warden"
	elif speaker.contains("Malakor") or speaker.contains("Archlich"):
		key = "archlich"
	if key.is_empty():
		return null
	if _portrait_cache.has(key):
		return _portrait_cache[key] as Texture2D
	var tex: Texture2D = ProceduralSpriteCache.get_portrait(key)
	_portrait_cache[key] = tex
	return tex
