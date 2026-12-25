class_name HallModals
extends Control

signal hero_changed
signal shop_changed
signal modal_visibility_changed(is_open: bool)

var _dim: ColorRect = null
var _gate_panel: PanelContainer = null
var _heroes_panel: PanelContainer = null
var _shop_panel: PanelContainer = null

var _stage_lbl: Label = null
var _stage_prev: Button = null
var _stage_next: Button = null
var _endless_btn: Button = null
var _heroes_row: HBoxContainer = null
var _shop_list: VBoxContainer = null
var _shop_gold_lbl: Label = null
var _shop_tab: int = 0  # 0 = Trang bị & Đồ, 1 = Nâng cấp vĩnh viễn


func _ready() -> void:
	PixelUiTheme.apply_to_tree(self)
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	position = Vector2.ZERO
	size = Vector2(480, 270)
	z_index = 40
	_build_shell()
	_build_gate_modal()
	_build_heroes_modal()
	_build_shop_modal()


func _make_panel_style(border_col: Color) -> StyleBox:
	if border_col.b > border_col.r and border_col.g > 0.7:
		return PixelUiTheme.make_panel_box("teal")
	if border_col.r > 0.8 and border_col.g < 0.45:
		return PixelUiTheme.make_panel_box("crimson")
	return PixelUiTheme.make_panel_box("gold")


func _build_shell() -> void:
	_dim = ColorRect.new()
	_dim.color = Color(0.02, 0.015, 0.04, 0.78)
	_dim.position = Vector2.ZERO
	_dim.size = Vector2(480, 270)
	add_child(_dim)


func _build_gate_modal() -> void:
	_gate_panel = PanelContainer.new()
	_gate_panel.visible = false
	_gate_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.36, 0.92, 0.85)))
	_gate_panel.position = Vector2(108, 56)
	_gate_panel.size = Vector2(264, 158)
	add_child(_gate_panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	_gate_panel.add_child(v)

	var t := Label.new()
	t.text = "CỔNG HẦM NGỤC"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 12)
	t.add_theme_color_override("font_color", Color(0.38, 0.94, 0.88))
	v.add_child(t)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	v.add_child(row)

	_stage_prev = Button.new()
	_stage_prev.text = "◀"
	_stage_prev.custom_minimum_size = Vector2(28, 24)
	_stage_prev.pressed.connect(func():
		GameState.selected_stage_idx = maxi(1, GameState.selected_stage_idx - 1)
		_refresh_gate()
	)
	row.add_child(_stage_prev)

	_stage_lbl = Label.new()
	_stage_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stage_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stage_lbl.add_theme_font_size_override("font_size", 9)
	row.add_child(_stage_lbl)

	_stage_next = Button.new()
	_stage_next.text = "▶"
	_stage_next.custom_minimum_size = Vector2(28, 24)
	_stage_next.pressed.connect(func():
		GameState.selected_stage_idx = mini(int(SaveManager.data["max_unlocked_stage"]), GameState.selected_stage_idx + 1)
		_refresh_gate()
	)
	row.add_child(_stage_next)

	var enter_btn := Button.new()
	enter_btn.text = "KHÁM PHÁ HẦM NGỤC"
	enter_btn.custom_minimum_size = Vector2(0, 28)
	enter_btn.modulate = Color(0.38, 0.96, 0.86)
	enter_btn.add_theme_font_size_override("font_size", 9)
	enter_btn.pressed.connect(func():
		GameState.start_in_endless = false
		get_tree().change_scene_to_file("res://scenes/main/combat_scene.tscn")
	)
	v.add_child(enter_btn)

	_endless_btn = Button.new()
	_endless_btn.custom_minimum_size = Vector2(0, 24)
	_endless_btn.add_theme_font_size_override("font_size", 8)
	_endless_btn.pressed.connect(func():
		GameState.start_in_endless = true
		get_tree().change_scene_to_file("res://scenes/main/combat_scene.tscn")
	)
	v.add_child(_endless_btn)

	var close_btn := Button.new()
	close_btn.text = "Đóng"
	close_btn.add_theme_font_size_override("font_size", 7)
	close_btn.pressed.connect(close_all)
	v.add_child(close_btn)


