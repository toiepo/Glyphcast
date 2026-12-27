class_name ModalQuests
extends PanelContainer

signal closed
signal changed

const _QCat := preload("res://scripts/data/quest_catalog.gd")
const _QServ := preload("res://scripts/data/quest_service.gd")
const _Prog := preload("res://scripts/data/progression_service.gd")
const TAB_NAMES := ["Hằng Ngày", "Cốt Truyện", "Thành Tựu"]

var _tab: int = 0
var _tab_btns: Array[Button] = []
var _lvl_lbl: Label = null
var _claim_all_btn: Button = null
var _list: VBoxContainer = null


func _init() -> void:
	visible = false
	add_theme_stylebox_override("panel", _glass(Color(0.051, 0.075, 0.129, 0.92), Color(0.133, 0.827, 0.933, 0.68), 1, 5, 6, 5))
	position = Vector2(14, 22)
	size = Vector2(452, 232)

	var root := VBoxContainer.new(); root.add_theme_constant_override("separation", 4); add_child(root)
	var hdr := HBoxContainer.new(); hdr.add_theme_constant_override("separation", 4); root.add_child(hdr)
	var title := _lbl("NHIỆM VỤ & MỞ KHÓA", 9, Color(0.58, 0.94, 1.0))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL; hdr.add_child(title)
	_lvl_lbl = _lbl("", 7, Color(1.0, 0.88, 0.36)); hdr.add_child(_lvl_lbl)
	_claim_all_btn = _btn("Nhận Tất Cả", 7, _on_claim_all, "green"); _claim_all_btn.custom_minimum_size = Vector2(64, 19); hdr.add_child(_claim_all_btn)
	var cls := _btn("Trở Về", 7, func(): closed.emit(), "normal"); cls.custom_minimum_size = Vector2(46, 19); hdr.add_child(cls)

	var tabs := HBoxContainer.new(); tabs.add_theme_constant_override("separation", 4); root.add_child(tabs)
	for i in range(TAB_NAMES.size()):
		var ti: int = i
		var tb := _btn(TAB_NAMES[i], 7, func(): select_tab(ti), "normal")
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL; tb.custom_minimum_size = Vector2(0, 19)
		tabs.add_child(tb); _tab_btns.append(tb)

	var scroll := ScrollContainer.new(); scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL; root.add_child(scroll)
	_list = VBoxContainer.new(); _list.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _list.add_theme_constant_override("separation", 4); scroll.add_child(_list)


func open_view() -> void: refresh(); visible = true
func select_tab(tab_idx: int) -> void: _tab = clampi(tab_idx, 0, 2); refresh()


func _quest_bucket(q: Dictionary) -> int:
	if not String(q.get("unlock_hero_id", "")).is_empty(): return 1
	var qid := String(q.get("id", ""))
	if qid.contains("stage") or qid.contains("boss"): return 1
	if int(q.get("target_count", 1)) >= 20 or qid.contains("combo") or qid.contains("enh"): return 2
	return 0


func _on_claim_all() -> void:
	var any := false
	for q in _QCat.QUESTS:
		if _QServ.claim_quest(String(q["id"])): any = true
	if any: refresh(); changed.emit()


func refresh() -> void:
	for i in range(_tab_btns.size()):
		PixelUiTheme.style_button(_tab_btns[i], "gold" if i == _tab else "normal")
	var plv: int = _Prog.get_player_level()
	_lvl_lbl.text = "Lv.%d (%d/%d XP)" % [plv, _Prog.get_player_xp(), _Prog.xp_required_for_level(plv)]
	var can_any := false
	for q in _QCat.QUESTS:
		if _QServ.can_claim(String(q["id"])): can_any = true; break
	_claim_all_btn.disabled = not can_any
	for c in _list.get_children(): c.queue_free()
	var shown := 0
	for q in _QCat.QUESTS:
		if _quest_bucket(q) == _tab:
			_list.add_child(_build_quest_card(q)); shown += 1
	if shown == 0:
		_list.add_child(_lbl("Chưa có nhiệm vụ mới trong mục này.", 7, Color(0.76, 0.84, 0.94)))


