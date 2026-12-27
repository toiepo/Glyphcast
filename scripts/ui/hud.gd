class_name Hud
extends Control

const _HudDrawer := preload("res://scripts/ui/hud_drawer.gd")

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
var _hero_name: String = ""
var _hero_lv: int = 1
var _hp_ratio: float = 1.0
var _danger_pulse: float = 0.0
var _boss_quote: String = ""
var _boss_accent: Color = Color(0.133, 0.827, 0.933)
var _boss_quote_lbl: Label = null

func _ready() -> void:
	PixelUiTheme.apply_to_tree(self)
	_apply_safe_area_top()
	_layout_dark_fantasy_bars()
	_HudDrawer.style_top_buttons(preset_btn, reset_btn)

	EventBus.player_stats_changed.connect(_on_player_stats)
	EventBus.gold_changed.connect(_on_gold_changed)
	EventBus.wave_progressed.connect(_on_wave_progressed)
	EventBus.boss_hp_changed.connect(_on_boss_hp)
	EventBus.boss_dialogue_changed.connect(_on_boss_dialogue)
	EventBus.overcharge_changed.connect(_on_overcharge)
	EventBus.glyph_charges_changed.connect(_on_glyphs)
	EventBus.loadout_preset_changed.connect(_on_preset_changed)
	EventBus.hero_leveled_up.connect(_on_hero_leveled_up)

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
	_on_gold_changed(GameState.gold)
	_refresh_badges()
	boss_box.visible = false
	_ensure_boss_quote_label()
	queue_redraw()

func _exit_tree() -> void:
	for p in [
		[EventBus.player_stats_changed, _on_player_stats], [EventBus.gold_changed, _on_gold_changed],
		[EventBus.wave_progressed, _on_wave_progressed], [EventBus.boss_hp_changed, _on_boss_hp],
		[EventBus.boss_dialogue_changed, _on_boss_dialogue],
		[EventBus.overcharge_changed, _on_overcharge], [EventBus.glyph_charges_changed, _on_glyphs],
		[EventBus.loadout_preset_changed, _on_preset_changed], [EventBus.hero_leveled_up, _on_hero_leveled_up],
	]:
		var sig: Signal = p[0]
		var cb: Callable = p[1]
		if sig.is_connected(cb): sig.disconnect(cb)

func _layout_dark_fantasy_bars() -> void:
	var hp_bg := get_node_or_null("TopBar/HpBg") as ColorRect
	var mp_bg := get_node_or_null("TopBar/ManaBg") as ColorRect
	if hp_bg != null:
		hp_bg.offset_left = 36.0; hp_bg.offset_top = 6.0; hp_bg.offset_right = 150.0; hp_bg.offset_bottom = 16.0
		hp_bg.color = Color(0.11, 0.06, 0.09, 0.96)
		hp_label.offset_right = _max_hp_w
	if mp_bg != null:
		mp_bg.offset_left = 36.0; mp_bg.offset_top = 18.0; mp_bg.offset_right = 134.0; mp_bg.offset_bottom = 27.0
		mp_bg.color = Color(0.06, 0.09, 0.16, 0.96)
		mana_label.offset_right = _max_mana_w
	if gold_label != null:
		gold_label.offset_left = 320.0; gold_label.offset_top = 5.0; gold_label.offset_right = 384.0; gold_label.offset_bottom = 24.0
		gold_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if preset_btn != null:
		preset_btn.offset_left = 388.0; preset_btn.offset_top = 5.0; preset_btn.offset_right = 434.0; preset_btn.offset_bottom = 24.0
	if reset_btn != null:
		reset_btn.offset_left = 438.0; reset_btn.offset_top = 5.0; reset_btn.offset_right = 474.0; reset_btn.offset_bottom = 24.0
	for lbl in [hp_label, mana_label, gold_label, wave_label, badge_label, boss_label]:
		if lbl != null:
			lbl.add_theme_constant_override("outline_size", 2)
			lbl.add_theme_color_override("font_outline_color", Color(0.03, 0.02, 0.06, 1.0))

func _apply_safe_area_top() -> void:
	var safe: Rect2i = DisplayServer.get_display_safe_area()
	var win_size: Vector2i = DisplayServer.window_get_size()
	if win_size.y > 0 and safe.position.y > 0:
		offset_top = clampf(float(safe.position.y) * (270.0 / float(win_size.y)), 0.0, 18.0)

func _process(delta: float) -> void:
	if _hp_ratio < 0.28 or GameState.kill_combo >= 3:
		_danger_pulse += delta * 6.0
		queue_redraw()

func _on_player_stats(hp: float, max_hp: float, mana: float, max_mana: float) -> void:
	_hp_ratio = clampf(hp / maxf(1.0, max_hp), 0.0, 1.0)
	hp_bar.size.x = _max_hp_w * _hp_ratio
	mana_bar.size.x = _max_mana_w * clampf(mana / maxf(1.0, max_mana), 0.0, 1.0)
	var max_hp_i: int = maxi(1, int(round(max_hp)))
	var hp_i: int = clampi(int(ceil(hp)), 0, max_hp_i)
	var max_mp_i: int = maxi(1, int(round(max_mana)))
	var mp_i: int = clampi(int(floor(mana)), 0, max_mp_i)
	hp_label.text = "HP %d/%d" % [hp_i, max_hp_i]
	mana_label.text = "MP %d/%d" % [mp_i, max_mp_i]