func _build_heroes_modal() -> void:
	_heroes_panel = PanelContainer.new()
	_heroes_panel.visible = false
	_heroes_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.54, 0.86, 1.0)))
	_heroes_panel.position = Vector2(20, 22)
	_heroes_panel.size = Vector2(440, 226)
	add_child(_heroes_panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	_heroes_panel.add_child(v)

	var hdr := HBoxContainer.new()
	v.add_child(hdr)
	var t := Label.new()
	t.text = "KHU CHỌN ANH HÙNG"
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.add_theme_font_size_override("font_size", 12)
	t.add_theme_color_override("font_color", Color(0.58, 0.9, 1.0))
	hdr.add_child(t)
	var cls := Button.new()
	cls.text = "Đóng"
	cls.add_theme_font_size_override("font_size", 8)
	cls.pressed.connect(close_all)
	hdr.add_child(cls)

	_heroes_row = HBoxContainer.new()
	_heroes_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_heroes_row.add_theme_constant_override("separation", 6)
	v.add_child(_heroes_row)


func _build_shop_modal() -> void:
	_shop_panel = PanelContainer.new()
	_shop_panel.visible = false
	_shop_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.95, 0.76, 0.28)))
	_shop_panel.position = Vector2(36, 22)
	_shop_panel.size = Vector2(408, 226)
	add_child(_shop_panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	_shop_panel.add_child(v)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 5)
	v.add_child(hdr)
	var t := Label.new()
	t.text = "CỬA HÀNG & LÒ RÈN"
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.add_theme_font_size_override("font_size", 12)
	t.add_theme_color_override("font_color", Color(1.0, 0.86, 0.3))
	hdr.add_child(t)
	_shop_gold_lbl = Label.new()
	_shop_gold_lbl.add_theme_font_size_override("font_size", 9)
	_shop_gold_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.5))
	hdr.add_child(_shop_gold_lbl)
	var cls := Button.new()
	cls.text = "Đóng"
	cls.add_theme_font_size_override("font_size", 8)
	cls.pressed.connect(close_all)
	hdr.add_child(cls)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 5)
	v.add_child(tabs)
	var tab_items := Button.new()
	tab_items.text = "Trang bị & Bình Hồi Sinh"
	tab_items.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_items.add_theme_font_size_override("font_size", 7)
	tab_items.pressed.connect(func():
		_shop_tab = 0
		_refresh_shop()
	)
	tabs.add_child(tab_items)
	var tab_up := Button.new()
	tab_up.text = "Nâng cấp Chỉ số & Chiêu"
	tab_up.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_up.add_theme_font_size_override("font_size", 7)
	tab_up.pressed.connect(func():
		_shop_tab = 1
		_refresh_shop()
	)
	tabs.add_child(tab_up)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(scroll)
	_shop_list = VBoxContainer.new()
	_shop_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_shop_list.add_theme_constant_override("separation", 3)
	scroll.add_child(_shop_list)


func open_gate() -> void:
	_hide_panels()
	_refresh_gate()
	_gate_panel.visible = true
	_show_shell()


func open_heroes() -> void:
	_hide_panels()
	_refresh_heroes()
	_heroes_panel.visible = true
	_show_shell()


func open_shop() -> void:
	_hide_panels()
	_refresh_shop()
	_shop_panel.visible = true
	_show_shell()


func close_all() -> void:
	_hide_panels()
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	modal_visibility_changed.emit(false)


func is_any_open() -> bool:
	return visible


func _hide_panels() -> void:
	if _gate_panel != null: _gate_panel.visible = false
	if _heroes_panel != null: _heroes_panel.visible = false
	if _shop_panel != null: _shop_panel.visible = false


func _show_shell() -> void:
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	modal_visibility_changed.emit(true)


func _refresh_gate() -> void:
	var st: StageData = StageLibrary.get_stage(GameState.selected_stage_idx)
	_stage_lbl.text = st.title
	_stage_prev.disabled = (GameState.selected_stage_idx <= 1)
	_stage_next.disabled = (GameState.selected_stage_idx >= int(SaveManager.data["max_unlocked_stage"]))
	var best_e: int = int(SaveManager.data["endless_best_wave"])
	_endless_btn.text = "ENDLESS ABYSS (Kỷ lục: Wave %d)" % best_e
	_endless_btn.disabled = (int(SaveManager.data["max_unlocked_stage"]) < 10 and best_e == 0)


