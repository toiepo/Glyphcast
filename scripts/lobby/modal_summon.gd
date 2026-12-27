class_name ModalSummon
extends PanelContainer

signal closed
signal changed

const _EqCat := preload("res://scripts/data/equipment_catalog.gd")
const _Equip := preload("res://scripts/data/equipment_service.gd")
const _Meta := preload("res://scripts/data/lobby_meta_service.gd")
const _Prog := preload("res://scripts/data/progression_service.gd")
const _Cache := preload("res://scripts/vfx/procedural_sprite_cache.gd")

const GEM_COST_ONE: int = 100
const GEM_COST_TEN: int = 950
const TAB_NAMES := ["TRIỆU HỒI", "NÂNG SAO"]
const CLASSES := ["mage", "paladin", "assassin", "swordmaster", "ranger"]
const CLASS_TO_HERO := {
	"mage": &"runebreaker", "paladin": &"iron_paladin", "assassin": &"frost_stalker",
	"swordmaster": &"sword_master", "ranger": &"sylvan_ranger",
}

var _tab: int = 0
var _star_hero: StringName = &"runebreaker"
var _hdr_info: Label = null
var _tab_btns: Array[Button] = []
var _body: VBoxContainer = null
var _status_text: String = "Mỗi lượt nhận Trang Bị + Mảnh Hồn (+3..+8 mảnh) hoặc mở khóa Tướng!"
var _status_col: Color = Color(0.84, 0.92, 1.0)
var _last_results: Array[Dictionary] = []


func _init() -> void:
	visible = false
	add_theme_stylebox_override("panel", _glass(Color(0.051, 0.075, 0.129, 0.92), Color(0.133, 0.827, 0.933, 0.72), 1, 5, 6, 5))
	position = Vector2(20, 24)
	size = Vector2(440, 226)

	var root := VBoxContainer.new(); root.add_theme_constant_override("separation", 4); add_child(root)
	var hdr := HBoxContainer.new(); hdr.add_theme_constant_override("separation", 4); root.add_child(hdr)
	hdr.add_child(_lbl("TRIỆU HỒI • NÂNG SAO", 9, Color(0.97, 0.85, 0.39)))
	for i in range(TAB_NAMES.size()):
		var ti: int = i
		var tb := _btn(TAB_NAMES[i], 7, func(): select_tab(ti), "normal")
		tb.custom_minimum_size = Vector2(68, 19); hdr.add_child(tb); _tab_btns.append(tb)
	_hdr_info = _lbl("", 7, Color(0.70, 0.94, 1.0))
	_hdr_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _hdr_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; hdr.add_child(_hdr_info)
	var cls_b := _btn("Trở Về", 7, func(): closed.emit(), "normal"); cls_b.custom_minimum_size = Vector2(46, 19); hdr.add_child(cls_b)

	_body = VBoxContainer.new(); _body.size_flags_vertical = Control.SIZE_EXPAND_FILL; _body.add_theme_constant_override("separation", 5); root.add_child(_body)


func open_view() -> void:
	_star_hero = GameState.get_selected_hero().id
	_status_text = "Mỗi lượt nhận Trang Bị + Mảnh Hồn hoặc mở khóa Tướng mới!"
	_status_col = Color(0.84, 0.92, 1.0)
	refresh(); visible = true


func select_tab(tab_idx: int) -> void: _tab = clampi(tab_idx, 0, 1); refresh()


func refresh() -> void:
	for i in range(_tab_btns.size()): PixelUiTheme.style_button(_tab_btns[i], "gold" if i == _tab else "normal")
	_hdr_info.text = "Vé:%d | KC:%d" % [_Meta.get_tickets(), _Meta.get_gems()]
	for ch in _body.get_children(): ch.queue_free()
	if _tab == 0: _build_summon_tab()
	else: _build_star_tab()