func _build_quest_card(q: Dictionary) -> PanelContainer:
	var qid: String = String(q["id"])
	var claimed: bool = _QServ.is_claimed(qid); var can_claim: bool = _QServ.can_claim(qid)
	var cur: int = mini(_QServ.get_progress(qid), int(q["target_count"])); var tgt: int = int(q["target_count"])
	var is_hero_q: bool = not String(q.get("unlock_hero_id", "")).is_empty()
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _glass(Color(0.07, 0.10, 0.17, 0.90), Color(0.95, 0.80, 0.34) if (can_claim or is_hero_q) else Color(0.133, 0.827, 0.933, 0.45), 1, 4, 6, 4))
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 6); card.add_child(row)
	var left := VBoxContainer.new(); left.size_flags_horizontal = Control.SIZE_EXPAND_FILL; left.add_theme_constant_override("separation", 2); row.add_child(left)
	left.add_child(_lbl("%s%s" % ["[TƯỚNG] " if is_hero_q else "", String(q["title"])], 8, Color(1.0, 0.88, 0.38) if is_hero_q else Color(1.0, 0.97, 0.91)))
	var d_lbl := _lbl("%s — Thưởng: %s" % [String(q["desc"]), _format_reward(q)], 7, Color(0.84, 0.90, 0.98))
	d_lbl.clip_text = true; left.add_child(d_lbl)
	var pr := HBoxContainer.new(); pr.add_theme_constant_override("separation", 4); left.add_child(pr)
	var bar := ProgressBar.new(); bar.min_value = 0.0; bar.max_value = float(maxi(1, tgt)); bar.value = float(cur)
	bar.show_percentage = false; bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL; bar.custom_minimum_size = Vector2(0, 7)
	bar.add_theme_stylebox_override("fill", PixelUiTheme.make_progress_fill("gold" if can_claim else "teal")); pr.add_child(bar)
	pr.add_child(_lbl("%d/%d" % [cur, tgt], 7, Color(0.95, 0.92, 0.72)))
	var btn := _btn("Đã nhận" if claimed else ("Nhận" if can_claim else "Chưa đạt"), 7, func():
		if _QServ.claim_quest(qid): refresh(); changed.emit()
	, "green" if can_claim else "muted")
	btn.custom_minimum_size = Vector2(58, 22); btn.disabled = not can_claim; btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER; row.add_child(btn)
	return card


func _format_reward(q: Dictionary) -> String:
	var parts: Array[String] = []
	if int(q["reward_gold"]) > 0: parts.append("%dV" % int(q["reward_gold"]))
	if int(q["reward_xp"]) > 0: parts.append("%dXP" % int(q["reward_xp"]))
	if int(q["reward_charms"]) > 0: parts.append("%d Bùa" % int(q["reward_charms"]))
	if bool(q.get("reward_rare_equip", false)): parts.append("1 Đồ Hiếm")
	var hid := String(q.get("unlock_hero_id", ""))
	if not hid.is_empty():
		var h := GameState.all_heroes.get(StringName(hid)) as HeroData
		parts.append("Mở %s" % (h.display_name if h != null else hid))
	return " + ".join(parts)


func _glass(bg: Color, border: Color, bw: int, rad: int, mx: float, my: float) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new(); sb.bg_color = bg; sb.border_color = border; sb.set_border_width_all(bw); sb.set_corner_radius_all(rad)
	sb.content_margin_left = mx; sb.content_margin_right = mx; sb.content_margin_top = my; sb.content_margin_bottom = my; return sb


func _lbl(txt: String, sz: int, col: Color) -> Label:
	var l := Label.new(); l.text = txt; l.add_theme_font_size_override("font_size", sz); l.add_theme_color_override("font_color", col); l.add_theme_constant_override("outline_size", 2); return l


func _btn(txt: String, sz: int, cb: Callable, style: String) -> Button:
	var b := Button.new(); b.text = txt; b.add_theme_font_size_override("font_size", sz); PixelUiTheme.style_button(b, style); b.pressed.connect(cb); return b
