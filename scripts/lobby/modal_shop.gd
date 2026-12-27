class_name ModalShop
extends PanelContainer

signal closed
signal changed

const _Prog := preload("res://scripts/data/progression_service.gd")
const _Equip := preload("res://scripts/data/equipment_service.gd")
const _Meta := preload("res://scripts/data/lobby_meta_service.gd")
const _Chap := preload("res://scripts/data/chapter_catalog.gd")
const _ICONS := "res://assets/ui/shop_icons/"
const TAB_NAMES := ["VẬT PHẨM", "NGUYÊN LIỆU", "CỔ ẤN"]
const ITEM_STOCK_MAX: int = 3
const GREETINGS := [
	"\"Linh đan hay đá rèn, cứ chọn thứ giúp ngươi sống sót...\"",
	"\"Sương Bỉ Ngạn đã tan... hàng hiếm nay mở bán nhiều hơn!\"",
	"\"Kiếm khách vượt Tàn Kiếm Đài, giá hữu nghị cho ngươi!\"",
	"\"Bậc thầy phá Cổ Ấn Mộ, cần đá rèn thượng phẩm chăng?\"",
	"\"Tôn chủ Huyết Nguyệt Đỉnh! Cả tiệm này sẵn sàng phục vụ!\"",
]
const FEATURED_ITEMS := [
	{"id": "hp_flask", "name": "Bình Hồi Huyết", "price": 120, "curr": "gold", "icon": "shop_hp_potion.png", "desc": "Hồi phục 40% HP / thêm 1 Bình Hồi Sinh (tối đa 3)."},
	{"id": "mp_elixir", "name": "Đan Hồi Linh Lực", "price": 150, "curr": "gold", "icon": "shop_mp_elixir.png", "desc": "Tặng +1 Bùa Bảo Hộ cường hóa trang bị."},
	{"id": "forge_pack", "name": "Đá Rèn Tinh Khiết x5", "price": 300, "curr": "gold", "icon": "shop_forge_stones.png", "desc": "Nhận +5 Đá Rèn dùng chế tạo tại Lò Rèn."},
	{"id": "ticket_one", "name": "Vé Triệu Hồi", "price": 100, "curr": "gem", "icon": "shop_summon_ticket.png", "desc": "Nhận +1 Vé Triệu Hồi dùng tại Đài Mở Thẻ."},
	{"id": "glyph_shard", "name": "Mảnh Cổ Ấn", "price": 500, "curr": "gold", "icon": "shop_glyph_shard.png", "desc": "Nhận +5 Mảnh Hồn nâng sao tướng đang chọn."},
	{"id": "stamina_vial", "name": "Bình Thể Lực +5", "price": 50, "curr": "gem", "icon": "shop_stamina_vial.png", "desc": "Hồi ngay +5 Thể Lực để vào Bí Cảnh."},
]

var _tab: int = 0
var _sel_idx: int = 0
var _notice: String = ""
var _info_lbl: Label = null
var _quote_lbl: Label = null
var _refresh_btn: Button = null
var _tab_btns: Array[Button] = []
var _right_box: VBoxContainer = null
var _reset_timer: float = 0.0


