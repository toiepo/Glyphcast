class_name ModalInventory
extends PanelContainer

signal closed
signal changed

const _EqCat := preload("res://scripts/data/equipment_catalog.gd")
const _Equip := preload("res://scripts/data/equipment_service.gd")
const _Prog := preload("res://scripts/data/progression_service.gd")
const _Cache := preload("res://scripts/vfx/procedural_sprite_cache.gd")

var _hero_id: StringName = &"runebreaker"
var _selected_uid: String = ""
var _use_charm: bool = false
var _notice_text: String = ""
var _notice_col: Color = Color(0.85, 0.94, 1.0)

var _hdr_info: Label = null
var _hero_lbl: Label = null
var _gear_box: HBoxContainer = null
var _bag_grid: GridContainer = null
var _detail_box: VBoxContainer = null


func _init() -> void:
	visible = false
	add_theme_stylebox_override("panel", PixelUiTheme.make_panel_box("gold"))
	position = Vector2(8, 22)
	size = Vector2(464, 232)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 4)
	add_child(root)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 5)
	root.add_child(hdr)

	var t := _lbl("TÚI ĐỒ & CƯỜNG HÓA", 10, Color(1.0, 0.88, 0.36))
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(t)
	_hdr_info = _lbl("", 8, Color(0.98, 0.97, 0.95))
	hdr.add_child(_hdr_info)
	var cls := _btn("Đóng", 8, func(): closed.emit(), "normal")
	cls.custom_minimum_size = Vector2(44, 20)
	hdr.add_child(cls)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 6)
	root.add_child(body)

	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(216, 0)
	left.add_theme_constant_override("separation", 3)
	body.add_child(left)

	var hrow := HBoxContainer.new()
	hrow.add_theme_constant_override("separation", 3)
	left.add_child(hrow)
	var prev_b := _btn("◀", 8, func(): _cycle_hero(-1), "normal")
	prev_b.custom_minimum_size = Vector2(24, 20)
	hrow.add_child(prev_b)
	_hero_lbl = _lbl("", 8, Color(0.62, 0.92, 1.0))
	_hero_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hero_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hero_lbl.clip_text = true
	hrow.add_child(_hero_lbl)
	var next_b := _btn("▶", 8, func(): _cycle_hero(1), "normal")
	next_b.custom_minimum_size = Vector2(24, 20)
	hrow.add_child(next_b)

	_gear_box = HBoxContainer.new()
	_gear_box.add_theme_constant_override("separation", 3)
	left.add_child(_gear_box)

	_bag_grid = GridContainer.new()
	_bag_grid.columns = 6
	_bag_grid.add_theme_constant_override("h_separation", 2)
	_bag_grid.add_theme_constant_override("v_separation", 2)
	left.add_child(_bag_grid)

	var detail_panel := PanelContainer.new()
	detail_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_panel.add_theme_stylebox_override("panel", PixelUiTheme.make_panel_box("sub"))
	body.add_child(detail_panel)

	_detail_box = VBoxContainer.new()
	_detail_box.add_theme_constant_override("separation", 4)
	detail_panel.add_child(_detail_box)


func open_view() -> void:
	_hero_id = GameState.get_selected_hero().id
	_notice_text = ""
	var inv: Array = _Equip.get_inventory()
	if _selected_uid.is_empty() and inv.size() > 0:
		_selected_uid = String((inv[0] as Dictionary).get("uid", ""))
	refresh()
	visible = true


func _cycle_hero(step: int) -> void:
	var unlocked: Array[StringName] = []
	for hid in GameState.hero_order:
		if _Prog.is_hero_unlocked(hid):
			unlocked.append(hid)
	if unlocked.is_empty():
		return
	_hero_id = unlocked[(unlocked.find(_hero_id) + step + unlocked.size()) % unlocked.size()]
	_notice_text = ""
	refresh()


