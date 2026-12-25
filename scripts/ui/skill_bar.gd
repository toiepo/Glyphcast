class_name SkillBar
extends Control

# Bố cục cánh cung đúng theo ảnh tham khảo (góc dưới phải màn ngang 480x270):
# - Nút tròn vàng lớn CAST (đánh thường, giữ hoặc chạm để bắn!)
# - 4 nút chiêu tròn nhỏ xếp hình cung 1/4 quanh phía trên-trái của nút CAST
signal attack_hold_changed(is_held: bool)

const CAST_RADIUS: float = 29.0
const SKILL_RADIUS: float = 17.5

var input_enabled: bool = true
var _skills: Array[SkillData] = []
var _cast_center: Vector2 = Vector2(426.0, 214.0)
var _skill_centers: Array[Vector2] = [
	Vector2(360.0, 232.0),
	Vector2(366.0, 188.0),
	Vector2(394.0, 152.0),
	Vector2(438.0, 146.0),
]
var _cooldowns: Dictionary = {}
var _icon_cache: Dictionary = {}
var _current_mana: float = 100.0
var _attack_touch_id: int = -1
var _pressed_skill_idx: int = -1
var _pulse_time: float = 0.0


func _ready() -> void:
	PixelUiTheme.apply_to_tree(self)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	EventBus.loadout_preset_changed.connect(func(_n): _load_equipped())
	EventBus.skill_cooldown_started.connect(_on_cooldown_started)
	EventBus.player_stats_changed.connect(_on_player_stats)
	EventBus.overcharge_changed.connect(func(_a): queue_redraw())
	_load_equipped()


func _load_equipped() -> void:
	_skills = GameState.get_equipped_skills()
	queue_redraw()


func is_skill_ready(skill: SkillData) -> bool:
	if skill == null:
		return false
	if float(_cooldowns.get(skill.id, 0.0)) > 0.0:
		return false
	var free_mana: bool = GameState.is_overcharge_active() and skill.id == &"cinder_meteor" and float(GameState.perk_mods.get("overcharge_free_mana", 0.0)) > 0.0
	return free_mana or _current_mana >= skill.mana_cost


func force_release_attack() -> void:
	if _attack_touch_id != -1:
		_attack_touch_id = -1
		attack_hold_changed.emit(false)
	_pressed_skill_idx = -1
	queue_redraw()


func _on_player_stats(_hp: float, _max_hp: float, mana: float, _max_mana: float) -> void:
	_current_mana = mana


func _on_cooldown_started(skill_id: StringName, duration: float) -> void:
	_cooldowns[skill_id] = duration


func _process(delta: float) -> void:
	_pulse_time += delta * 3.0
	for k in _cooldowns.keys():
		var v: float = float(_cooldowns[k])
		if v > 0.0:
			_cooldowns[k] = maxf(0.0, v - delta)
	queue_redraw()


func _input(event: InputEvent) -> void:
	if not visible or not input_enabled:
		if _attack_touch_id != -1:
			force_release_attack()
		return

	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed:
			# Ưu tiên nút lớn CAST (đánh thường — chạm/giữ để bắn liên tục)
			if t.position.distance_to(_cast_center) <= CAST_RADIUS + 6.0:
				_attack_touch_id = t.index
				attack_hold_changed.emit(true)
				queue_redraw()
				return
			# 4 nút chiêu tròn xếp cánh cung
			for i in range(mini(_skills.size(), _skill_centers.size())):
				if t.position.distance_to(_skill_centers[i]) <= SKILL_RADIUS + 5.0:
					_pressed_skill_idx = i
					if is_skill_ready(_skills[i]):
						EventBus.skill_cast_requested.emit(_skills[i])
					queue_redraw()
					return
		else:
			if t.index == _attack_touch_id:
				_attack_touch_id = -1
				attack_hold_changed.emit(false)
				queue_redraw()
			elif _pressed_skill_idx != -1:
				_pressed_skill_idx = -1
				queue_redraw()