func _build_summon_tab() -> void:
	var row := HBoxContainer.new(); row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.alignment = BoxContainer.ALIGNMENT_CENTER; row.add_theme_constant_override("separation", 8); _body.add_child(row)
	if _last_results.is_empty():
		for i in range(3):
			var pc := PanelContainer.new(); pc.custom_minimum_size = Vector2(118, 96)
			pc.add_theme_stylebox_override("panel", _glass(Color(0.07, 0.10, 0.17, 0.90), Color(0.133, 0.827, 0.933, 0.45), 1, 4, 4, 4))
			var v := VBoxContainer.new(); v.alignment = BoxContainer.ALIGNMENT_CENTER; pc.add_child(v)
			var sy := _lbl("✦", 14, Color(0.55, 0.88, 1.0)); sy.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(sy)
			var lb := _lbl("Thẻ Triệu Hồi #%d" % (i + 1), 7, Color(0.84, 0.88, 0.96)); lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(lb)
			row.add_child(pc)
	else:
		var cnt := mini(3, _last_results.size())
		for i in range(cnt): row.add_child(_build_result_card(_last_results[_last_results.size() - cnt + i]))
	var sl := _lbl(_status_text, 7, _status_col); sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _body.add_child(sl)
	var btns := HBoxContainer.new(); btns.alignment = BoxContainer.ALIGNMENT_CENTER; btns.add_theme_constant_override("separation", 10); _body.add_child(btns)
	var tk := _Meta.get_tickets(); var kc := _Meta.get_gems()
	var b1 := _btn("MỞ x1 (1 Vé / %d KC)" % GEM_COST_ONE, 7, func(): _pull_cards(1, GEM_COST_ONE), "teal")
	b1.custom_minimum_size = Vector2(148, 24); b1.disabled = (tk < 1 and kc < GEM_COST_ONE); btns.add_child(b1)
	var b10 := _btn("MỞ x10 (10 Vé / %d KC)" % GEM_COST_TEN, 7, func(): _pull_cards(10, GEM_COST_TEN), "gold")
	b10.custom_minimum_size = Vector2(160, 24); b10.disabled = (tk < 10 and kc < GEM_COST_TEN); btns.add_child(b10)


func _build_star_tab() -> void:
	var strip := HBoxContainer.new(); strip.add_theme_constant_override("separation", 4); _body.add_child(strip)
	for hid in GameState.hero_order:
		var h := GameState.all_heroes.get(hid) as HeroData
		if h == null: continue
		var hb := _btn(h.display_name, 7, func(): _star_hero = hid; refresh(), "gold" if hid == _star_hero else "normal")
		hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL; hb.custom_minimum_size = Vector2(0, 22); hb.clip_text = true; strip.add_child(hb)

	var sh_data := GameState.all_heroes.get(_star_hero) as HeroData
	if sh_data == null: return
	var unlocked := _Prog.is_hero_unlocked(_star_hero)
	var st := _Meta.get_hero_stars(_star_hero); var shards := _Meta.get_hero_shards(_star_hero)
	var need := _Meta.shards_for_next_star(st) if unlocked else _Meta.UNLOCK_SHARD_COST
	var card := PanelContainer.new(); card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", _glass(Color(0.07, 0.10, 0.17, 0.90), Color(0.831, 0.686, 0.216, 0.55), 1, 4, 8, 6))
	_body.add_child(card)
	var hrow := HBoxContainer.new(); hrow.add_theme_constant_override("separation", 10); card.add_child(hrow)
	var pr := TextureRect.new(); pr.texture = _Cache.get_portrait(String(_star_hero))
	pr.custom_minimum_size = Vector2(56, 56); pr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; pr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; hrow.add_child(pr)
	var v := VBoxContainer.new(); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; v.add_theme_constant_override("separation", 3); hrow.add_child(v)
	v.add_child(_lbl("%s  %s" % [sh_data.display_name, "★".repeat(st) if unlocked else "(Chưa mở khóa)"], 9, Color(1.0, 0.90, 0.44)))
	v.add_child(_lbl("Mảnh Hồn: %d / %s" % [shards, ("MAX" if (unlocked and st >= _Meta.MAX_STARS) else str(need))], 7, Color(0.62, 0.94, 1.0)))
	var bar := ProgressBar.new(); bar.min_value = 0.0; bar.max_value = float(maxi(1, need)); bar.value = float(shards)
	bar.show_percentage = false; bar.custom_minimum_size = Vector2(0, 8); bar.add_theme_stylebox_override("fill", PixelUiTheme.make_progress_fill("gold")); v.add_child(bar)
	v.add_child(_lbl("Tăng sao tiếp theo: ATK +12%  •  HP +12%  •  Cường hóa Nội Tại", 7, Color(0.55, 0.96, 0.72)))
	var btn := _btn("MỞ KHÓA" if not unlocked else ("MAX SAO" if st >= _Meta.MAX_STARS else "NÂNG SAO"), 8, func():
		if _Meta.star_up_hero(_star_hero):
			_status_text = "Nâng sao %s thành công!" % sh_data.display_name; _status_col = Color(1.0, 0.88, 0.36)
			refresh(); changed.emit()
	, "green")
	btn.custom_minimum_size = Vector2(120, 22); btn.disabled = not _Meta.can_star_up(_star_hero); v.add_child(btn)


