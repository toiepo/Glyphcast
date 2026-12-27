class_name ModalHeroes
extends PanelContainer

signal closed
signal changed
signal training_requested(hero_id: StringName)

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
	position = Vector2(6, 22)
	size = Vector2(468, 234)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 4)
	add_child(root)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 6)
	root.add_child(hdr)

	var title := _lbl("KHU ANH HÙNG (5 HỆ PHÁI)", 10, Color(0.58, 0.92, 1.0))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title)
	_gold_lbl = _lbl("", 8, Color(1.0, 0.88, 0.36))
	hdr.add_child(_gold_lbl)
	var try_btn := _btn("Thử Tướng", 8, func(): training_requested.emit(_focus_hero), "teal")
	try_btn.custom_minimum_size = Vector2(64, 20)
	hdr.add_child(try_btn)
	var cls := _btn("Đóng", 8, func(): closed.emit(), "normal")
	cls.custom_minimum_size = Vector2(44, 20)
	hdr.add_child(cls)

	_strip = HBoxContainer.new()
	_strip.add_theme_constant_override("separation", 3)
	root.add_child(_strip)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 5)
	root.add_child(body)

	var left_panel := PanelContainer.new()
	left_panel.custom_minimum_size = Vector2(184, 0)
	left_panel.add_theme_stylebox_override("panel", PixelUiTheme.make_panel_box("sub"))
	body.add_child(left_panel)
	_left_col = VBoxContainer.new()
	_left_col.add_theme_constant_override("separation", 3)
	left_panel.add_child(_left_col)

	_right_col = VBoxContainer.new()
	_right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_right_col.add_theme_constant_override("separation", 3)
	body.add_child(_right_col)


func open_view() -> void:
	_focus_hero = GameState.get_selected_hero().id
	refresh()
	visible = true


func refresh() -> void:
	_gold_lbl.text = "Vàng: %d" % GameState.gold
	for box in [_strip, _left_col, _right_col]:
		for c in box.get_children():
			c.queue_free()

	var active_id: StringName = GameState.get_selected_hero().id
	for hid in GameState.hero_order:
		var h := GameState.all_heroes.get(hid) as HeroData
		if h == null:
			continue
		var unlocked: bool = _Prog.is_hero_unlocked(hid)
		var is_focus: bool = (hid == _focus_hero)
		var card := Button.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.custom_minimum_size = Vector2(0, 42)
		var border_col: Color = h.body_color if is_focus else (Color(0.48, 0.56, 0.72, 0.85) if unlocked else Color(0.32, 0.34, 0.44, 0.75))
		var bg_col: Color = Color(0.16, 0.13, 0.22, 0.98) if is_focus else (Color(0.08, 0.09, 0.16, 0.96) if unlocked else Color(0.06, 0.06, 0.10, 0.92))
		PixelUiTheme.style_framed_button(card, border_col, bg_col, 2 if is_focus else 1)

		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.set_anchors_preset(Control.PRESET_FULL_RECT)
		row.offset_left = 4
		row.offset_right = -4
		row.offset_top = 3
		row.offset_bottom = -3
		row.add_theme_constant_override("separation", 3)
		card.add_child(row)

		var pr := _tex_rect(_Cache.get_portrait(String(hid)), Vector2(18, 18))
		pr.modulate = Color.WHITE if unlocked else Color(0.45, 0.46, 0.56)
		row.add_child(pr)

		var st: String = "Đang chọn" if hid == active_id else ("Lv.%d" % _Prog.get_hero_level(hid) if unlocked else "%dV" % h.unlock_gold_cost)
		var st_col: Color = Color(1.0, 0.86, 0.36) if hid == active_id else (Color(0.75, 0.92, 1.0) if unlocked else Color(0.72, 0.74, 0.82))
		var lbl_box := VBoxContainer.new()
		lbl_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl_box.alignment = BoxContainer.ALIGNMENT_CENTER
		lbl_box.add_theme_constant_override("separation", 0)
		row.add_child(lbl_box)

		var n_lbl := _lbl(h.display_name, 7, Color(1.0, 0.97, 0.91) if unlocked else Color(0.78, 0.80, 0.88))
		n_lbl.clip_text = true
		n_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		lbl_box.add_child(n_lbl)
		var s_lbl := _lbl(st, 7, st_col)
		lbl_box.add_child(s_lbl)

		card.pressed.connect(func(): _focus_hero = hid; refresh())
		_strip.add_child(card)

	var fh := GameState.all_heroes.get(_focus_hero) as HeroData
	if fh != null:
		_build_left_detail(fh, active_id)
		_build_right_skills(fh)