func _draw() -> void:
	var font := ThemeDB.fallback_font

	# 4 nút chiêu tròn theo cung quạt (đúng bố cục ảnh tham khảo)
	for i in range(mini(_skills.size(), _skill_centers.size())):
		var s: SkillData = _skills[i]
		var c: Vector2 = _skill_centers[i]
		var cd_rem: float = float(_cooldowns.get(s.id, 0.0))
		var ready: bool = is_skill_ready(s)
		var over_cinder: bool = (GameState.is_overcharge_active() and s.id == &"cinder_meteor")
		var r: float = SKILL_RADIUS - (1.5 if _pressed_skill_idx == i else 0.0)
		var col: Color = Color(1.0, 0.9, 0.3) if over_cinder else s.accent_color

		# Crisp notched pixel octagon skill medallion frame
		_draw_octagon(c, r + 2.0, Color(0.06, 0.05, 0.11, 0.96), Color(0.76, 0.62, 0.28, 0.72 if ready else 0.25), 1.0)
		_draw_octagon(c, r, Color(0.08, 0.07, 0.14, 0.85 if ready else 0.45), Color(col.r, col.g, col.b, 0.98 if ready else 0.38), 2.0 if over_cinder else 1.5)
		var icon_path: String = "res://assets/sprites/skill_%s.png" % String(s.id)
		if not _icon_cache.has(s.id) and ResourceLoader.exists(icon_path):
			_icon_cache[s.id] = load(icon_path) as Texture2D
		var tex := _icon_cache.get(s.id) as Texture2D
		if tex != null:
			var t_col := Color(1, 1, 1, 0.98 if ready else 0.36)
			draw_texture_rect(tex, Rect2((c - Vector2(r - 3.0, r - 3.0)).round(), Vector2((r - 3.0) * 2.0, (r - 3.0) * 2.0).round()), false, t_col)
		else:
			draw_string(font, Vector2(c.x - 16, c.y + 1), s.short_label, HORIZONTAL_ALIGNMENT_CENTER, 32, 6, Color(1, 1, 1, 0.95 if ready else 0.4))

		if cd_rem <= 0.0:
			var mp_str: String = "%d" % int(round(s.mana_cost))
			var mp_rect := Rect2((c + Vector2(-8, r - 5.0)).round(), Vector2(16, 10))
			draw_rect(mp_rect, Color(0.04, 0.05, 0.11, 0.96))
			draw_rect(mp_rect, Color(0.84, 0.68, 0.3, 0.9), false, 1.0)
			draw_string_outline(font, mp_rect.position + Vector2(0, 8), mp_str, HORIZONTAL_ALIGNMENT_CENTER, 16, 7, 2, Color(0.02, 0.02, 0.05, 1.0))
			draw_string(font, mp_rect.position + Vector2(0, 8), mp_str, HORIZONTAL_ALIGNMENT_CENTER, 16, 7, Color(0.68, 0.96, 1.0) if ready else Color(0.85, 0.62, 0.66))

		if cd_rem > 0.0:
			_draw_radial_cd(c, r - 1.0, clampf(cd_rem / maxf(0.5, s.cooldown_sec), 0.0, 1.0), Color(0.03, 0.03, 0.06, 0.78))
			draw_string_outline(font, Vector2(c.x - 16, c.y + 4), "%.1f" % cd_rem, HORIZONTAL_ALIGNMENT_CENTER, 32, 9, 2, Color(0.02, 0.02, 0.05, 1.0))
			draw_string(font, Vector2(c.x - 16, c.y + 4), "%.1f" % cd_rem, HORIZONTAL_ALIGNMENT_CENTER, 32, 9, Color.WHITE)

	# Nút vàng đồng lớn CAST (ĐÁNH THƯỜNG) dạng bát giác pixel cổ tự
	var held: bool = (_attack_touch_id != -1)
	var cr: float = CAST_RADIUS - (2.0 if held else 0.0)
	var gold := Color(1.0, 0.84, 0.28)
	var bronze := Color(0.68, 0.48, 0.18)
	var glow_pulse: float = 0.14 + 0.08 * sin(_pulse_time)
	_draw_octagon(_cast_center, cr + 4.5, Color(1.0, 0.76, 0.22, 0.28 if held else glow_pulse), Color(0, 0, 0, 0), 0.0)
	_draw_octagon(_cast_center, cr + 2.0, Color(0.11, 0.08, 0.04, 0.96), bronze, 1.5)
	_draw_octagon(_cast_center, cr, Color(0.24, 0.17, 0.05, 0.96 if held else 0.9), gold if not held else Color.WHITE, 2.0)
	for k in range(4):
		var a: float = PI * 0.5 * float(k)
		var dv: Vector2 = (_cast_center + Vector2(cos(a), sin(a)) * (cr + 2.0)).round()
		draw_rect(Rect2(dv - Vector2(2, 2), Vector2(4, 4)), gold)
		draw_rect(Rect2(dv - Vector2(1, 1), Vector2(2, 2)), Color(0.45, 0.95, 0.92))
	_draw_octagon(_cast_center, cr - 5.0, Color(0, 0, 0, 0), Color(gold.r, gold.g, gold.b, 0.55), 1.0)
	draw_string_outline(font, Vector2(_cast_center.x - 24, _cast_center.y + 2), "CAST", HORIZONTAL_ALIGNMENT_CENTER, 48, 11, 2, Color(0.05, 0.03, 0.02, 1.0))
	draw_string(font, Vector2(_cast_center.x - 24, _cast_center.y + 2), "CAST", HORIZONTAL_ALIGNMENT_CENTER, 48, 11, Color(1.0, 0.98, 0.88))
	draw_string_outline(font, Vector2(_cast_center.x - 24, _cast_center.y + 13), "ĐÁNH", HORIZONTAL_ALIGNMENT_CENTER, 48, 7, 2, Color(0.05, 0.03, 0.02, 1.0))
	draw_string(font, Vector2(_cast_center.x - 24, _cast_center.y + 13), "ĐÁNH", HORIZONTAL_ALIGNMENT_CENTER, 48, 7, Color(gold.r, gold.g, gold.b, 0.98))


func _draw_radial_cd(center: Vector2, radius: float, ratio: float, color: Color) -> void:
	if ratio <= 0.01:
		return
	var steps: int = maxi(3, int(round(ratio * 24.0)))
	var pts := PackedVector2Array()
	pts.append(center)
	var start_a: float = -PI * 0.5
	var end_a: float = start_a + TAU * ratio
	for i in range(steps + 1):
		var a: float = lerpf(start_a, end_a, float(i) / float(steps))
		pts.append(center + Vector2(cos(a), sin(a)) * radius)
	draw_colored_polygon(pts, color)


func _draw_octagon(center: Vector2, radius: float, fill: Color, border: Color, border_w: float) -> void:
	var k: float = radius * 0.42
	var cx: float = roundf(center.x)
	var cy: float = roundf(center.y)
	var r: float = roundf(radius)
	var pts := PackedVector2Array([
		Vector2(cx - k, cy - r), Vector2(cx + k, cy - r),
		Vector2(cx + r, cy - k), Vector2(cx + r, cy + k),
		Vector2(cx + k, cy + r), Vector2(cx - k, cy + r),
		Vector2(cx - r, cy + k), Vector2(cx - r, cy - k),
	])
	if fill.a > 0.01:
		draw_colored_polygon(pts, fill)
	if border.a > 0.01 and border_w > 0.0:
		draw_polyline(pts + PackedVector2Array([pts[0]]), border, border_w)