func _init() -> void:
	visible = false
	add_theme_stylebox_override("panel", _glass(Color(0.051, 0.075, 0.129, 0.92), Color(0.84, 0.70, 0.36, 0.72), 1, 5, 6, 5))
	position = Vector2(14, 22)
	size = Vector2(452, 232)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 4)
	add_child(root)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 3)
	root.add_child(hdr)
	hdr.add_child(_lbl("CỬA HÀNG", 9, Color(0.97, 0.85, 0.39)))
	for i in range(TAB_NAMES.size()):
		var ti: int = i
		var tb := _btn(TAB_NAMES[i], 7, func(): select_tab(ti), "normal")
		tb.custom_minimum_size = Vector2(0, 19)
		hdr.add_child(tb); _tab_btns.append(tb)
	_info_lbl = _lbl("", 7, Color(0.95, 0.95, 0.98))
	_info_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_info_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_info_lbl.clip_text = true
	hdr.add_child(_info_lbl)
	_refresh_btn = _btn("Làm Mới", 7, func():
		if _Meta.reset_shop_stock_with_gems(20):
			_notice = "Đã làm mới lượt mua (-20 KC)!"
		else:
			_notice = "Cần 20 KC để làm mới!"
		refresh(); changed.emit()
	, "teal")
	_refresh_btn.custom_minimum_size = Vector2(44, 19)
	hdr.add_child(_refresh_btn)
	var cls := _btn("Trở Về", 7, func(): closed.emit(), "normal")
	cls.custom_minimum_size = Vector2(40, 19)
	hdr.add_child(cls)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 6)
	root.add_child(body)

	var left := PanelContainer.new()
	left.custom_minimum_size = Vector2(132, 0)
	left.add_theme_stylebox_override("panel", _glass(Color(0.04, 0.055, 0.095, 0.95), Color(0.84, 0.70, 0.36, 0.55), 1, 4, 2, 2))
	body.add_child(left)
	var lv := VBoxContainer.new(); lv.add_theme_constant_override("separation", 2); left.add_child(lv)
	var dio := TextureRect.new()
	dio.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dio.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	dio.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	dio.texture = load("res://assets/ui/diorama_shop.png") as Texture2D if ResourceLoader.exists("res://assets/ui/diorama_shop.png") else null
	lv.add_child(dio)
	var speech := PanelContainer.new()
	speech.add_theme_stylebox_override("panel", _glass(Color(0.05, 0.075, 0.13, 0.90), Color(0.38, 0.84, 0.96, 0.45), 1, 3, 4, 2))
	lv.add_child(speech)
	_quote_lbl = _lbl(GREETINGS[0], 7, Color(0.95, 0.92, 0.78))
	_quote_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; _quote_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	speech.add_child(_quote_lbl)

	var rp := PanelContainer.new()
	rp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rp.add_theme_stylebox_override("panel", _glass(Color(0.06, 0.085, 0.145, 0.86), Color(0.38, 0.84, 0.96, 0.45), 1, 4, 5, 4))
	body.add_child(rp)
	_right_box = VBoxContainer.new()
	_right_box.add_theme_constant_override("separation", 4)
	rp.add_child(_right_box)


func _process(delta: float) -> void:
	if not visible: return
	_reset_timer += delta
	if _reset_timer >= 1.0:
		_reset_timer = 0.0
		_refresh_header_info()


func open_view() -> void: _notice = ""; refresh(); visible = true
func select_tab(tab_idx: int) -> void: _tab = clampi(tab_idx, 0, 2); _notice = ""; refresh()


func _refresh_header_info() -> void:
	var sec_now: int = int(Time.get_unix_time_from_system()) % 21600
	var rem: int = 21600 - sec_now
	var ts: String = "%02d:%02d:%02d" % [rem / 3600, (rem % 3600) / 60, rem % 60]
	_info_lbl.text = "V:%d KC:%d %s" % [GameState.gold, _Meta.get_gems(), ts]


func refresh() -> void:
	for i in range(_tab_btns.size()):
		PixelUiTheme.style_button(_tab_btns[i], "gold" if i == _tab else "normal")
	if _quote_lbl != null:
		_quote_lbl.text = String(GREETINGS[clampi(_Chap.get_cleared_chapter_count(), 0, GREETINGS.size() - 1)])
	if _refresh_btn != null:
		_refresh_btn.disabled = (_Meta.get_gems() < 20)
	_refresh_header_info()
	for ch in _right_box.get_children(): ch.queue_free()
	if _tab == 0: _build_featured_grid()
	elif _tab == 1: _build_scroll_tab(true)
	else: _build_scroll_tab(false)


