class_name ModalEvents
extends PanelContainer

signal closed
signal changed

const _Meta := preload("res://scripts/data/lobby_meta_service.gd")
const TAB_NAMES := ["Điểm Danh 7 Ngày", "Mốc Vượt Bí Cảnh"]

var _tab: int = 0
var _tab_btns: Array[Button] = []
var _body: VBoxContainer = null


func _init() -> void:
	visible = false
	add_theme_stylebox_override("panel", _glass(Color(0.051, 0.075, 0.129, 0.92), Color(0.831, 0.686, 0.216, 0.72), 1, 5, 6, 5))
	position = Vector2(24, 26)
	size = Vector2(432, 220)

	var root := VBoxContainer.new(); root.add_theme_constant_override("separation", 5); add_child(root)
	var hdr := HBoxContainer.new(); hdr.add_theme_constant_override("separation", 5); root.add_child(hdr)
	var title := _lbl("SỰ KIỆN BÍ CẢNH", 9, Color(0.97, 0.85, 0.39))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL; hdr.add_child(title)
	for i in range(TAB_NAMES.size()):
		var ti: int = i
		var tb := _btn(TAB_NAMES[i], 7, func(): select_tab(ti), "normal")
		tb.custom_minimum_size = Vector2(96, 19); hdr.add_child(tb); _tab_btns.append(tb)
	var cls_b := _btn("Trở Về", 7, func(): closed.emit(), "normal"); cls_b.custom_minimum_size = Vector2(46, 19); hdr.add_child(cls_b)

	_body = VBoxContainer.new(); _body.size_flags_vertical = Control.SIZE_EXPAND_FILL; _body.add_theme_constant_override("separation", 5); root.add_child(_body)


func open_view() -> void: refresh(); visible = true
func select_tab(tab_idx: int) -> void: _tab = clampi(tab_idx, 0, 1); refresh()


func refresh() -> void:
	for i in range(_tab_btns.size()):
		PixelUiTheme.style_button(_tab_btns[i], "gold" if i == _tab else "normal")
	for ch in _body.get_children(): ch.queue_free()
	if _tab == 0: _build_checkin()
	else: _build_milestones()


func _build_checkin() -> void:
	var day_done: int = _Meta.get_checkin_day()
	var can_claim: bool = _Meta.can_claim_checkin_today()
	var grid := GridContainer.new(); grid.columns = 4; grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 5); grid.add_theme_constant_override("v_separation", 5); _body.add_child(grid)
	for rw in _Meta.CHECKIN_REWARDS:
		var d: int = int(rw["day"]); var claimed: bool = (d <= day_done); var is_today: bool = (d == day_done + 1 and can_claim)
		var bc: Color = Color(0.35, 0.88, 0.55) if claimed else (Color(0.98, 0.84, 0.30) if is_today else Color(0.35, 0.44, 0.56))
		var card := PanelContainer.new(); card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.add_theme_stylebox_override("panel", _glass(Color(0.08, 0.12, 0.14, 0.92) if claimed else (Color(0.14, 0.12, 0.08, 0.94) if is_today else Color(0.07, 0.09, 0.15, 0.90)), bc, 2 if is_today else 1, 4, 4, 4))
		var v := VBoxContainer.new(); v.alignment = BoxContainer.ALIGNMENT_CENTER; v.add_theme_constant_override("separation", 2); card.add_child(v)
		var dl := _lbl("Ngày %d" % d, 7, Color(1.0, 0.92, 0.62) if is_today else Color(0.90, 0.92, 0.98)); dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(dl)
		var rwl := _lbl(String(rw["label"]), 8, Color(0.55, 0.96, 0.72) if claimed else Color(1.0, 0.88, 0.36)); rwl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(rwl)
		var stl := _lbl("Đã nhận" if claimed else ("Hôm nay" if is_today else "Sắp tới"), 7, bc); stl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; v.add_child(stl)
		grid.add_child(card)
	var status := _lbl("Hôm nay có thể nhận thưởng Ngày %d/7!" % (day_done + 1) if can_claim else ("Đã nhận đủ 7 ngày!" if day_done >= 7 else "Đã điểm danh hôm nay (%d/7)." % day_done), 7, Color(0.68, 0.94, 1.0))
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _body.add_child(status)
	var cb := _btn("Điểm Danh Nhận Quà", 8, func(): if _Meta.claim_checkin_today(): refresh(); changed.emit(), "gold")
	cb.custom_minimum_size = Vector2(150, 24); cb.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; cb.disabled = not can_claim; _body.add_child(cb)


func _build_milestones() -> void:
	for i in range(_Meta.CHAPTER_MILESTONES.size()):
		var ms: Dictionary = _Meta.CHAPTER_MILESTONES[i]
		var claimed := _Meta.is_milestone_claimed(i); var ready := _Meta.can_claim_milestone(i)
		var idx := i
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _glass(Color(0.07, 0.10, 0.17, 0.90), Color(0.98, 0.84, 0.30) if ready else Color(0.133, 0.827, 0.933, 0.40), 1, 4, 6, 4))
		_body.add_child(card)
		var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 6); card.add_child(row)
		var info := VBoxContainer.new(); info.size_flags_horizontal = Control.SIZE_EXPAND_FILL; info.add_theme_constant_override("separation", 1); row.add_child(info)
		info.add_child(_lbl(String(ms["title"]), 8, Color(1.0, 0.92, 0.62) if ready else Color(0.90, 0.94, 0.98)))
		info.add_child(_lbl("Quà: +%dV, +%dKC, +%d Vé, +%d Đá Rèn" % [int(ms["gold"]), int(ms["gems"]), int(ms["tickets"]), int(ms["stones"])], 7, Color(0.55, 0.96, 0.72)))
		var b := _btn("Đã nhận" if claimed else ("Nhận" if ready else "Chưa đạt"), 7, func(): if _Meta.claim_milestone(idx): refresh(); changed.emit(), "green" if ready else "muted")
		b.custom_minimum_size = Vector2(58, 22); b.disabled = not ready; b.size_flags_vertical = Control.SIZE_SHRINK_CENTER; row.add_child(b)


func _glass(bg: Color, border: Color, bw: int, rad: int, mx: float, my: float) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new(); sb.bg_color = bg; sb.border_color = border; sb.set_border_width_all(bw); sb.set_corner_radius_all(rad)
	sb.content_margin_left = mx; sb.content_margin_right = mx; sb.content_margin_top = my; sb.content_margin_bottom = my; return sb


func _lbl(txt: String, sz: int, col: Color) -> Label:
	var l := Label.new(); l.text = txt; l.add_theme_font_size_override("font_size", sz); l.add_theme_color_override("font_color", col); l.add_theme_constant_override("outline_size", 2); return l


func _btn(txt: String, sz: int, cb: Callable, style: String) -> Button:
	var b := Button.new(); b.text = txt; b.add_theme_font_size_override("font_size", sz); PixelUiTheme.style_button(b, style); b.pressed.connect(cb); return b
