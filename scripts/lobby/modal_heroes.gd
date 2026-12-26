class_name ModalHeroes
extends PanelContainer

signal closed
signal changed

const _Prog := preload("res://scripts/data/progression_service.gd")
const _EqCat := preload("res://scripts/data/equipment_catalog.gd")
const _Cache := preload("res://scripts/vfx/procedural_sprite_cache.gd")

var _focus_hero: StringName = &"runebreaker"
var _gold_lbl: Label = null
var _strip: HBoxContainer = null
var _left_col: VBoxContainer = null
var _right_col: VBoxContainer = null

func _init() -> void:
	visible = false
	add_theme_stylebox_override("panel", PixelUiTheme.make_panel_box("teal"))
	position = Vector2(8, 26); size = Vector2(464, 226)
	var root := VBoxContainer.new(); root.add_theme_constant_override("separation", 4); add_child(root)
	var hdr := HBoxContainer.new(); hdr.add_theme_constant_override("separation", 6); root.add_child(hdr)
	var title := _lbl("KHU ANH HÙNG (5 HỆ PHÁI)", 10, Color(0.58, 0.9, 1.0))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL; hdr.add_child(title)
	_gold_lbl = _lbl("", 8, Color(1.0, 0.9, 0.45)); hdr.add_child(_gold_lbl)
	hdr.add_child(_btn("Đóng", 8, func(): closed.emit()))
	_strip = HBoxContainer.new(); _strip.add_theme_constant_override("separation", 3); root.add_child(_strip)
	var body := HBoxContainer.new(); body.size_flags_vertical = Control.SIZE_EXPAND_FILL; body.add_theme_constant_override("separation", 6); root.add_child(body)
	_left_col = VBoxContainer.new(); _left_col.custom_minimum_size = Vector2(198, 0); _left_col.add_theme_constant_override("separation", 3); body.add_child(_left_col)
	_right_col = VBoxContainer.new(); _right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _right_col.add_theme_constant_override("separation", 3); body.add_child(_right_col)

func open_view() -> void:
	_focus_hero = GameState.get_selected_hero().id; refresh(); visible = true

func refresh() -> void:
	_gold_lbl.text = "Vàng: %d" % GameState.gold
	for box in [_strip, _left_col, _right_col]:
		for c in box.get_children(): c.queue_free()
	var active_id: StringName = GameState.get_selected_hero().id
	for hid in GameState.hero_order:
		var h := GameState.all_heroes.get(hid) as HeroData
		if h == null: continue
		var unlocked: bool = _Prog.is_hero_unlocked(hid)
		var card := Button.new(); card.size_flags_horizontal = Control.SIZE_EXPAND_FILL; card.custom_minimum_size = Vector2(0, 42)
		card.modulate = h.body_color if hid == _focus_hero else (Color(0.86, 0.88, 0.96) if unlocked else Color(0.58, 0.56, 0.68))
		var row := HBoxContainer.new(); row.mouse_filter = Control.MOUSE_FILTER_IGNORE; row.set_anchors_preset(Control.PRESET_FULL_RECT); row.offset_left = 6; row.offset_right = -6; row.offset_top = 4; row.offset_bottom = -4; row.add_theme_constant_override("separation", 2); card.add_child(row)
		var pr := _tex_rect(_Cache.get_portrait(String(hid)), Vector2(16, 16))
		pr.modulate = Color.WHITE if unlocked else Color(0.52, 0.52, 0.64); row.add_child(pr)
		var st: String = "Đang chọn" if hid == active_id else ("Lv.%d" % _Prog.get_hero_level(hid) if unlocked else "Khóa:%dV" % h.unlock_gold_cost)
		var lbl := _lbl("%s\n%s" % [h.display_name, st], 6, Color.WHITE)
		lbl.add_theme_constant_override("outline_size", 1); lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL; row.add_child(lbl)
		card.pressed.connect(func(): _focus_hero = hid; refresh())
		_strip.add_child(card)
	var fh := GameState.all_heroes.get(_focus_hero) as HeroData
	if fh != null:
		_build_left_detail(fh, active_id); _build_right_skills(fh)

