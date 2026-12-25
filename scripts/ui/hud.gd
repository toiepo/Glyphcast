class_name Hud
extends Control

const COL_METAL_BG := Color(0.085, 0.075, 0.14, 0.94)
const COL_GOLD := Color(0.88, 0.72, 0.3, 1.0)
const COL_GOLD_DIM := Color(0.56, 0.44, 0.2, 0.85)
const COL_TEAL := Color(0.3, 0.88, 0.82, 0.9)
const COL_CRIMSON := Color(0.92, 0.28, 0.38, 1.0)

@onready var hp_bar: ColorRect = $TopBar/HpBg/HpFill
@onready var hp_label: Label = $TopBar/HpBg/HpText
@onready var mana_bar: ColorRect = $TopBar/ManaBg/ManaFill
@onready var mana_label: Label = $TopBar/ManaBg/ManaText
@onready var gold_label: Label = $TopBar/GoldLabel
@onready var wave_label: Label = $SubBar/WaveLabel
@onready var badge_label: Label = $SubBar/BadgeLabel
@onready var preset_btn: Button = $SubBar/PresetBtn
@onready var reset_btn: Button = $SubBar/ResetBtn
@onready var boss_box: Control = $BossBar
@onready var boss_fill: ColorRect = $BossBar/BossFill
@onready var boss_label: Label = $BossBar/BossLabel

var _max_hp_w: float = 114.0
var _max_mana_w: float = 98.0
var _max_boss_w: float = 220.0
var _overcharge_on: bool = false
var _glyphs: int = 0
var _portrait_tex: Texture2D = null
var _portrait_cache: Dictionary = {}
var _hp_ratio: float = 1.0
var _danger_pulse: float = 0.0


func _ready() -> void:
	PixelUiTheme.apply_to_tree(self)
	_apply_safe_area_top()
	_layout_dark_fantasy_bars()

	EventBus.player_stats_changed.connect(_on_player_stats)
	EventBus.gold_changed.connect(_on_gold_changed)
	EventBus.wave_progressed.connect(_on_wave_progressed)
	EventBus.boss_hp_changed.connect(_on_boss_hp)
	EventBus.overcharge_changed.connect(_on_overcharge)
	EventBus.glyph_charges_changed.connect(_on_glyphs)
	EventBus.loadout_preset_changed.connect(_on_preset_changed)

	preset_btn.pressed.connect(GameState.toggle_preset)
	reset_btn.text = "||"
	reset_btn.pressed.connect(_on_pause_pressed)
	var retry_btn := get_node_or_null("../../ModalLayer/ResultPanel/VBox/RetryBtn") as Button
	var endless_btn := get_node_or_null("../../ModalLayer/ResultPanel/VBox/EndlessBtn") as Button
	if retry_btn != null:
		retry_btn.pressed.connect(_on_reset_pressed)
	if endless_btn != null:
		endless_btn.pressed.connect(_on_endless_pressed)

	_on_preset_changed(GameState.get_preset_name())
	_refresh_badges()
	boss_box.visible = false
	queue_redraw()


func _layout_dark_fantasy_bars() -> void:
	var hp_bg := get_node_or_null("TopBar/HpBg") as ColorRect
	var mp_bg := get_node_or_null("TopBar/ManaBg") as ColorRect
	if hp_bg != null:
		hp_bg.offset_left = 36.0
		hp_bg.offset_top = 6.0
		hp_bg.offset_right = 150.0
		hp_bg.offset_bottom = 16.0
		hp_bg.color = Color(0.11, 0.06, 0.09, 0.96)
		hp_label.offset_right = _max_hp_w
	if mp_bg != null:
		mp_bg.offset_left = 36.0
		mp_bg.offset_top = 18.0
		mp_bg.offset_right = 134.0
		mp_bg.offset_bottom = 27.0
		mp_bg.color = Color(0.06, 0.09, 0.16, 0.96)
		mana_label.offset_right = _max_mana_w
	if gold_label != null:
		gold_label.offset_left = 338.0
		gold_label.offset_top = 5.0
		gold_label.offset_right = 400.0
		gold_label.offset_bottom = 24.0
		gold_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _style_buttons() -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = COL_METAL_BG
	normal.border_color = COL_GOLD_DIM
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(3)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.18, 0.15, 0.26, 0.98)
	pressed.border_color = COL_GOLD
	for btn in [preset_btn, reset_btn]:
		btn.add_theme_stylebox_override("normal", normal)
		btn.add_theme_stylebox_override("hover", pressed)
		btn.add_theme_stylebox_override("pressed", pressed)
		btn.add_theme_color_override("font_color", Color(1.0, 0.92, 0.65))


func _apply_safe_area_top() -> void:
	var safe: Rect2i = DisplayServer.get_display_safe_area()
	var win_size: Vector2i = DisplayServer.window_get_size()
	if win_size.y > 0 and safe.position.y > 0:
		var scale_y: float = 270.0 / float(win_size.y)
		offset_top = clampf(float(safe.position.y) * scale_y, 0.0, 18.0)


func _process(delta: float) -> void:
	if _hp_ratio < 0.28 or GameState.kill_combo >= 3:
		_danger_pulse += delta * 6.0
		queue_redraw()


func _on_player_stats(hp: float, max_hp: float, mana: float, max_mana: float) -> void:
	_hp_ratio = clampf(hp / maxf(1.0, max_hp), 0.0, 1.0)
	var mana_ratio: float = clampf(mana / maxf(1.0, max_mana), 0.0, 1.0)
	hp_bar.size.x = _max_hp_w * _hp_ratio
	mana_bar.size.x = _max_mana_w * mana_ratio
	hp_label.text = "HP %d/%d" % [int(ceil(hp)), int(round(max_hp))]
	mana_label.text = "MP %d/%d" % [int(floor(mana)), int(round(max_mana))]