func refresh() -> void:
	var inv: Array = _Equip.get_inventory()
	_hdr_info.text = "Túi: %d/%d | V:%d | Bùa:%d" % [inv.size(), _Equip.MAX_INVENTORY, GameState.gold, _Equip.get_protection_charms()]
	var hero := GameState.all_heroes.get(_hero_id) as HeroData
	var cls_lbl: String = String(_EqCat.CLASS_LABELS.get(String(hero.hero_class), "")) if hero != null else ""
	_hero_lbl.text = "%s (%s)" % [hero.display_name if hero != null else "", cls_lbl]

	for box in [_gear_box, _bag_grid, _detail_box]:
		for c in box.get_children():
			c.queue_free()

	var equipped: Dictionary = _Equip.get_equipped_items(_hero_id)
	for sk in _EqCat.SLOTS:
		var eq_it: Dictionary = equipped.get(sk, {})
		var s_name: String = String(_EqCat.SLOT_LABELS[sk])
		var has_eq: bool = not eq_it.is_empty()
		var gb := _btn(("%s\n+%d" % [s_name, int(eq_it["enhance_level"])]) if has_eq else ("%s\nTrống" % s_name), 7, func():
			if has_eq:
				_selected_uid = String(eq_it["uid"])
				_notice_text = ""
				refresh()
		, "normal")
		gb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		gb.custom_minimum_size = Vector2(0, 28)
		var rim_col: Color = _EqCat.get_rarity_color(int(eq_it.get("rarity", 0))) if has_eq else Color(0.42, 0.44, 0.56, 0.8)
		var bg_col: Color = Color(0.12, 0.11, 0.20, 0.98) if has_eq else Color(0.07, 0.07, 0.12, 0.92)
		PixelUiTheme.style_framed_button(gb, rim_col, bg_col, 2 if has_eq else 1)
		_gear_box.add_child(gb)

	for i in range(_Equip.MAX_INVENTORY):
		var slot_btn := Button.new()
		slot_btn.custom_minimum_size = Vector2(33, 29)
		slot_btn.text = ""
		slot_btn.expand_icon = true
		slot_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if i < inv.size():
			var it: Dictionary = inv[i]
			var uid: String = String(it.get("uid", ""))
			var rar: int = int(it.get("rarity", 0))
			var enh: int = int(it.get("enhance_level", 0))
			var is_sel: bool = (uid == _selected_uid)
			var border_c: Color = Color(1.0, 0.88, 0.34) if is_sel else _EqCat.get_rarity_color(rar)
			var bg_c: Color = Color(0.17, 0.14, 0.24, 0.98) if is_sel else Color(0.08, 0.08, 0.15, 0.95)
			PixelUiTheme.style_framed_button(slot_btn, border_c, bg_c, 2 if is_sel else 1)
			slot_btn.icon = _Cache.get_equip_icon(String(it.get("slot", "weapon")), String(it.get("hero_class", "mage")), rar)
			var badge_txt: String = ("+%d" % enh) if enh > 0 else ("E" if _Equip.is_item_equipped(uid) else "")
			if not badge_txt.is_empty():
				var badge := _lbl(badge_txt, 7, Color(1.0, 0.94, 0.52) if enh > 0 else Color(0.55, 0.98, 0.72))
				badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
				badge.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
				badge.offset_left = -26
				badge.offset_right = -2
				badge.offset_top = -12
				badge.offset_bottom = -1
				badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
				slot_btn.add_child(badge)
			slot_btn.pressed.connect(func(): _selected_uid = uid; _notice_text = ""; refresh())
		else:
			slot_btn.disabled = true
			PixelUiTheme.style_framed_button(slot_btn, Color(0.24, 0.25, 0.34, 0.65), Color(0.06, 0.06, 0.10, 0.7), 1)
		_bag_grid.add_child(slot_btn)

	_build_inspector(hero)


