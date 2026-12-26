class_name ModalQuests
extends PanelContainer

signal closed
signal changed

const _QCat := preload("res://scripts/data/quest_catalog.gd")
const _QServ := preload("res://scripts/data/quest_service.gd")
const _Prog := preload("res://scripts/data/progression_service.gd")

var _lvl_lbl: Label = null
var _list: VBoxContainer = null


func _init() -> void:
	visible = false
	add_theme_stylebox_override("panel", PixelUiTheme.make_panel_box("teal"))
	position = Vector2(18, 26)
	size = Vector2(444, 226)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 4)
	add_child(root)

	var hdr := HBoxContainer.new(); hdr.add_theme_constant_override("separation", 6); root.add_child(hdr)
	var title := Label.new(); title.text = "NHIỆM VỤ & MỞ KHÓA"; title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 10); title.add_theme_color_override("font_color", Color(0.58, 0.92, 1.0)); hdr.add_child(title)
	_lvl_lbl = Label.new(); _lvl_lbl.add_theme_font_size_override("font_size", 8); _lvl_lbl.add_theme_color_override("font_color", Color(1.0, 0.9, 0.45)); hdr.add_child(_lvl_lbl)
	var cls := Button.new(); cls.text = "Đóng"; cls.add_theme_font_size_override("font_size", 8); cls.pressed.connect(func(): closed.emit()); hdr.add_child(cls)
	var scroll := ScrollContainer.new(); scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL; root.add_child(scroll)
	_list = VBoxContainer.new(); _list.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _list.add_theme_constant_override("separation", 4); scroll.add_child(_list)


func open_view() -> void:
	refresh()
	visible = true


func refresh() -> void:
	var plv: int = _Prog.get_player_level()
	var pxp: int = _Prog.get_player_xp()
	var req: int = _Prog.xp_required_for_level(plv)
	_lvl_lbl.text = "Cấp Người Chơi: %d (%d/%d XP)" % [plv, pxp, req]
	for c in _list.get_children():
		c.queue_free()

	for q in _QCat.QUESTS:
		_list.add_child(_build_quest_card(q))


func _build_quest_card(q: Dictionary) -> PanelContainer:
	var qid: String = String(q["id"])
	var claimed: bool = _QServ.is_claimed(qid)
	var can_claim: bool = _QServ.can_claim(qid)
	var lv_met: bool = _QServ.is_level_met(qid)
	var req_lv: int = int(q["req_player_level"])
	var cur: int = mini(_QServ.get_progress(qid), int(q["target_count"]))
	var tgt: int = int(q["target_count"])
	var is_hero_q: bool = not String(q.get("unlock_hero_id", "")).is_empty()

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", PixelUiTheme.make_panel_box("gold" if (can_claim or is_hero_q) else "teal"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	card.add_child(row)

	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 2)
	row.add_child(left)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 5)
	left.add_child(top)
	var t_lbl := Label.new()
	t_lbl.text = ("%s%s" % ["[TƯỚNG] " if is_hero_q else "", String(q["title"])])
	t_lbl.add_theme_font_size_override("font_size", 8)
	t_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.36) if is_hero_q else Color(0.96, 0.98, 1.0))
	top.add_child(t_lbl)
	if req_lv > 1:
		var g_lbl := Label.new()
		g_lbl.text = "(Cấp %d+ %s)" % [req_lv, "✓" if lv_met else "✗"]
		g_lbl.add_theme_font_size_override("font_size", 7)
		g_lbl.add_theme_color_override("font_color", Color(0.45, 0.95, 0.58) if lv_met else Color(1.0, 0.45, 0.42))
		top.add_child(g_lbl)

	var desc := Label.new()
	desc.text = "%s — Thưởng: %s" % [String(q["desc"]), _format_reward(q)]
	desc.add_theme_font_size_override("font_size", 7)
	desc.add_theme_color_override("font_color", Color(0.84, 0.88, 0.96))
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left.add_child(desc)

	var prog_row := HBoxContainer.new()
	prog_row.add_theme_constant_override("separation", 4)
	left.add_child(prog_row)
	var bar := ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = float(maxi(1, tgt))
	bar.value = float(cur)
	bar.show_percentage = false
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.custom_minimum_size = Vector2(0, 8)
	prog_row.add_child(bar)
	var p_lbl := Label.new()
	p_lbl.text = "%d/%d" % [cur, tgt]
	p_lbl.add_theme_font_size_override("font_size", 7)
	prog_row.add_child(p_lbl)

	var btn := Button.new()
	btn.custom_minimum_size = Vector2(60, 26)
	btn.add_theme_font_size_override("font_size", 8)
	btn.text = "Đã nhận" if claimed else ("Nhận" if can_claim else "Chưa đạt")
	btn.disabled = not can_claim
	btn.modulate = Color(0.45, 1.0, 0.6) if can_claim else Color(0.76, 0.78, 0.85)
	btn.pressed.connect(func():
		if _QServ.claim_quest(qid):
			refresh(); changed.emit()
	)
	row.add_child(btn)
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