func _on_gold_changed(total: int) -> void:
	gold_label.text = "V:%d" % total


func _on_wave_progressed(wave_idx: int, total_waves: int, is_endless: bool) -> void:
	if is_endless:
		wave_label.text = "ENDLESS W%d" % wave_idx
	else:
		wave_label.text = "WAVE %d/%d" % [wave_idx, total_waves]


func _on_boss_hp(boss_name: String, hp: float, max_hp: float, vis: bool) -> void:
	boss_box.visible = vis
	if vis:
		boss_fill.size.x = _max_boss_w * clampf(hp / maxf(1.0, max_hp), 0.0, 1.0)
		boss_label.text = "%s (%d)" % [boss_name, int(ceil(hp))]
	queue_redraw()


func _on_overcharge(active: bool) -> void:
	_overcharge_on = active
	_refresh_badges()


func _on_glyphs(cur: int, _max_c: int) -> void:
	_glyphs = cur
	_refresh_badges()


func _refresh_badges() -> void:
	if _glyphs >= GameState.MAX_GLYPH_CHARGES:
		badge_label.text = "AWAKENED!"
		badge_label.modulate = Color(1.0, 0.9, 0.28)
	elif _overcharge_on:
		badge_label.text = "OVERCHARGE!"
		badge_label.modulate = Color(1.0, 0.55, 0.2)
	else:
		badge_label.text = "ẤN %d/3" % _glyphs
		badge_label.modulate = Color(0.55, 0.92, 0.88)


func _on_preset_changed(preset_name: String) -> void:
	preset_btn.text = preset_name.substr(0, 2).to_upper()
	var hid: String = String(GameState.get_selected_hero().id)
	if not _portrait_cache.has(hid):
		var path: String = "res://assets/portraits/portrait_%s.png" % hid
		_portrait_cache[hid] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	_portrait_tex = _portrait_cache[hid] as Texture2D
	queue_redraw()


func _draw() -> void:
	# 1. Top-left Notched Pixel Hero Portrait + HP/MP Bezel Cluster
	PixelUiTheme.draw_pixel_box(self, Rect2(Vector2(4, 3), Vector2(150, 28)), COL_METAL_BG, COL_GOLD_DIM, COL_GOLD)

	var p_rect := Rect2(Vector2(7, 4), Vector2(26, 26))
	draw_rect(p_rect, Color(0.04, 0.035, 0.07, 1.0))
	if _portrait_tex != null:
		draw_texture_rect(_portrait_tex, p_rect.grow(-1.0), false)
	draw_rect(p_rect, COL_GOLD, false, 1.0)
	draw_rect(Rect2(Vector2(35, 5), Vector2(116, 12)), COL_GOLD_DIM, false, 1.0)
	draw_rect(Rect2(Vector2(35, 17), Vector2(100, 11)), Color(COL_TEAL.r, COL_TEAL.g, COL_TEAL.b, 0.65), false, 1.0)

	# 2. Center Wave & Glyph Pixel Crest Box
	PixelUiTheme.draw_pixel_box(self, Rect2(Vector2(174, 3), Vector2(112, 27)), COL_METAL_BG, COL_GOLD_DIM, COL_TEAL)

	# 3. Top-right Gold Pixel Pill Frame
	PixelUiTheme.draw_pixel_box(self, Rect2(Vector2(338, 5), Vector2(62, 19)), COL_METAL_BG, COL_GOLD_DIM, COL_GOLD)

	# 4. Ornate Pixel Boss Bar Bezel when visible
	if boss_box != null and boss_box.visible:
		PixelUiTheme.draw_pixel_box(self, Rect2(boss_box.position - Vector2(3, 2), boss_box.size + Vector2(6, 4)), COL_METAL_BG, COL_CRIMSON, COL_GOLD)

	# 5. Live Kill Combo pixel badge
	if GameState.kill_combo >= 3:
		var cb_rect := Rect2(Vector2(10, 36), Vector2(78, 16))
		var pulse_c: float = 0.78 + 0.22 * sin(_danger_pulse)
		PixelUiTheme.draw_pixel_box(self, cb_rect, Color(0.16, 0.08, 0.04, 0.94), Color(1.0, 0.72, 0.22, pulse_c), Color(1.0, 0.94, 0.56))
		var f := ThemeDB.fallback_font
		var txt: String = "COMBO x%d" % GameState.kill_combo
		draw_string_outline(f, cb_rect.position + Vector2(0, 12), txt, HORIZONTAL_ALIGNMENT_CENTER, cb_rect.size.x, 8, 2, Color(0.05, 0.02, 0.02))
		draw_string(f, cb_rect.position + Vector2(0, 12), txt, HORIZONTAL_ALIGNMENT_CENTER, cb_rect.size.x, 8, Color(1.0, 0.9, 0.34))

	# 6. Low-HP Danger Vignette
	if _hp_ratio > 0.0 and _hp_ratio < 0.28:
		var a: float = (0.35 + 0.3 * absf(sin(_danger_pulse))) * (1.0 - _hp_ratio / 0.28)
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.95, 0.14, 0.22, a), false, 8.0)


func _on_pause_pressed() -> void:
	var cc := get_node_or_null("../../CombatController") as CombatController
	if cc != null:
		cc.toggle_pause()


func _on_reset_pressed() -> void:
	var cc := get_node_or_null("../../CombatController") as CombatController
	if cc != null:
		cc.go_home()


func _on_endless_pressed() -> void:
	var cc := get_node_or_null("../../CombatController") as CombatController
	if cc != null:
		cc.start_fresh_run(true)