func _build_inspector(hero: HeroData) -> void:
	var item: Dictionary = _Equip.find_item(_selected_uid)
	if item.is_empty():
		var empty_lbl := _lbl("Chọn trang bị trong túi (24 ô) hoặc từ quái/Boss rơi ra.", 8, Color(0.86, 0.90, 0.98))
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_detail_box.add_child(empty_lbl)
		if not _notice_text.is_empty():
			var nl0 := _lbl(_notice_text, 8, _notice_col)
			nl0.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_detail_box.add_child(nl0)
		return

	var tpl: Dictionary = _EqCat.get_template(String(item.get("template_id", "")))
	var rar: int = int(item.get("rarity", 0))
	var enh: int = int(item.get("enhance_level", 0))
	var it_cls: String = String(item.get("hero_class", "mage"))
	var cls_name: String = String(_EqCat.CLASS_LABELS.get(it_cls, it_cls))
	var slot_name: String = String(_EqCat.SLOT_LABELS.get(String(item.get("slot", "weapon")), ""))
	var same_cls: bool = (hero != null and String(hero.hero_class) == it_cls)
	var is_eq: bool = _Equip.is_item_equipped(_selected_uid)

	var name_lbl := _lbl("%s +%d [%s]" % [String(tpl.get("name", "Trang bị")), enh, _EqCat.get_rarity_name(rar)], 9, _EqCat.get_rarity_color(rar).lightened(0.15))
	name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_box.add_child(name_lbl)

	var meta_lbl := _lbl("Hệ: %s | Ô: %s %s" % [cls_name, slot_name, "(Đang mặc)" if is_eq else ("(Sai hệ!)" if not same_cls else "")], 8, Color(1.0, 0.56, 0.52) if not same_cls else Color(0.88, 0.94, 1.0))
	_detail_box.add_child(meta_lbl)

	var st: Dictionary = _EqCat.compute_item_stats(item)
	var stat_lbl := _lbl("HP:+%d  Đòn:+%.1f  Chiêu:+%d%%  Tốc:+%.1f  MP:+%.1f/s" % [
		int(st["hp"]), float(st["dmg"]), int(round(float(st["skill"]) * 100.0)), float(st["spd"]), float(st["mana"])
	], 8, Color(0.75, 0.98, 0.82))
	stat_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_box.add_child(stat_lbl)

	var act := HBoxContainer.new()
	act.add_theme_constant_override("separation", 4)
	_detail_box.add_child(act)
	var eq_btn := _btn("Tháo đồ" if is_eq else "Trang bị", 8, func():
		if is_eq:
			_Equip.unequip_slot(_hero_id, String(item["slot"]))
			_notice_text = "Đã tháo trang bị."
			_notice_col = Color(0.8, 0.92, 1.0)
		elif not _Equip.equip_item(_hero_id, _selected_uid):
			_notice_text = "Sai hệ! Chỉ dành cho %s." % cls_name
			_notice_col = Color(1.0, 0.48, 0.44)
		else:
			_notice_text = "Đã trang bị cho %s." % hero.display_name
			_notice_col = Color(0.45, 0.98, 0.62)
		refresh(); changed.emit()
	, "normal" if is_eq else "teal")
	eq_btn.custom_minimum_size = Vector2(0, 22)
	eq_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	act.add_child(eq_btn)

	var sal_val: int = _EqCat.get_salvage_value(item)
	var sal_btn := _btn("Đang mặc" if is_eq else "Phân giải (+%dV)" % sal_val, 8, func():
		var g: int = _Equip.manual_salvage(_selected_uid)
		if g > 0:
			_selected_uid = ""
			_notice_text = "Đã phân giải nhận +%d Vàng." % g
			_notice_col = Color(1.0, 0.88, 0.35)
			refresh(); changed.emit()
	, "muted" if is_eq else "crimson")
	sal_btn.custom_minimum_size = Vector2(0, 22)
	sal_btn.disabled = is_eq
	sal_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	act.add_child(sal_btn)

	var rate_txt: String = _EqCat.format_enhance_rate_text(enh)
	var cost: int = _EqCat.get_enhance_cost(enh, rar)
	_detail_box.add_child(_lbl("Cường hóa +%d/15  |  %s  |  Giá: %dV" % [enh, rate_txt, cost], 8, Color(1.0, 0.86, 0.38)))

	var enh_row := HBoxContainer.new()
	enh_row.add_theme_constant_override("separation", 4)
	_detail_box.add_child(enh_row)
	var charm_btn := _btn("Bùa: %s (%d)" % ["BẬT" if _use_charm else "TẮT", _Equip.get_protection_charms()], 8, func():
		_use_charm = not _use_charm
		refresh()
	, "green" if _use_charm else "normal")
	charm_btn.custom_minimum_size = Vector2(0, 22)
	charm_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	enh_row.add_child(charm_btn)

	var can_enh: bool = (enh < _EqCat.MAX_ENHANCE_LEVEL and GameState.gold >= cost)
	var enh_btn := _btn("MAX (+15)" if enh >= _EqCat.MAX_ENHANCE_LEVEL else "Cường hóa", 8, func():
		var res: Dictionary = _Equip.enhance_item(_selected_uid, _use_charm)
		if bool(res.get("ok", false)):
			var ok_up: bool = bool(res.get("success", false))
			_notice_text = ("Thành công! Lên +%d" if ok_up else "Thất bại! Hiện +%d") % int(res["new_level"])
			_notice_col = Color(0.45, 0.98, 0.6) if ok_up else Color(1.0, 0.48, 0.42)
			refresh(); changed.emit()
	, "gold" if can_enh else "normal")
	enh_btn.custom_minimum_size = Vector2(0, 22)
	enh_btn.disabled = not can_enh
	enh_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	enh_row.add_child(enh_btn)

	if not _notice_text.is_empty():
		var nl := _lbl(_notice_text, 8, _notice_col)
		nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_detail_box.add_child(nl)


func _lbl(txt: String, sz: int, col: Color) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	l.add_theme_constant_override("outline_size", 2)
	return l


func _btn(txt: String, sz: int, cb: Callable, kind: String = "normal") -> Button:
	var b := Button.new()
	b.text = txt
	b.add_theme_font_size_override("font_size", sz)
	PixelUiTheme.style_button(b, kind)
	b.pressed.connect(cb)
	return b