func _build_featured_grid() -> void:
	var grid := GridContainer.new(); grid.columns = 3; grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 4); grid.add_theme_constant_override("v_separation", 4)
	_right_box.add_child(grid)
	for i in range(FEATURED_ITEMS.size()):
		var it: Dictionary = FEATURED_ITEMS[i]; var idx: int = i; var is_sel: bool = (i == _sel_idx)
		var card := PanelContainer.new(); card.size_flags_horizontal = Control.SIZE_EXPAND_FILL; card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var bc := Color(0.98, 0.84, 0.38, 0.95) if is_sel else Color(0.32, 0.56, 0.72, 0.45)
		card.add_theme_stylebox_override("panel", _glass(Color(0.08, 0.115, 0.19, 0.92), bc, 1, 4, 3, 2))
		var v := VBoxContainer.new(); v.alignment = BoxContainer.ALIGNMENT_CENTER; v.add_theme_constant_override("separation", 1)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE; card.add_child(v)
		var ic := TextureRect.new(); var ip := _ICONS + String(it["icon"])
		ic.texture = load(ip) as Texture2D if ResourceLoader.exists(ip) else null
		ic.custom_minimum_size = Vector2(28, 28); ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE; v.add_child(ic)
		var nm := _lbl(String(it["name"]), 7, Color(1.0, 0.97, 0.92)); nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nm.clip_text = true; nm.mouse_filter = Control.MOUSE_FILTER_IGNORE; v.add_child(nm)
		var left_s: int = maxi(0, ITEM_STOCK_MAX - _Meta.get_shop_bought(String(it["id"])))
		var p_txt := ("Hết hàng" if left_s <= 0 else (("V:%d" % int(it["price"])) if String(it["curr"]) == "gold" else ("KC:%d" % int(it["price"]))) + " (%d/%d)" % [left_s, ITEM_STOCK_MAX])
		var pr := _lbl(p_txt, 7, Color(0.92, 0.44, 0.44) if left_s <= 0 else (Color(1.0, 0.86, 0.36) if String(it["curr"]) == "gold" else Color(0.45, 0.92, 1.0)))
		pr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; pr.mouse_filter = Control.MOUSE_FILTER_IGNORE; v.add_child(pr)
		var hit := Button.new(); hit.flat = true; hit.focus_mode = Control.FOCUS_NONE
		hit.set_anchors_preset(Control.PRESET_FULL_RECT); hit.pressed.connect(func(): _sel_idx = idx; _notice = ""; refresh())
		card.add_child(hit); grid.add_child(card)

	var sel: Dictionary = FEATURED_ITEMS[_sel_idx]
	var bar := HBoxContainer.new(); bar.add_theme_constant_override("separation", 5); _right_box.add_child(bar)
	var dl := _lbl(_notice if not _notice.is_empty() else String(sel["desc"]), 7, Color(0.55, 0.96, 0.72) if not _notice.is_empty() else Color(0.88, 0.92, 0.98))
	dl.size_flags_horizontal = Control.SIZE_EXPAND_FILL; dl.clip_text = true; dl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; bar.add_child(dl)
	var buy_b := _btn("MUA NGAY", 8, _buy_selected_featured, "gold"); buy_b.custom_minimum_size = Vector2(78, 22)
	buy_b.disabled = not _can_afford_featured(sel); bar.add_child(buy_b)


func _can_afford_featured(it: Dictionary) -> bool:
	var id_s := String(it["id"]); var price := int(it["price"])
	if _Meta.get_shop_bought(id_s) >= ITEM_STOCK_MAX: return false
	if id_s == "hp_flask" and GameState.get_revive_potions() >= ShopCatalog.MAX_REVIVE_POTIONS: return false
	if id_s == "mp_elixir" and _Equip.get_protection_charms() >= ShopCatalog.MAX_PROTECTION_CHARMS: return false
	if id_s == "stamina_vial" and _Meta.get_stamina() >= _Meta.get_stamina_max(): return false
	return (GameState.gold >= price) if String(it["curr"]) == "gold" else (_Meta.get_gems() >= price)


func _buy_selected_featured() -> void:
	var it: Dictionary = FEATURED_ITEMS[_sel_idx]
	if not _can_afford_featured(it): return
	var id_s := String(it["id"]); var price := int(it["price"])
	if String(it["curr"]) == "gold": GameState.add_gold(-price)
	else: _Meta.add_gems(-price)
	match id_s:
		"hp_flask": SaveManager.data["revive_potions"] = mini(ShopCatalog.MAX_REVIVE_POTIONS, GameState.get_revive_potions() + 1)
		"mp_elixir": SaveManager.data["protection_charms"] = mini(ShopCatalog.MAX_PROTECTION_CHARMS, _Equip.get_protection_charms() + 1)
		"forge_pack": _Chap.add_forge_stones(5)
		"ticket_one": _Meta.add_tickets(1)
		"glyph_shard": _Meta.add_hero_shards(GameState.get_selected_hero().id, 5)
		"stamina_vial": _Meta.add_stamina(5)
	_Meta.record_shop_bought(id_s)
	SaveManager.save_now(); _notice = "Đã mua: %s!" % String(it["name"]); refresh(); changed.emit()


