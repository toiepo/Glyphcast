class_name ModalForge
extends PanelContainer

signal closed
signal changed

const _EqCat := preload("res://scripts/data/equipment_catalog.gd")
const _Equip := preload("res://scripts/data/equipment_service.gd")
const _Chap := preload("res://scripts/data/chapter_catalog.gd")
const _Cache := preload("res://scripts/vfx/procedural_sprite_cache.gd")

const CRAFT_STONE_COST: int = 8
const CRAFT_GOLD_COST: int = 120
const TAB_NAMES := ["CƯỜNG HÓA", "KHẢM ẤN", "CHẾ TẠO / RÃ ĐỒ"]

var _active_tab: int = 0
var _selected_uid: String = ""
var _craft_class: String = "swordmaster"
var _notice: String = ""
var _notice_col: Color = Color(0.86, 0.94, 1.0)

var _res_lbl: Label = null
var _tab_btns: Array[Button] = []
var _right_box: VBoxContainer = null


func _init() -> void:
	visible = false
	add_theme_stylebox_override("panel", _glass(Color(0.051, 0.075, 0.129, 0.92), Color(0.88, 0.70, 0.34, 0.72), 1, 5, 6, 5))
	position = Vector2(14, 22)
	size = Vector2(452, 232)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 4)
	add_child(root)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 4)
	root.add_child(hdr)
	var title := _lbl("LÒ RÈN CỔ NGỮ", 9, Color(1.0, 0.84, 0.38))
	hdr.add_child(title)
	for i in range(TAB_NAMES.size()):
		var ti: int = i
		var tb := _btn(TAB_NAMES[i], 7, func(): _active_tab = ti; _notice = ""; refresh(), "normal")
		tb.custom_minimum_size = Vector2(60, 19)
		hdr.add_child(tb)
		_tab_btns.append(tb)
	_res_lbl = _lbl("", 7, Color(0.95, 0.96, 1.0))
	_res_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_res_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hdr.add_child(_res_lbl)
	var back := _btn("Trở Về", 7, func(): closed.emit(), "normal")
	back.custom_minimum_size = Vector2(48, 19)
	hdr.add_child(back)

	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 6)
	root.add_child(split)

	var dio_p := PanelContainer.new()
	dio_p.custom_minimum_size = Vector2(158, 0)
	dio_p.add_theme_stylebox_override("panel", _glass(Color(0.04, 0.05, 0.09, 0.95), Color(0.96, 0.62, 0.24, 0.55), 1, 4, 2, 2))
	split.add_child(dio_p)
	var dio := TextureRect.new()
	dio.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	dio.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	dio.texture = load("res://assets/ui/diorama_forge.png") as Texture2D if ResourceLoader.exists("res://assets/ui/diorama_forge.png") else null
	dio_p.add_child(dio)

	var rp := PanelContainer.new()
	rp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rp.add_theme_stylebox_override("panel", _glass(Color(0.06, 0.085, 0.145, 0.88), Color(0.38, 0.84, 0.96, 0.45), 1, 4, 6, 5))
	split.add_child(rp)
	_right_box = VBoxContainer.new()
	_right_box.add_theme_constant_override("separation", 4)
	rp.add_child(_right_box)


func open_view(tab_idx: int = 0) -> void:
	_active_tab = clampi(tab_idx, 0, 2)
	_notice = ""
	var inv: Array = _Equip.get_inventory()
	if _selected_uid.is_empty() and inv.size() > 0:
		_selected_uid = String((inv[0] as Dictionary).get("uid", ""))
	refresh()
	visible = true


func select_tab(tab_idx: int) -> void:
	_active_tab = clampi(tab_idx, 0, 2)
	_notice = ""
	refresh()


func refresh() -> void:
	_res_lbl.text = "V:%d | Đá Rèn:%d" % [GameState.gold, _Chap.get_forge_stones()]
	for i in range(_tab_btns.size()):
		PixelUiTheme.style_button(_tab_btns[i], "gold" if i == _active_tab else "normal")
	for ch in _right_box.get_children():
		ch.queue_free()
	if _active_tab == 0:
		_build_enhance_tab()
	elif _active_tab == 1:
		_build_glyph_tab()
	else:
		_build_craft_tab()
	if not _notice.is_empty():
		var nl := _lbl(_notice, 7, _notice_col)
		nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_right_box.add_child(nl)


