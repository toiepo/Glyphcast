class_name BossIntroPopup
extends Control

signal intro_closed

var _active: bool = false
var _title: String = ""
var _subtitle: String = ""
var _quote: String = ""
var _accent: Color = Color(1.0, 0.35, 0.42)
var _portrait_tex: Texture2D = null
var _portrait_cache: Dictionary = {}
var _anim_t: float = 0.0


func _ready() -> void:
	PixelUiTheme.apply_to_tree(self)
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	position = Vector2.ZERO
	size = Vector2(480, 270)


func show_boss(boss_key: String, title: String, subtitle: String, quote: String, accent: Color) -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		position = Vector2.ZERO
		size = Vector2(480, 270)
	_title = title
	_subtitle = subtitle
	_quote = quote
	_accent = accent
	_anim_t = 0.0
	if not _portrait_cache.has(boss_key):
		var path: String = "res://assets/portraits/portrait_%s.png" % boss_key
		_portrait_cache[boss_key] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	_portrait_tex = _portrait_cache[boss_key] as Texture2D
	_active = true
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	queue_redraw()


func close_now() -> void:
	if not _active:
		return
	_active = false
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	intro_closed.emit()


func _process(delta: float) -> void:
	if not _active:
		return
	_anim_t += delta
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if not _active:
		return
	if event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		close_now()
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		close_now()


func _unhandled_key_input(event: InputEvent) -> void:
	if not _active:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var k := event as InputEventKey
		if k.keycode == KEY_SPACE or k.keycode == KEY_ENTER or k.keycode == KEY_ESCAPE:
			close_now()


func _draw() -> void:
	if not _active:
		return
	var view_sz: Vector2 = size if (size.x > 10.0 and size.y > 10.0) else Vector2(480.0, 270.0)
	var fade: float = clampf(_anim_t / 0.22, 0.0, 1.0)
	draw_rect(Rect2(Vector2.ZERO, view_sz), Color(0.02, 0.015, 0.04, 0.72 * fade))

	var card_w: float = 368.0
	var card_h: float = 126.0
	var cx: float = (view_sz.x - card_w) * 0.5
	var cy: float = (view_sz.y - card_h) * 0.5 + (1.0 - fade) * 14.0
	var card := Rect2(cx, cy, card_w, card_h)

	# Notched Pixel Art Dark Fantasy card
	var gold := Color(0.92, 0.76, 0.34, fade)
	PixelUiTheme.draw_pixel_box(self, card, Color(0.085, 0.065, 0.135, 0.97 * fade), Color(_accent.r, _accent.g, _accent.b, 0.95 * fade), gold)

	# 88x88 3/4 Boss Portrait in pixel notched bezel
	var pr := Rect2(card.position + Vector2(14, 19), Vector2(88, 88))
	PixelUiTheme.draw_pixel_box(self, pr, Color(0.03, 0.025, 0.06, fade), Color(_accent.r, _accent.g, _accent.b, 0.85 * fade), gold)
	if _portrait_tex != null:
		draw_texture_rect(_portrait_tex, pr.grow(-2.0), false, Color(1, 1, 1, fade))

	# Typography
	var font := ThemeDB.fallback_font
	var tx: float = pr.end.x + 14.0
	var tw: float = card.end.x - tx - 14.0

	var pill := Rect2(Vector2(tx, card.position.y + 14.0), Vector2(88, 14))
	draw_rect(pill, Color(_accent.r * 0.35, _accent.g * 0.2, _accent.b * 0.25, 0.94 * fade))
	draw_rect(pill, Color(_accent.r, _accent.g, _accent.b, 0.92 * fade), false, 1.0)
	draw_string_outline(font, pill.position + Vector2(0, 10.5), "CẢNH BÁO BOSS", HORIZONTAL_ALIGNMENT_CENTER, pill.size.x, 8, 2, Color(0.03, 0.02, 0.06, fade))
	draw_string(font, pill.position + Vector2(0, 10.5), "CẢNH BÁO BOSS", HORIZONTAL_ALIGNMENT_CENTER, pill.size.x, 8, Color(1, 0.97, 0.88, fade))

	draw_string_outline(font, Vector2(tx, card.position.y + 44.0), _title, HORIZONTAL_ALIGNMENT_LEFT, tw, 13, 2, Color(0.03, 0.02, 0.06, fade))
	draw_string(font, Vector2(tx, card.position.y + 44.0), _title, HORIZONTAL_ALIGNMENT_LEFT, tw, 13, Color(_accent.r, _accent.g, _accent.b, fade))
	draw_string_outline(font, Vector2(tx, card.position.y + 57.0), _subtitle, HORIZONTAL_ALIGNMENT_LEFT, tw, 9, 2, Color(0.03, 0.02, 0.06, fade))
	draw_string(font, Vector2(tx, card.position.y + 57.0), _subtitle, HORIZONTAL_ALIGNMENT_LEFT, tw, 9, Color(0.98, 0.92, 0.68, fade))
	draw_line(Vector2(tx, card.position.y + 64.0), Vector2(card.end.x - 16.0, card.position.y + 64.0), Color(gold.r, gold.g, gold.b, 0.55 * fade), 1.0)
	draw_multiline_string(font, Vector2(tx, card.position.y + 78.0), _quote, HORIZONTAL_ALIGNMENT_LEFT, tw, 9, -1, Color(0.98, 0.98, 1.0, fade))

	var pulse: float = 0.65 + 0.35 * sin(_anim_t * 5.0)
	draw_string_outline(font, Vector2(tx, card.end.y - 12.0), "Chạm để nghênh chiến ⚔", HORIZONTAL_ALIGNMENT_RIGHT, tw, 8, 2, Color(0.03, 0.02, 0.06, fade * pulse))
	draw_string(font, Vector2(tx, card.end.y - 12.0), "Chạm để nghênh chiến ⚔", HORIZONTAL_ALIGNMENT_RIGHT, tw, 8, Color(1.0, 0.92, 0.5, fade * pulse))