func _build_scroll_tab(is_upgrades: bool) -> void:
	var scroll := ScrollContainer.new(); scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL; _right_box.add_child(scroll)
	var list := VBoxContainer.new(); list.size_flags_horizontal = Control.SIZE_EXPAND_FILL; list.add_theme_constant_override("separation", 3); scroll.add_child(list)
	if is_upgrades:
		for sd in [["hp", "Máu Chung (+15 HP)", Color(0.45, 0.92, 0.58)], ["auto_dmg", "Đòn Thường (+2.5 DMG)", Color(1.0, 0.68, 0.38)], ["skill_power", "Sức Chiêu (+8%)", Color(0.42, 0.88, 1.0)], ["mana_regen", "Hồi Mana (+0.35/s)", Color(0.58, 0.76, 1.0)]]:
			var k := String(sd[0]); var lv := GameState.get_stat_level(k); var c := GameState.get_stat_upgrade_cost(k)
			_add_row(list, "%s (Lv.%d/15)" % [String(sd[1]), lv], "MAX" if lv >= 15 else "%d V" % c, sd[2] as Color, lv >= 15 or GameState.gold < c, func(): if GameState.upgrade_stat(k): refresh(); changed.emit())
		for gd in [["global_crit", "Chí Mạng (+2.5%/cấp)", Color(1.0, 0.45, 0.45)], ["global_cdr", "Hồi Chiêu (-2.5%/cấp)", Color(0.42, 0.92, 0.92)], ["global_greed", "Thu Hoạch (+6% V&XP)", Color(1.0, 0.86, 0.34)]]:
			var gk := String(gd[0]); var glv := _Prog.get_global_skill_level(gk); var gc := _Prog.get_global_skill_cost(gk)
			_add_row(list, "%s (Lv.%d/10)" % [String(gd[1]), glv], "MAX" if glv >= 10 else "%d V" % gc, gd[2] as Color, glv >= 10 or GameState.gold < gc, func(): if _Prog.upgrade_global_skill(gk): refresh(); changed.emit())
	else:
		for it in ShopCatalog.ITEMS:
			if bool(it.get("consumable", false)): continue
			var id_s := String(it["id"]); var cost := int(it["cost"]); var owned := GameState.has_item(id_s)
			_add_row(list, "%s — %s" % [String(it["name"]), String(it["desc"])], "ĐÃ CÓ" if owned else "%d V" % cost, it["color"] as Color, owned or GameState.gold < cost, func(): if GameState.buy_item(id_s): refresh(); changed.emit())


func _add_row(parent: VBoxContainer, txt: String, bt: String, accent: Color, dis: bool, cb: Callable) -> void:
	var c := PanelContainer.new(); c.add_theme_stylebox_override("panel", _glass(Color(0.08, 0.11, 0.18, 0.90), Color(accent.r, accent.g, accent.b, 0.55), 1, 3, 5, 2)); parent.add_child(c)
	var r := HBoxContainer.new(); r.add_theme_constant_override("separation", 4); c.add_child(r)
	var l := _lbl(txt, 7, Color(0.98, 0.96, 0.92)); l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; l.clip_text = true; l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; r.add_child(l)
	var b := _btn(bt, 7, cb, "muted" if dis else "gold"); b.custom_minimum_size = Vector2(54, 19); b.disabled = dis; r.add_child(b)


func _glass(bg: Color, border: Color, bw: int, rad: int, mx: float, my: float) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new(); sb.bg_color = bg; sb.border_color = border; sb.set_border_width_all(bw); sb.set_corner_radius_all(rad)
	sb.content_margin_left = mx; sb.content_margin_right = mx; sb.content_margin_top = my; sb.content_margin_bottom = my; return sb


func _lbl(text: String, sz: int, col: Color) -> Label:
	var l := Label.new(); l.text = text; l.add_theme_font_size_override("font_size", sz); l.add_theme_color_override("font_color", col); l.add_theme_constant_override("outline_size", 2); return l


func _btn(text: String, sz: int, cb: Callable, style: String) -> Button:
	var b := Button.new(); b.text = text; b.add_theme_font_size_override("font_size", sz); PixelUiTheme.style_button(b, style); b.pressed.connect(cb); return b
