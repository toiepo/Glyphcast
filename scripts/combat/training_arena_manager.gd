class_name TrainingArenaManager
extends Control

const _Dummy := preload("res://scripts/entities/training_dummy.gd")
const DPS_WINDOW_SEC: float = 5.0

const HERO_BUTTONS := [
	[&"runebreaker", "Pháp Sư", 44],
	[&"iron_paladin", "Hiệp Sĩ", 40],
	[&"frost_stalker", "Sát Thủ", 40],
	[&"sword_master", "Kiếm Sư", 42],
	[&"sylvan_ranger", "Xạ Thủ", 38],
]

var controller: CombatController = null
var total_dmg: float = 0.0
var _samples: Array[Dictionary] = []
var _hero_btns: Dictionary = {}
var _zero_cd_btn: Button = null
var _dps_lbl: Label = null
var _shielded_dummy: _Dummy = null
var _ui_built: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	PixelUiTheme.apply_to_tree(self)


func setup(p_controller: CombatController) -> void:
	controller = p_controller
	if not _ui_built:
		_build_ui()
		_ui_built = true
	total_dmg = 0.0
	_samples.clear()
	_refresh_hero_buttons()
	_refresh_zero_cd_btn()
	_update_dps_label()
	spawn_dummies()


func _build_ui() -> void:
	var row1 := HBoxContainer.new()
	row1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row1.position = Vector2(6, 34)
	row1.size = Vector2(220, 18)
	row1.add_theme_constant_override("separation", 2)
	add_child(row1)

	for spec in HERO_BUTTONS:
		var hid: StringName = spec[0] as StringName
		var b := _make_btn(String(spec[1]), int(spec[2]), 18, "normal", func(): select_hero(hid))
		row1.add_child(b)
		_hero_btns[hid] = b

	var row2 := HBoxContainer.new()
	row2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row2.position = Vector2(6, 54)
	row2.size = Vector2(262, 18)
	row2.add_theme_constant_override("separation", 2)
	add_child(row2)

	_zero_cd_btn = _make_btn("0 CD: BẬT", 54, 18, "green", _on_toggle_zero_cd)
	row2.add_child(_zero_cd_btn)
	row2.add_child(_make_btn("Ấn 3/3", 40, 18, "gold", _on_fill_glyphs))
	row2.add_child(_make_btn("Thử Parry", 52, 18, "crimson", _on_test_parry))
	row2.add_child(_make_btn("Gọi Boss", 48, 18, "teal", _on_spawn_sword_saint))
	row2.add_child(_make_btn("Đặt lại", 40, 18, "normal", reset_training))

	var dps_pill := PanelContainer.new()
	dps_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dps_pill.position = Vector2(6, 74)
	dps_pill.size = Vector2(168, 16)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.06, 0.12, 0.92)
	sb.border_color = Color(0.84, 0.68, 0.30, 0.90)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(3)
	sb.content_margin_left = 6.0
	sb.content_margin_right = 6.0
	sb.content_margin_top = 1.0
	sb.content_margin_bottom = 1.0
	dps_pill.add_theme_stylebox_override("panel", sb)
	add_child(dps_pill)

	_dps_lbl = Label.new()
	_dps_lbl.text = "DPS: 0 | Tổng: 0"
	_dps_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_dps_lbl.add_theme_font_size_override("font_size", 7)
	_dps_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.56))
	_dps_lbl.add_theme_constant_override("outline_size", 2)
	dps_pill.add_child(_dps_lbl)


func spawn_dummies() -> void:
	if controller == null or controller.enemies_root == null:
		return
	for ch in controller.enemies_root.get_children():
		ch.queue_free()
	_shielded_dummy = null

	var gob_data := load("res://resources/enemies/goblin_swarmer.tres") as EnemyData
	var sh_data := load("res://resources/enemies/ironbound_shielder.tres") as EnemyData
	var specs := [
		[gob_data, Vector2(285.0, 222.0), false, "Dummy 1"],
		[sh_data, Vector2(345.0, 220.0), true, "Dummy Khiên"],
		[gob_data, Vector2(368.0, 162.0), false, "Dummy Trên Cao"],
	]
	for sp in specs:
		var ed := sp[0] as EnemyData
		if ed == null:
			continue
		var d := _Dummy.new()
		controller.enemies_root.add_child(d)
		d.arena_bounds = controller.arena_renderer.arena_bounds
		d.setup_dummy(ed, sp[1] as Vector2, controller.projectiles_root, controller.vfx_root, bool(sp[2]), String(sp[3]))
		d.damage_taken.connect(_on_dummy_damaged)
		if bool(sp[2]):
			_shielded_dummy = d