func _refresh_heroes() -> void:
	for ch in _heroes_row.get_children():
		ch.queue_free()
	var active_id: StringName = GameState.get_selected_hero().id
	for hid in GameState.hero_order:
		var h: HeroData = GameState.all_heroes[hid]
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", _make_panel_style(h.body_color if hid == active_id else Color(0.28, 0.28, 0.42)))
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 3)
		card.add_child(cv)

		var pr := TextureRect.new()
		pr.custom_minimum_size = Vector2(46, 46)
		pr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var ppath: String = "res://assets/portraits/portrait_%s.png" % String(hid)
		pr.texture = load(ppath) as Texture2D if ResourceLoader.exists(ppath) else null
		cv.add_child(pr)

		var nm := Label.new()
		nm.text = h.display_name
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nm.add_theme_font_size_override("font_size", 9)
		nm.add_theme_color_override("font_color", h.body_color)
		cv.add_child(nm)

		var role := Label.new()
		role.text = "%s\nHP:%d  DMG:%.0f  SPD:%d" % [h.role_title, int(h.base_hp), h.base_auto_dmg, int(h.base_speed)]
		role.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		role.add_theme_font_size_override("font_size", 8)
		cv.add_child(role)

		var sk_row := HBoxContainer.new()
		sk_row.alignment = BoxContainer.ALIGNMENT_CENTER
		sk_row.add_theme_constant_override("separation", 3)
		for sid in h.default_loadout:
			var ic := TextureRect.new()
			ic.custom_minimum_size = Vector2(20, 20)
			ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			var ipath: String = "res://assets/sprites/skill_%s.png" % String(sid)
			ic.texture = load(ipath) as Texture2D if ResourceLoader.exists(ipath) else null
			sk_row.add_child(ic)
		cv.add_child(sk_row)

		var sel := Button.new()
		sel.text = "ĐANG CHỌN" if hid == active_id else "CHỌN TƯỚNG"
		sel.disabled = (hid == active_id)
		sel.add_theme_font_size_override("font_size", 8)
		sel.modulate = h.body_color if hid != active_id else Color(0.7, 0.72, 0.78)
		sel.pressed.connect(func():
			GameState.select_hero(hid)
			_refresh_heroes()
			hero_changed.emit()
		)
		cv.add_child(sel)
		_heroes_row.add_child(card)


func _refresh_shop() -> void:
	_shop_gold_lbl.text = "Vàng: %d  |  Bình: %d/3" % [GameState.gold, GameState.get_revive_potions()]
	for ch in _shop_list.get_children():
		ch.queue_free()

	if _shop_tab == 0:
		for it in ShopCatalog.ITEMS:
			var id_s: String = String(it["id"])
			var cost: int = int(it["cost"])
			var is_cons: bool = bool(it["consumable"])
			var owned: bool = (not is_cons) and GameState.has_item(id_s)
			var full_pot: bool = is_cons and GameState.get_revive_potions() >= ShopCatalog.MAX_REVIVE_POTIONS
			var btn := Button.new()
			btn.custom_minimum_size = Vector2(0, 24)
			btn.add_theme_font_size_override("font_size", 8)
			btn.modulate = it["color"] as Color
			var status_txt: String = "ĐÃ CÓ" if owned else ("ĐẦY (3/3)" if full_pot else "%d V" % cost)
			btn.text = "%s — %s  [%s]" % [String(it["name"]), String(it["desc"]), status_txt]
			btn.disabled = owned or full_pot or (GameState.gold < cost)
			btn.pressed.connect(func():
				if GameState.buy_item(id_s):
					_refresh_shop()
					shop_changed.emit()
			)
			_shop_list.add_child(btn)
	else:
		var stat_defs := [
			["hp", "Máu (+15 HP)"],
			["auto_dmg", "Đánh thường (+2.5)"],
			["skill_power", "Sức chiêu (+8%)"],
			["mana_regen", "Hồi Mana (+0.35/s)"],
		]
		for sd in stat_defs:
			var k: String = sd[0]
			var lv: int = GameState.get_stat_level(k)
			var scost: int = GameState.get_stat_upgrade_cost(k)
			var b := Button.new()
			b.custom_minimum_size = Vector2(0, 24)
			b.add_theme_font_size_override("font_size", 8)
			b.text = "%s Lv.%d/15 — %s" % [sd[1], lv, ("MAX" if lv >= 15 else "%d V" % scost)]
			b.disabled = (lv >= 15 or GameState.gold < scost)
			b.pressed.connect(func():
				if GameState.upgrade_stat(k):
					_refresh_shop()
					shop_changed.emit()
			)
			_shop_list.add_child(b)
		var hero: HeroData = GameState.get_selected_hero()
		for sid in hero.default_loadout:
			var sk := GameState.all_skills.get(StringName(sid)) as SkillData
			if sk == null:
				continue
			var slv: int = GameState.get_skill_level(sk.id)
			var kcost: int = GameState.get_skill_upgrade_cost(sk.id)
			var sb := Button.new()
			sb.custom_minimum_size = Vector2(0, 24)
			sb.add_theme_font_size_override("font_size", 8)
			sb.modulate = sk.accent_color
			sb.text = "Chiêu %s Lv.%d/5 — %s" % [sk.display_name, slv, ("MAX" if slv >= 5 else "%d V" % kcost)]
			sb.disabled = (slv >= 5 or GameState.gold < kcost)
			sb.pressed.connect(func():
				if GameState.upgrade_skill(sk.id):
					_refresh_shop()
					shop_changed.emit()
			)
			_shop_list.add_child(sb)