func _build_left_detail(h: HeroData, active_id: StringName) -> void:
	var unlocked: bool = _Prog.is_hero_unlocked(h.id)
	var hlv: int = _Prog.get_hero_level(h.id)
	var mults: Dictionary = _Prog.get_hero_stat_mults(h.id)
	var cls_name: String = String(_EqCat.CLASS_LABELS.get(String(h.hero_class), "Chiến Binh"))

	var hdr_lbl := _lbl("%s [%s] Lv.%d/20" % [h.display_name, cls_name, hlv], 8, h.body_color.lightened(0.2))
	hdr_lbl.clip_text = true
	_left_col.add_child(hdr_lbl)

	var role_lbl := _lbl(h.role_title, 7, Color(0.84, 0.90, 0.98))
	_left_col.add_child(role_lbl)

	var stat_lbl := _lbl("HP:%d  Đòn:%.0f  Tốc:%d" % [
		int(h.base_hp * float(mults["hp_mult"])),
		h.base_auto_dmg * float(mults["auto_dmg_mult"]),
		int(h.base_speed + float(mults["speed_bonus"]))
	], 8, Color(0.98, 0.97, 0.95))
	_left_col.add_child(stat_lbl)

	var act := HBoxContainer.new()
	act.add_theme_constant_override("separation", 4)
	_left_col.add_child(act)
	if not unlocked:
		var ub := _btn("Mở khóa (%dV)" % h.unlock_gold_cost, 8, func():
			if _Prog.unlock_hero_by_gold(h.id): refresh(); changed.emit()
		, "green" if _Prog.can_unlock_hero_by_gold(h.id) else "normal")
		ub.custom_minimum_size = Vector2(0, 22)
		ub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ub.disabled = not _Prog.can_unlock_hero_by_gold(h.id)
		act.add_child(ub)
		_left_col.add_child(_lbl("Hoặc NV: Cấp Người Chơi >= %d" % h.unlock_req_player_level, 7, Color(0.75, 0.88, 1.0)))
	else:
		var is_cur: bool = (h.id == active_id)
		var sb := _btn("ĐANG CHỌN" if is_cur else "CHỌN TƯỚNG", 8, func():
			if GameState.select_hero(h.id): refresh(); changed.emit()
		, "gold" if is_cur else "teal")
		sb.custom_minimum_size = Vector2(0, 22)
		sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sb.disabled = is_cur
		act.add_child(sb)

		var lv_cost: int = _Prog.get_hero_upgrade_cost(h.id)
		var lvb := _btn("MAX" if hlv >= _Prog.MAX_HERO_LEVEL else "Cấp+ (%dV)" % lv_cost, 8, func():
			if _Prog.upgrade_hero_level(h.id): refresh(); changed.emit()
		, "green" if (hlv < _Prog.MAX_HERO_LEVEL and GameState.gold >= lv_cost) else "normal")
		lvb.custom_minimum_size = Vector2(0, 22)
		lvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lvb.disabled = (hlv >= _Prog.MAX_HERO_LEVEL or GameState.gold < lv_cost)
		act.add_child(lvb)

	var sig_lv: int = _Prog.get_signature_level(h.id)
	var sig_cost: int = _Prog.get_signature_upgrade_cost(h.id)
	var sig_lbl := _lbl("Đặc thù: %s (Lv.%d/5)\n%s" % [h.signature_name, sig_lv, _sig_text(h.id, maxi(1, sig_lv), sig_lv == 0)], 7, Color(1.0, 0.86, 0.42))
	sig_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sig_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_left_col.add_child(sig_lbl)

	var can_sig: bool = (unlocked and sig_lv < _Prog.MAX_SIGNATURE_LEVEL and GameState.gold >= sig_cost)
	var sig_btn := _btn("Đặc thù MAX" if sig_lv >= _Prog.MAX_SIGNATURE_LEVEL else "Nâng Đặc Thù (%dV)" % sig_cost, 8, func():
		if _Prog.upgrade_signature(h.id): refresh(); changed.emit()
	, "gold" if can_sig else "normal")
	sig_btn.custom_minimum_size = Vector2(0, 22)
	sig_btn.disabled = not can_sig
	_left_col.add_child(sig_btn)


func _build_right_skills(h: HeroData) -> void:
	var unlocked: bool = _Prog.is_hero_unlocked(h.id)
	for sid_s in h.default_loadout:
		var sk := GameState.all_skills.get(StringName(sid_s)) as SkillData
		if sk != null:
			_add_skill_row(sk, false, unlocked, h.id)
	var hsk := GameState.all_skills.get(h.hidden_skill_id) as SkillData
	if hsk != null:
		_add_skill_row(hsk, true, unlocked, h.id)


func _add_skill_row(sk: SkillData, is_hidden: bool, hero_unlocked: bool, hid: StringName) -> void:
	var card := PanelContainer.new()
	var acc: Color = Color(1.0, 0.82, 0.36) if is_hidden else sk.accent_color
	card.add_theme_stylebox_override("panel", PixelUiTheme.make_accent_row_box(acc, is_hidden))
	_right_col.add_child(card)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	card.add_child(row)

	row.add_child(_tex_rect(_Cache.get_skill_icon(String(sk.id), sk.accent_color), Vector2(18, 18)))

	var h_open: bool = (not is_hidden) or _Prog.is_hidden_skill_unlocked(hid)
	var slv: int = GameState.get_skill_level(sk.id)
	var lvl_txt: String = ("Lv.%d/5" % slv) if h_open else "Cần Lv.2"
	var lbl := _lbl("%s%s • %s" % ["[ẨN] " if is_hidden else "", sk.display_name, lvl_txt], 8, Color(1.0, 0.88, 0.45) if is_hidden else Color(0.98, 0.97, 0.95))
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.clip_text = true
	lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(lbl)

	var btn: Button = null
	if is_hidden and not h_open:
		var can_open: bool = _Prog.can_unlock_hidden_skill(hid)
		btn = _btn("Mở %dV" % _Prog.HIDDEN_SKILL_GOLD_COST, 8, func():
			if _Prog.unlock_hidden_skill(hid): refresh(); changed.emit()
		, "gold" if can_open else "normal")
		btn.disabled = not can_open
	else:
		var cost: int = GameState.get_skill_upgrade_cost(sk.id)
		var can_up: bool = (hero_unlocked and slv < 5 and GameState.gold >= cost)
		btn = _btn("MAX" if slv >= 5 else "Nâng %dV" % cost, 8, func():
			if GameState.upgrade_skill(sk.id): refresh(); changed.emit()
		, "green" if can_up else "normal")
		btn.disabled = not can_up
	btn.custom_minimum_size = Vector2(64, 20)
	row.add_child(btn)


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


func _tex_rect(tex: Texture2D, sz: Vector2) -> TextureRect:
	var t := TextureRect.new()
	t.custom_minimum_size = sz
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.texture = tex
	return t