func _pull_cards(count: int, gem_cost: int) -> void:
	var tk := _Meta.get_tickets()
	if tk >= count: _Meta.add_tickets(-count)
	elif _Meta.get_gems() >= gem_cost: _Meta.add_gems(-gem_cost)
	else: _status_text = "Không đủ Vé hoặc Kim Cương!"; _status_col = Color(1.0, 0.50, 0.45); refresh(); return
	_last_results.clear()
	for i in range(count):
		var cls_k := String(CLASSES[randi() % CLASSES.size()])
		var slot_k := String(_EqCat.SLOTS[randi() % _EqCat.SLOTS.size()])
		var roll := randf()
		var rarity := 4 if roll < 0.12 else (3 if roll < 0.42 else 2)
		if count >= 10 and i == count - 1 and rarity < 3: rarity = 3
		var hid := CLASS_TO_HERO.get(cls_k, &"runebreaker") as StringName
		var shard_gain := 3 + randi() % 6
		var unlocked_new := false
		if not _Prog.is_hero_unlocked(hid) and randf() < 0.15:
			_Prog.unlock_hero_free(hid); unlocked_new = true
		else:
			_Meta.add_hero_shards(hid, shard_gain)
		var item := _Equip.create_item_instance(cls_k, slot_k, rarity)
		var inv := _Equip.get_inventory()
		if inv.size() >= _Equip.MAX_INVENTORY: GameState.add_gold(60)
		else: inv.append(item); SaveManager.data["inventory"] = inv; EventBus.loot_picked_up.emit(item)
		_last_results.append({"item": item, "shards": shard_gain, "unlocked": unlocked_new})
	SaveManager.save_now()
	_status_text = "Đã mở %d thẻ! Kiểm tra Túi & tab [NÂNG SAO]." % count; _status_col = Color(0.55, 0.96, 0.72)
	refresh(); changed.emit()


func _build_result_card(res: Dictionary) -> PanelContainer:
	var item: Dictionary = res["item"]; var rarity := clampi(int(item.get("rarity", 2)), 0, 4)
	var rcol := _EqCat.get_rarity_color(rarity); var tpl := _EqCat.get_template(String(item.get("template_id", "")))
	var pc := PanelContainer.new(); pc.custom_minimum_size = Vector2(122, 98)
	pc.add_theme_stylebox_override("panel", _glass(Color(0.07, 0.09, 0.15, 0.95), rcol, 2, 4, 4, 3))
	var v := VBoxContainer.new(); v.alignment = BoxContainer.ALIGNMENT_CENTER; v.add_theme_constant_override("separation", 1); pc.add_child(v)
	var rl := _lbl(_EqCat.get_rarity_name(rarity).to_upper(), 7, rcol); rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(rl)
	var ic := TextureRect.new(); ic.texture = _Cache.get_equip_icon(String(item.get("slot", "weapon")), String(item.get("hero_class", "mage")), rarity)
	ic.custom_minimum_size = Vector2(28, 28); ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; v.add_child(ic)
	var nl := _lbl(String(tpl.get("name", "Trang Bị")), 7, Color(1.0, 0.97, 0.92)); nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; nl.clip_text = true; v.add_child(nl)
	var sl := _lbl("MỞ TƯỚNG MỚI!" if bool(res["unlocked"]) else "+%d Mảnh Hồn" % int(res["shards"]), 7, Color(1.0, 0.88, 0.36)); sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(sl)
	return pc


func _glass(bg: Color, border: Color, bw: int, rad: int, mx: float, my: float) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new(); sb.bg_color = bg; sb.border_color = border; sb.set_border_width_all(bw); sb.set_corner_radius_all(rad)
	sb.content_margin_left = mx; sb.content_margin_right = mx; sb.content_margin_top = my; sb.content_margin_bottom = my; return sb


func _lbl(txt: String, sz: int, col: Color) -> Label:
	var l := Label.new(); l.text = txt; l.add_theme_font_size_override("font_size", sz); l.add_theme_color_override("font_color", col); l.add_theme_constant_override("outline_size", 2); return l


func _btn(txt: String, sz: int, cb: Callable, style: String) -> Button:
	var b := Button.new(); b.text = txt; b.add_theme_font_size_override("font_size", sz); PixelUiTheme.style_button(b, style); b.pressed.connect(cb); return b
