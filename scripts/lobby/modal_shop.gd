class_name ModalShop
extends PanelContainer

signal closed
signal changed

const _Prog := preload("res://scripts/data/progression_service.gd")
const _Equip := preload("res://scripts/data/equipment_service.gd")

var _tab: int = 0
var _info_lbl: Label = null
var _list: VBoxContainer = null


func _init() -> void:
	visible = false
	add_theme_stylebox_override("panel", PixelUiTheme.make_panel_box("gold"))
	position = Vector2(24, 26)
	size = Vector2(432, 226)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 4)
	add_child(root)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 6)
	root.add_child(hdr)
	var title := Label.new()
	title.text = "CỬA HÀNG & LÒ RÈN"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 10)
	title.add_theme_color_override("font_color", Color(1.0, 0.86, 0.3))
	hdr.add_child(title)
	_info_lbl = Label.new()
	_info_lbl.add_theme_font_size_override("font_size", 8)
	_info_lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.5))
	hdr.add_child(_info_lbl)
	var cls := Button.new()
	cls.text = "Đóng"
	cls.add_theme_font_size_override("font_size", 8)
	cls.pressed.connect(func(): closed.emit())
	hdr.add_child(cls)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 5)
	root.add_child(tabs)
	for pair in [[0, "Chỉ số & Kỹ năng Chung (Toàn Đội)"], [1, "Bùa Bảo Hộ, Bình & Bảo Vật"]]:
		var idx: int = int(pair[0])
		var tb := Button.new()
		tb.text = String(pair[1])
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.add_theme_font_size_override("font_size", 8)
		tb.pressed.connect(func(): _tab = idx; refresh())
		tabs.add_child(tb)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 3)
	scroll.add_child(_list)


func open_view() -> void:
	refresh()
	visible = true


func refresh() -> void:
	var charms: int = _Equip.get_protection_charms()
	_info_lbl.text = "V:%d | HS:%d/3 | Bùa:%d" % [GameState.gold, GameState.get_revive_potions(), charms]
	for ch in _list.get_children():
		ch.queue_free()

	if _tab == 0:
		_build_global_upgrades()
	else:
		_build_items_tab()


func _build_global_upgrades() -> void:
	var stat_defs := [
		["hp", "Máu Chung (+15 HP mọi tướng)", Color(0.55, 0.95, 0.65)],
		["auto_dmg", "Đòn Thường Chung (+2.5 DMG)", Color(1.0, 0.72, 0.45)],
		["skill_power", "Sức Chiêu Chung (+8% Power)", Color(0.45, 0.88, 1.0)],
		["mana_regen", "Hồi Mana Chung (+0.35/s)", Color(0.62, 0.78, 1.0)],
	]
	for sd in stat_defs:
		var k: String = String(sd[0])
		var lv: int = GameState.get_stat_level(k)
		var cost: int = GameState.get_stat_upgrade_cost(k)
		var b := _make_row_btn("%s Lv.%d/15 — %s" % [String(sd[1]), lv, "MAX" if lv >= 15 else "%d V" % cost], sd[2] as Color)
		b.disabled = (lv >= 15 or GameState.gold < cost)
		b.pressed.connect(func():
			if GameState.upgrade_stat(k): refresh(); changed.emit()
		)
		_list.add_child(b)

	var skill_defs := [
		["global_crit", "Kỹ năng Chung: Chí Mạng (+2.5% Crit/cấp)", Color(1.0, 0.48, 0.45)],
		["global_cdr", "Kỹ năng Chung: Hồi Chiêu (-2.5% CD/cấp)", Color(0.45, 0.92, 0.95)],
		["global_greed", "Kỹ năng Chung: Thu Hoạch (+6% Vàng & XP/cấp)", Color(1.0, 0.86, 0.34)],
	]
	for gd in skill_defs:
		var gk: String = String(gd[0])
		var glv: int = _Prog.get_global_skill_level(gk)
		var gcost: int = _Prog.get_global_skill_cost(gk)
		var gb := _make_row_btn("%s Lv.%d/10 — %s" % [String(gd[1]), glv, "MAX" if glv >= 10 else "%d V" % gcost], gd[2] as Color)
		gb.disabled = (glv >= 10 or GameState.gold < gcost)
		gb.pressed.connect(func():
			if _Prog.upgrade_global_skill(gk): refresh(); changed.emit()
		)
		_list.add_child(gb)


func _build_items_tab() -> void:
	var ordered: Array = []
	for it in ShopCatalog.ITEMS:
		if bool(it.get("consumable", false)): ordered.append(it)
	for it in ShopCatalog.ITEMS:
		if not bool(it.get("consumable", false)): ordered.append(it)

	for it in ordered:
		var id_s: String = String(it["id"])
		var cost: int = int(it["cost"])
		var is_cons: bool = bool(it["consumable"])
		var owned: bool = (not is_cons) and GameState.has_item(id_s)
		var full_pot: bool = (id_s == "revive_potion") and GameState.get_revive_potions() >= ShopCatalog.MAX_REVIVE_POTIONS
		var full_charm: bool = (id_s == "protection_charm") and _Equip.get_protection_charms() >= ShopCatalog.MAX_PROTECTION_CHARMS
		var status_txt: String = "ĐÃ CÓ" if owned else ("ĐẦY" if (full_pot or full_charm) else "%d V" % cost)
		if id_s == "protection_charm" and not full_charm:
			status_txt = "Có %d | %d V" % [_Equip.get_protection_charms(), cost]
		var b := _make_row_btn("%s — %s  [%s]" % [String(it["name"]), String(it["desc"]), status_txt], it["color"] as Color)
		b.disabled = owned or full_pot or full_charm or (GameState.gold < cost)
		b.pressed.connect(func():
			if GameState.buy_item(id_s): refresh(); changed.emit()
		)
		_list.add_child(b)


func _make_row_btn(txt: String, col: Color) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 22)
	b.add_theme_font_size_override("font_size", 8)
	b.modulate = col
	b.text = txt
	return b