func select_hero(hid: StringName) -> void:
	if not GameState.set_training_hero(hid):
		return
	if controller != null:
		if controller.skill_bar != null:
			controller.skill_bar.clear_cooldowns()
		if controller.player != null:
			controller.player.reset_player(controller.player.global_position)
	_refresh_hero_buttons()


func reset_training() -> void:
	total_dmg = 0.0
	_samples.clear()
	if controller != null:
		for root_n in [controller.projectiles_root, controller.vfx_root]:
			if root_n != null:
				for ch in root_n.get_children():
					ch.queue_free()
		if controller.skill_bar != null:
			controller.skill_bar.clear_cooldowns()
		if controller.player != null:
			controller.player.reset_player(Vector2(105.0, 224.0))
	spawn_dummies()
	_update_dps_label()


func _on_toggle_zero_cd() -> void:
	GameState.training_zero_cd = not GameState.training_zero_cd
	if GameState.training_zero_cd and controller != null:
		if controller.skill_bar != null:
			controller.skill_bar.clear_cooldowns()
		if controller.player != null:
			controller.player.add_mana(controller.player.max_mana)
	_refresh_zero_cd_btn()


func _on_fill_glyphs() -> void:
	GameState.glyph_charges = GameState.MAX_GLYPH_CHARGES
	EventBus.glyph_charges_changed.emit(GameState.glyph_charges, GameState.MAX_GLYPH_CHARGES)


func _on_test_parry() -> void:
	if controller == null or controller.player == null:
		return
	if _shielded_dummy != null and is_instance_valid(_shielded_dummy):
		_shielded_dummy.fire_parry_orb(controller.player.global_position)


func _on_spawn_sword_saint() -> void:
	if controller == null or controller.enemies_root == null:
		return
	var bd := load("res://resources/enemies/sword_saint.tres") as EnemyData
	if bd == null:
		return
	var b := BossSwordSaint.new()
	controller.enemies_root.add_child(b)
	b.arena_bounds = controller.arena_renderer.arena_bounds
	b.setup(bd, 1.0, Vector2(390.0, 212.0), controller.projectiles_root, controller.vfx_root)


func _on_dummy_damaged(amount: float) -> void:
	total_dmg += amount
	_samples.append({"t": Time.get_ticks_msec() / 1000.0, "dmg": amount})
	_update_dps_label()


func _process(_delta: float) -> void:
	if not _ui_built:
		return
	var now: float = Time.get_ticks_msec() / 1000.0
	var pruned: bool = false
	while _samples.size() > 0 and now - float(_samples[0]["t"]) > DPS_WINDOW_SEC:
		_samples.remove_at(0)
		pruned = true
	if pruned or _samples.size() > 0:
		_update_dps_label()


func _update_dps_label() -> void:
	if _dps_lbl == null:
		return
	var sum_recent: float = 0.0
	for s in _samples:
		sum_recent += float(s["dmg"])
	var dps: int = int(round(sum_recent / DPS_WINDOW_SEC))
	_dps_lbl.text = "DPS: %d | Tổng: %d" % [dps, int(round(total_dmg))]


func _refresh_hero_buttons() -> void:
	var cur: StringName = GameState.get_selected_hero().id
	for hid in _hero_btns.keys():
		var b := _hero_btns[hid] as Button
		if b != null:
			PixelUiTheme.style_button(b, "gold" if hid == cur else "normal")


func _refresh_zero_cd_btn() -> void:
	if _zero_cd_btn == null:
		return
	_zero_cd_btn.text = "0 CD: BẬT" if GameState.training_zero_cd else "0 CD: TẮT"
	PixelUiTheme.style_button(_zero_cd_btn, "green" if GameState.training_zero_cd else "normal")


func _make_btn(txt: String, w: int, h: int, kind: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(w, h)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 7)
	PixelUiTheme.style_button(b, kind)
	b.pressed.connect(cb)
	return b