func _build_enhance_tab() -> void:
	var inv: Array = _Equip.get_inventory()
	var grid := HBoxContainer.new()
	grid.add_theme_constant_override("separation", 3)
	_right_box.add_child(grid)
	var shown: int = mini(6, inv.size())
	if shown == 0:
		_right_box.add_child(_lbl("Chưa có trang bị. Vào tab [CHẾ TẠO] để rèn đồ mới!", 7, Color(0.84, 0.88, 0.96)))
		return
	for i in range(shown):
		var it: Dictionary = inv[i]
		var uid: String = String(it.get("uid", ""))
		var rar: int = int(it.get("rarity", 0))
		var b := _btn("+%d" % int(it.get("enhance_level", 0)), 7, func(): _selected_uid = uid; _notice = ""; refresh(), "gold" if uid == _selected_uid else "normal")
		b.custom_minimum_size = Vector2(38, 30)
		b.icon = _Cache.get_equip_icon(String(it.get("slot", "weapon")), String(it.get("hero_class", "mage")), rar)
		b.expand_icon = true
		grid.add_child(b)
	var sel: Dictionary = _Equip.find_item(_selected_uid)
	if sel.is_empty():
		sel = inv[0]
		_selected_uid = String(sel.get("uid", ""))
	var lv: int = int(sel.get("enhance_level", 0))
	var rar_s: int = int(sel.get("rarity", 0))
	var tpl: Dictionary = _EqCat.get_template(String(sel.get("template_id", "")))
	var cur_st: Dictionary = _EqCat.compute_item_stats(sel)
	var nxt := sel.duplicate(); nxt["enhance_level"] = mini(_EqCat.MAX_ENHANCE_LEVEL, lv + 1)
	var nxt_st: Dictionary = _EqCat.compute_item_stats(nxt)
	_right_box.add_child(_lbl("%s +%d  (%s)" % [String(tpl.get("name", "Trang Bị")), lv, _EqCat.get_rarity_name(rar_s)], 8, _EqCat.get_rarity_color(rar_s)))
	_right_box.add_child(_lbl("Cấp +%d → +%d  |  %s" % [lv, mini(15, lv + 1), _EqCat.format_enhance_rate_text(lv)], 7, Color(0.95, 0.90, 0.72)))
	_right_box.add_child(_lbl("DMG: %.1f → %.1f   HP: %.0f → %.0f" % [float(cur_st["dmg"]), float(nxt_st["dmg"]), float(cur_st["hp"]), float(nxt_st["hp"])], 7, Color(0.62, 0.94, 1.0)))
	var cost: int = _EqCat.get_enhance_cost(lv, rar_s)
	var eb := _btn("CƯỜNG HÓA (V:%d)" % cost, 8, func():
		var res: Dictionary = _Equip.enhance_item(_selected_uid, false)
		if not bool(res.get("ok", false)):
			_notice = "Không đủ Vàng hoặc đã đạt tối đa!"; _notice_col = Color(1.0, 0.52, 0.48)
		elif bool(res.get("success", false)):
			_notice = "Cường hóa thành công lên +%d!" % int(res.get("new_level", lv)); _notice_col = Color(0.45, 0.96, 0.68)
		else:
			_notice = "Cường hóa thất bại (+%d)." % int(res.get("new_level", lv)); _notice_col = Color(1.0, 0.72, 0.36)
		refresh(); changed.emit()
	, "gold")
	eb.custom_minimum_size = Vector2(180, 24)
	eb.disabled = (lv >= _EqCat.MAX_ENHANCE_LEVEL or GameState.gold < cost)
	_right_box.add_child(eb)


func _build_glyph_tab() -> void:
	var glyphs := _Chap.get_all_glyphs()
	var equipped := _Chap.get_equipped_glyphs()
	_right_box.add_child(_lbl("Cổ Ấn đã khảm: %d/2 (Thưởng khi hạ Boss Chương)" % equipped.size(), 7, Color(0.62, 0.94, 1.0)))
	for g in glyphs:
		var gid: String = String(g["id"])
		var unlocked: bool = _Chap.is_glyph_unlocked(gid)
		var is_eq: bool = equipped.has(gid)
		var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 4); _right_box.add_child(row)
		var info := _lbl("%s — %s" % [String(g["name"]), String(g["desc"])], 7, Color.html(String(g["accent"])) if unlocked else Color(0.60, 0.64, 0.72))
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL; info.clip_text = true
		row.add_child(info)
		var b := _btn("THÁO" if is_eq else ("KHẢM" if unlocked else "KHÓA"), 7, func(): _Chap.toggle_equip_glyph(gid); refresh(); changed.emit(), "teal" if is_eq else ("gold" if unlocked else "muted"))
		b.custom_minimum_size = Vector2(46, 19); b.disabled = not unlocked
		row.add_child(b)