func _build_left_detail(h: HeroData, active_id: StringName) -> void:
	var unlocked: bool = _Prog.is_hero_unlocked(h.id)
	var hlv: int = _Prog.get_hero_level(h.id)
	var mults: Dictionary = _Prog.get_hero_stat_mults(h.id)
	var cls_name: String = String(_EqCat.CLASS_LABELS.get(String(h.hero_class), "Chiến Binh"))
	_left_col.add_child(_lbl("%s [%s] — Lv.%d/20" % [h.display_name, cls_name, hlv], 8, h.body_color))
	_left_col.add_child(_lbl("%s\nHP:%d  Đòn:%.0f  Tốc:%d" % [h.role_title, int(h.base_hp * float(mults["hp_mult"])), h.base_auto_dmg * float(mults["auto_dmg_mult"]), int(h.base_speed + float(mults["speed_bonus"]))], 7, Color(0.92, 0.94, 1.0)))
	var act := HBoxContainer.new(); act.add_theme_constant_override("separation", 4); _left_col.add_child(act)
	if not unlocked:
		var ub := _btn("Mở khóa (%dV)" % h.unlock_gold_cost, 7, func():
			if _Prog.unlock_hero_by_gold(h.id): refresh(); changed.emit()
		)
		ub.size_flags_horizontal = Control.SIZE_EXPAND_FILL; ub.disabled = not _Prog.can_unlock_hero_by_gold(h.id); act.add_child(ub)
		_left_col.add_child(_lbl("Hoặc NV: Cấp Người Chơi >= %d" % h.unlock_req_player_level, 7, Color(0.75, 0.85, 1.0)))
	else:
		var sb := _btn("ĐANG CHỌN" if h.id == active_id else "CHỌN TƯỚNG", 7, func():
			if GameState.select_hero(h.id): refresh(); changed.emit()
		)
		sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL; sb.disabled = (h.id == active_id); act.add_child(sb)
		var lv_cost: int = _Prog.get_hero_upgrade_cost(h.id)
		var lvb := _btn("MAX" if hlv >= _Prog.MAX_HERO_LEVEL else "Cấp+ (%dV)" % lv_cost, 7, func():
			if _Prog.upgrade_hero_level(h.id): refresh(); changed.emit()
		)
		lvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL; lvb.disabled = (hlv >= _Prog.MAX_HERO_LEVEL or GameState.gold < lv_cost); act.add_child(lvb)
	var sig_lv: int = _Prog.get_signature_level(h.id)
	var sig_cost: int = _Prog.get_signature_upgrade_cost(h.id)
	var sig_lbl := _lbl("Đặc thù: %s (Lv.%d/5)\n%s" % [h.signature_name, sig_lv, _sig_text(h.id, maxi(1, sig_lv), sig_lv == 0)], 7, Color(1.0, 0.86, 0.36))
	sig_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; _left_col.add_child(sig_lbl)
	var sig_btn := _btn("Đặc thù MAX" if sig_lv >= _Prog.MAX_SIGNATURE_LEVEL else "Nâng Đặc Thù (%dV)" % sig_cost, 7, func():
		if _Prog.upgrade_signature(h.id): refresh(); changed.emit()
	)
	sig_btn.disabled = (not unlocked or sig_lv >= _Prog.MAX_SIGNATURE_LEVEL or GameState.gold < sig_cost); _left_col.add_child(sig_btn)

func _build_right_skills(h: HeroData) -> void:
	var unlocked: bool = _Prog.is_hero_unlocked(h.id)
	for sid_s in h.default_loadout:
		var sk := GameState.all_skills.get(StringName(sid_s)) as SkillData
		if sk != null: _add_skill_row(sk, false, unlocked, h.id)
	var hsk := GameState.all_skills.get(h.hidden_skill_id) as SkillData
	if hsk != null: _add_skill_row(hsk, true, unlocked, h.id)

func _add_skill_row(sk: SkillData, is_hidden: bool, hero_unlocked: bool, hid: StringName) -> void:
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 4)
	row.add_child(_tex_rect(_Cache.get_skill_icon(String(sk.id), sk.accent_color), Vector2(18, 18)))
	var h_open: bool = (not is_hidden) or _Prog.is_hidden_skill_unlocked(hid)
	var slv: int = GameState.get_skill_level(sk.id)
	var lbl := _lbl("%s%s — %s" % ["[ẨN] " if is_hidden else "", sk.display_name, ("Lv.%d/5" % slv) if h_open else "Cần Tướng Lv.2"], 7, Color(1.0, 0.82, 0.36) if is_hidden else sk.accent_color)
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL; row.add_child(lbl)
	var btn: Button = null
	if is_hidden and not h_open:
		btn = _btn("Mở (%dV)" % _Prog.HIDDEN_SKILL_GOLD_COST, 7, func():
			if _Prog.unlock_hidden_skill(hid): refresh(); changed.emit()
		)
		btn.disabled = not _Prog.can_unlock_hidden_skill(hid)
	else:
		var cost: int = GameState.get_skill_upgrade_cost(sk.id)
		btn = _btn("MAX" if slv >= 5 else "Nâng %dV" % cost, 7, func():
			if GameState.upgrade_skill(sk.id): refresh(); changed.emit()
		)
		btn.disabled = (not hero_unlocked or slv >= 5 or GameState.gold < cost)
	btn.custom_minimum_size = Vector2(68, 19); row.add_child(btn); _right_col.add_child(row)

func _sig_text(hid: StringName, lv: int, preview: bool) -> String:
	var p: String = "(Lv1) " if preview else ""
	match hid:
		&"runebreaker": return "%s+%.1fs Quá Tải, +%d MP, +%d%% Đòn" % [p, 0.4 * lv, 4 * lv, 6 * lv]
		&"iron_paladin": return "%s+%d%% Giảm st gần, +%d%% HP, +%d%% Khiên" % [p, 3 * lv, 5 * lv, 8 * lv]
		&"frost_stalker": return "%s+%d%% Vỡ Băng, +%.2fs Tốc, +%d%% Chạy" % [p, 12 * lv, 0.25 * lv, 3 * lv]
		&"sword_master": return "%s+%d%% Kiếm Khí, +%.1f Máu chảy, +%dpx" % [p, 12 * lv, 1.5 * lv, 4 * lv]
		&"sylvan_ranger": return "%s+%d%% Tầm xa, +%d Tốc tên, +%.1f Độc" % [p, 5 * lv, 15 * lv, 1.5 * lv]
	return ""

func _lbl(txt: String, sz: int, col: Color) -> Label:
	var l := Label.new(); l.text = txt; l.add_theme_font_size_override("font_size", sz); l.add_theme_color_override("font_color", col); return l

func _btn(txt: String, sz: int, cb: Callable) -> Button:
	var b := Button.new(); b.text = txt; b.add_theme_font_size_override("font_size", sz); b.pressed.connect(cb); return b

func _tex_rect(tex: Texture2D, sz: Vector2) -> TextureRect:
	var t := TextureRect.new(); t.custom_minimum_size = sz; t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED; t.texture = tex; return t