func _on_gold_changed(total: int) -> void: gold_label.text = "V:%d" % total

func _on_wave_progressed(wave_idx: int, total_waves: int, is_endless: bool) -> void:
	if GameState.start_in_training:
		wave_label.text = "PHÒNG TẬP"
		return
	wave_label.text = ("ENDLESS W%d" % wave_idx) if is_endless else ("WAVE %d/%d" % [wave_idx, total_waves])

func _ensure_boss_quote_label() -> void:
	if _boss_quote_lbl != null:
		return
	_boss_quote_lbl = Label.new()
	_boss_quote_lbl.name = "BossQuoteLabel"
	_boss_quote_lbl.position = Vector2(110, boss_box.position.y + boss_box.size.y + 4.0)
	_boss_quote_lbl.size = Vector2(260, 14)
	_boss_quote_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_quote_lbl.clip_text = true
	_boss_quote_lbl.visible = false
	_boss_quote_lbl.add_theme_font_size_override("font_size", 7)
	_boss_quote_lbl.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
	_boss_quote_lbl.add_theme_color_override("font_outline_color", Color(0.03, 0.04, 0.08, 1.0))
	_boss_quote_lbl.add_theme_constant_override("outline_size", 2)
	add_child(_boss_quote_lbl)


func _on_boss_dialogue(text: String, accent: Color) -> void:
	_boss_quote = text
	_boss_accent = accent
	_ensure_boss_quote_label()
	if _boss_quote_lbl != null:
		_boss_quote_lbl.text = "\"%s\"" % text if not text.is_empty() else ""
		_boss_quote_lbl.add_theme_color_override("font_color", accent.lightened(0.45))
		_boss_quote_lbl.visible = boss_box.visible and not text.is_empty()
	queue_redraw()


func _on_boss_hp(boss_name: String, hp: float, max_hp: float, vis: bool) -> void:
	boss_box.visible = vis
	if vis:
		boss_fill.size.x = _max_boss_w * clampf(hp / maxf(1.0, max_hp), 0.0, 1.0)
		boss_label.text = "%s (%d)" % [boss_name, int(ceil(hp))]
	if _boss_quote_lbl != null:
		_boss_quote_lbl.position = Vector2(110, boss_box.position.y + boss_box.size.y + 4.0)
		_boss_quote_lbl.visible = vis and not _boss_quote.is_empty()
	queue_redraw()

func _on_overcharge(active: bool) -> void: _overcharge_on = active; _refresh_badges()

func _on_glyphs(cur: int, _max_c: int) -> void:
	_glyphs = cur
	_refresh_badges()
	queue_redraw()

func _refresh_badges() -> void:
	if _glyphs >= GameState.MAX_GLYPH_CHARGES:
		badge_label.text = "AWAKENED!"
		badge_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.28))
	elif _overcharge_on:
		badge_label.text = "OVERCHARGE!"
		badge_label.add_theme_color_override("font_color", Color(1.0, 0.58, 0.24))
	else:
		badge_label.text = "ẤN %d/3" % _glyphs
		badge_label.add_theme_color_override("font_color", Color(0.56, 0.94, 0.90))

func _on_preset_changed(_preset_name: String) -> void:
	preset_btn.text = "TƯỚNG"
	var hero := GameState.get_selected_hero()
	if hero != null:
		_hero_name = hero.display_name
		_hero_lv = ProgressionService.get_hero_level(hero.id)
		_portrait_tex = ProceduralSpriteCache.get_portrait(String(hero.id))
	queue_redraw()

func _on_hero_leveled_up(hero_id: StringName, new_level: int) -> void:
	var hero := GameState.get_selected_hero()
	if hero != null and hero.id == hero_id:
		_hero_lv = new_level
		queue_redraw()

func _draw() -> void:
	_HudDrawer.draw_hud(self, {"portrait_tex": _portrait_tex, "hero_name": _hero_name, "hero_lv": _hero_lv, "boss_box": boss_box, "kill_combo": GameState.kill_combo, "hp_ratio": _hp_ratio, "danger_pulse": _danger_pulse, "canvas_size": size, "glyphs": _glyphs, "boss_quote": _boss_quote, "boss_accent": _boss_accent})

func _on_pause_pressed() -> void:
	var cc := get_node_or_null("../../CombatController") as CombatController
	if cc != null: cc.toggle_pause()

func _on_reset_pressed() -> void:
	var cc := get_node_or_null("../../CombatController") as CombatController
	if cc != null: cc.go_home()

func _on_endless_pressed() -> void:
	var cc := get_node_or_null("../../CombatController") as CombatController
	if cc != null: cc.start_fresh_run(true)