func _build_craft_tab() -> void:
	_right_box.add_child(_lbl("Chọn hệ phái rèn trang bị Hiếm (2★+):", 7, Color(0.95, 0.90, 0.72)))
	var crow := HBoxContainer.new(); crow.add_theme_constant_override("separation", 3); _right_box.add_child(crow)
	for ck in ["swordmaster", "mage", "paladin", "assassin", "ranger"]:
		var k: String = ck
		var cb := _btn(String(_EqCat.CLASS_LABELS.get(k, k)), 7, func(): _craft_class = k; refresh(), "gold" if _craft_class == k else "normal")
		cb.custom_minimum_size = Vector2(48, 20)
		crow.add_child(cb)
	_right_box.add_child(_lbl("Chi phí: %d Đá Rèn + %d Vàng" % [CRAFT_STONE_COST, CRAFT_GOLD_COST], 7, Color(0.68, 0.94, 1.0)))
	var craft_btn := _btn("CHẾ TẠO NGAY", 8, func():
		if _Chap.get_forge_stones() < CRAFT_STONE_COST or GameState.gold < CRAFT_GOLD_COST:
			_notice = "Cần %d Đá Rèn và %d Vàng!" % [CRAFT_STONE_COST, CRAFT_GOLD_COST]; _notice_col = Color(1.0, 0.52, 0.48)
		else:
			_Chap.add_forge_stones(-CRAFT_STONE_COST); GameState.add_gold(-CRAFT_GOLD_COST)
			var slot_k: String = String(_EqCat.SLOTS[randi() % _EqCat.SLOTS.size()])
			var rar: int = 3 if randf() < 0.35 else 2
			var item: Dictionary = _Equip.create_item_instance(_craft_class, slot_k, rar)
			_Equip.add_to_inventory_or_salvage(item); _selected_uid = String(item.get("uid", ""))
			_notice = "Đã rèn %s (%s)!" % [String(_EqCat.get_template(String(item["template_id"])).get("name", "Trang Bị")), _EqCat.get_rarity_name(rar)]
			_notice_col = Color(0.45, 0.96, 0.68)
		refresh(); changed.emit()
	, "gold")
	craft_btn.custom_minimum_size = Vector2(180, 24)
	craft_btn.disabled = (_Chap.get_forge_stones() < CRAFT_STONE_COST or GameState.gold < CRAFT_GOLD_COST)
	_right_box.add_child(craft_btn)
	var salv_btn := _btn("RÃ ĐỒ THỪA (+3 Đá Rèn + Vàng)", 7, func():
		var inv: Array = _Equip.get_inventory()
		for it in inv:
			var uid: String = String((it as Dictionary).get("uid", ""))
			if not _Equip.is_item_equipped(uid):
				var gold_r: int = _Equip.manual_salvage(uid)
				if gold_r > 0:
					_Chap.add_forge_stones(3)
					_notice = "Đã rã trang bị thừa: +%dV, +3 Đá Rèn!" % gold_r
					_notice_col = Color(0.45, 0.96, 0.68)
					refresh(); changed.emit(); return
		_notice = "Không có trang bị thừa chưa mặc để rã!"
		_notice_col = Color(1.0, 0.72, 0.36); refresh()
	, "teal")
	salv_btn.custom_minimum_size = Vector2(180, 22)
	_right_box.add_child(salv_btn)


func _glass(bg: Color, border: Color, bw: int, rad: int, mx: float, my: float) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg; sb.border_color = border; sb.set_border_width_all(bw); sb.set_corner_radius_all(rad)
	sb.content_margin_left = mx; sb.content_margin_right = mx; sb.content_margin_top = my; sb.content_margin_bottom = my
	return sb


func _lbl(text: String, sz: int, col: Color) -> Label:
	var l := Label.new(); l.text = text; l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col); l.add_theme_constant_override("outline_size", 2); return l


func _btn(text: String, sz: int, cb: Callable, style: String) -> Button:
	var b := Button.new(); b.text = text; b.add_theme_font_size_override("font_size", sz)
	PixelUiTheme.style_button(b, style); b.pressed.connect(cb); return b
