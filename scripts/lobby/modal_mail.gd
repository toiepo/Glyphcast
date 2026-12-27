class_name ModalMail
extends PanelContainer

signal closed
signal changed

const _Meta := preload("res://scripts/data/lobby_meta_service.gd")

var _sel_id: String = ""
var _list: VBoxContainer = null
var _detail: VBoxContainer = null
var _claim_all_btn: Button = null
var _del_btn: Button = null


func _init() -> void:
	visible = false
	add_theme_stylebox_override("panel", _glass(Color(0.051, 0.075, 0.129, 0.92), Color(0.831, 0.686, 0.216, 0.72), 1, 5, 6, 5))
	position = Vector2(22, 26)
	size = Vector2(436, 220)

	var root := VBoxContainer.new(); root.add_theme_constant_override("separation", 4); add_child(root)
	var hdr := HBoxContainer.new(); hdr.add_theme_constant_override("separation", 4); root.add_child(hdr)
	var title := _lbl("HỘP THƯ HỆ THỐNG", 9, Color(0.97, 0.85, 0.39))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL; hdr.add_child(title)
	_del_btn = _btn("Xóa Đã Đọc", 7, func():
		if _Meta.delete_claimed_mails() > 0: _sel_id = ""; refresh(); changed.emit()
	, "muted"); _del_btn.custom_minimum_size = Vector2(62, 19); hdr.add_child(_del_btn)
	_claim_all_btn = _btn("Nhận Tất Cả", 7, func(): _Meta.claim_all_mails(); refresh(); changed.emit(), "green")
	_claim_all_btn.custom_minimum_size = Vector2(64, 19); hdr.add_child(_claim_all_btn)
	var cls_b := _btn("Trở Về", 7, func(): closed.emit(), "normal"); cls_b.custom_minimum_size = Vector2(46, 19); hdr.add_child(cls_b)

	var split := HBoxContainer.new(); split.size_flags_vertical = Control.SIZE_EXPAND_FILL; split.add_theme_constant_override("separation", 6); root.add_child(split)
	var lp := PanelContainer.new(); lp.custom_minimum_size = Vector2(156, 0)
	lp.add_theme_stylebox_override("panel", _glass(Color(0.06, 0.085, 0.145, 0.90), Color(0.133, 0.827, 0.933, 0.40), 1, 4, 4, 4))
	split.add_child(lp)
	var sc := ScrollContainer.new(); sc.size_flags_vertical = Control.SIZE_EXPAND_FILL; lp.add_child(sc)
	_list = VBoxContainer.new(); _list.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _list.add_theme_constant_override("separation", 3); sc.add_child(_list)

	var rp := PanelContainer.new(); rp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rp.add_theme_stylebox_override("panel", _glass(Color(0.06, 0.085, 0.145, 0.90), Color(0.831, 0.686, 0.216, 0.45), 1, 4, 8, 6))
	split.add_child(rp)
	_detail = VBoxContainer.new(); _detail.add_theme_constant_override("separation", 6); rp.add_child(_detail)


func open_view() -> void: refresh(); visible = true


func refresh() -> void:
	_claim_all_btn.disabled = not _Meta.has_unclaimed_mail()
	for ch in _list.get_children(): ch.queue_free()
	for ch in _detail.get_children(): ch.queue_free()

	var visible_mails: Array[Dictionary] = []
	var has_claimed := false
	for m in _Meta.MAILS:
		var mid := String(m["id"])
		if _Meta.is_mail_deleted(mid): continue
		visible_mails.append(m)
		if _Meta.is_mail_claimed(mid): has_claimed = true
	_del_btn.disabled = not has_claimed

	if visible_mails.is_empty():
		_detail.add_child(_lbl("Hộp thư trống.", 8, Color(0.75, 0.82, 0.92)))
		return
	var selected_m: Dictionary = visible_mails[0]
	for m in visible_mails:
		if String(m["id"]) == _sel_id: selected_m = m; break
	_sel_id = String(selected_m["id"])

	for m in visible_mails:
		var mid := String(m["id"]); var clm := _Meta.is_mail_claimed(mid); var is_s := (mid == _sel_id)
		var tag := ("• " if not clm else "✓ ") + String(m["title"])
		var b := _btn(tag, 7, func(): _sel_id = mid; refresh(), "gold" if is_s else ("normal" if not clm else "muted"))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.clip_text = true; b.custom_minimum_size = Vector2(0, 26); _list.add_child(b)

	var sel_id := String(selected_m["id"]); var claimed := _Meta.is_mail_claimed(sel_id)
	_detail.add_child(_lbl(String(selected_m["title"]), 9, Color(1.0, 0.90, 0.48)))
	_detail.add_child(_lbl("Người gửi: Ban Quản Trị Sảnh Cổ  •  Hạn: 30 ngày", 7, Color(0.62, 0.84, 0.96)))
	var desc := _lbl(String(selected_m["desc"]), 8, Color(0.92, 0.94, 0.98))
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; desc.size_flags_vertical = Control.SIZE_EXPAND_FILL; _detail.add_child(desc)
	var rw_parts: Array[String] = []
	if int(selected_m["gold"]) > 0: rw_parts.append("+%d Vàng" % int(selected_m["gold"]))
	if int(selected_m["gems"]) > 0: rw_parts.append("+%d KC" % int(selected_m["gems"]))
	if int(selected_m["tickets"]) > 0: rw_parts.append("+%d Vé" % int(selected_m["tickets"]))
	if int(selected_m["charms"]) > 0: rw_parts.append("+%d Bùa" % int(selected_m["charms"]))
	_detail.add_child(_lbl("Đính kèm: " + ", ".join(rw_parts), 7, Color(0.50, 0.96, 0.72)))
	var cb := _btn("ĐÃ NHẬN QUÀ" if claimed else "NHẬN QUÀ", 8, func(): _Meta.claim_mail(sel_id); refresh(); changed.emit(), "muted" if claimed else "gold")
	cb.custom_minimum_size = Vector2(120, 24); cb.disabled = claimed; _detail.add_child(cb)


func _glass(bg: Color, border: Color, bw: int, rad: int, mx: float, my: float) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new(); sb.bg_color = bg; sb.border_color = border; sb.set_border_width_all(bw); sb.set_corner_radius_all(rad)
	sb.content_margin_left = mx; sb.content_margin_right = mx; sb.content_margin_top = my; sb.content_margin_bottom = my; return sb


func _lbl(txt: String, sz: int, col: Color) -> Label:
	var l := Label.new(); l.text = txt; l.add_theme_font_size_override("font_size", sz); l.add_theme_color_override("font_color", col); l.add_theme_constant_override("outline_size", 2); return l


func _btn(txt: String, sz: int, cb: Callable, style: String) -> Button:
	var b := Button.new(); b.text = txt; b.add_theme_font_size_override("font_size", sz); PixelUiTheme.style_button(b, style); b.pressed.connect(cb); return b
