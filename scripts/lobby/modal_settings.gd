class_name ModalSettings
extends PanelContainer

signal closed
signal changed
signal audio_toggled

const _Meta := preload("res://scripts/data/lobby_meta_service.gd")
const JOY_LABELS := ["Tự động", "Luôn hiện", "Ẩn khi dùng phím"]

var _audio_btn: Button = null
var _joy_btn: Button = null
var _dmg_btn: Button = null
var _code_input: LineEdit = null
var _code_status: Label = null


func _init() -> void:
	visible = false
	add_theme_stylebox_override("panel", _glass(Color(0.051, 0.075, 0.129, 0.92), Color(0.831, 0.686, 0.216, 0.72), 1, 5, 6, 5))
	position = Vector2(46, 26)
	size = Vector2(388, 222)

	var root := VBoxContainer.new(); root.add_theme_constant_override("separation", 5); add_child(root)
	var hdr := HBoxContainer.new(); hdr.add_theme_constant_override("separation", 6); root.add_child(hdr)
	var title := _lbl("CÀI ĐẶT HỆ THỐNG", 9, Color(0.97, 0.85, 0.39))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL; hdr.add_child(title)
	var cls_b := _btn("Trở Về", 7, func(): closed.emit(), "normal"); cls_b.custom_minimum_size = Vector2(48, 19); hdr.add_child(cls_b)

	var audio_card := _sub_card(root)
	var arow := HBoxContainer.new(); arow.add_theme_constant_override("separation", 6); audio_card.add_child(arow)
	var albl := _lbl("Âm lượng trò chơi (BGM & SFX)", 7, Color(0.95, 0.96, 0.98)); albl.size_flags_horizontal = Control.SIZE_EXPAND_FILL; arow.add_child(albl)
	_audio_btn = _btn("Âm thanh: BẬT", 7, func(): GameState.toggle_sfx_muted(); refresh(); audio_toggled.emit(); changed.emit(), "green")
	_audio_btn.custom_minimum_size = Vector2(96, 20); arow.add_child(_audio_btn)

	var ctrl_card := _sub_card(root)
	var crow := HBoxContainer.new(); crow.add_theme_constant_override("separation", 6); ctrl_card.add_child(crow)
	var jlbl := _lbl("Chế độ Joystick:", 7, Color(0.92, 0.94, 0.98)); jlbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL; crow.add_child(jlbl)
	_joy_btn = _btn("", 7, func():
		SaveManager.data["joystick_mode"] = (int(SaveManager.data.get("joystick_mode", 0)) + 1) % 3
		SaveManager.save_now(); refresh(); changed.emit()
	, "teal"); _joy_btn.custom_minimum_size = Vector2(96, 20); crow.add_child(_joy_btn)

	var drow := HBoxContainer.new(); drow.add_theme_constant_override("separation", 6); _sub_card(root).add_child(drow)
	var dlbl := _lbl("Hiện số sát thương & hiệu ứng:", 7, Color(0.92, 0.94, 0.98)); dlbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL; drow.add_child(dlbl)
	_dmg_btn = _btn("", 7, func():
		SaveManager.data["show_damage_numbers"] = not bool(SaveManager.data.get("show_damage_numbers", true))
		SaveManager.save_now(); refresh()
	, "normal"); _dmg_btn.custom_minimum_size = Vector2(62, 20); drow.add_child(_dmg_btn)
	var save_b := _btn("Lưu Ngay", 7, func(): SaveManager.save_now(); _code_status.text = "Đã lưu dữ liệu thành công!"; _code_status.add_theme_color_override("font_color", Color(0.45, 0.96, 0.68)), "gold")
	save_b.custom_minimum_size = Vector2(58, 20); drow.add_child(save_b)

	var gv := VBoxContainer.new(); gv.add_theme_constant_override("separation", 3); _sub_card(root).add_child(gv)
	gv.add_child(_lbl("MÃ QUÀ TẶNG (GIFTCODE):", 7, Color(0.97, 0.85, 0.39)))
	var grow := HBoxContainer.new(); grow.add_theme_constant_override("separation", 5); gv.add_child(grow)
	_code_input = LineEdit.new(); _code_input.placeholder_text = "Nhập mã (VD: GLYPH2026)"
	_code_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _code_input.add_theme_font_size_override("font_size", 7); grow.add_child(_code_input)
	var rb := _btn("Nhận Quà", 7, _on_redeem, "gold"); rb.custom_minimum_size = Vector2(64, 20); grow.add_child(rb)
	_code_status = _lbl("Thử mã: GLYPH2026 • SANCTUARY • HEROTEST", 7, Color(0.68, 0.88, 1.0)); gv.add_child(_code_status)


func open_view() -> void:
	_code_status.text = "Thử mã: GLYPH2026 • SANCTUARY • HEROTEST"
	_code_status.add_theme_color_override("font_color", Color(0.68, 0.88, 1.0))
	refresh(); visible = true


func refresh() -> void:
	var muted: bool = GameState.is_sfx_muted()
	_audio_btn.text = "Âm thanh: TẮT" if muted else "Âm thanh: BẬT"
	PixelUiTheme.style_button(_audio_btn, "crimson" if muted else "green")
	var jmode: int = clampi(int(SaveManager.data.get("joystick_mode", 0)), 0, 2)
	_joy_btn.text = String(JOY_LABELS[jmode])
	var dmg_on: bool = bool(SaveManager.data.get("show_damage_numbers", true))
	_dmg_btn.text = "BẬT" if dmg_on else "TẮT"
	PixelUiTheme.style_button(_dmg_btn, "green" if dmg_on else "muted")


func _on_redeem() -> void:
	var res: Dictionary = _Meta.redeem_giftcode(_code_input.text)
	_code_status.text = String(res["msg"])
	_code_status.add_theme_color_override("font_color", Color(0.55, 0.96, 0.72) if bool(res["ok"]) else Color(1.0, 0.56, 0.50))
	if bool(res["ok"]): _code_input.text = ""; changed.emit()


func _sub_card(parent: VBoxContainer) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", _glass(Color(0.07, 0.10, 0.17, 0.88), Color(0.133, 0.827, 0.933, 0.36), 1, 4, 6, 4))
	parent.add_child(pc); return pc


func _glass(bg: Color, border: Color, bw: int, rad: int, mx: float, my: float) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new(); sb.bg_color = bg; sb.border_color = border; sb.set_border_width_all(bw); sb.set_corner_radius_all(rad)
	sb.content_margin_left = mx; sb.content_margin_right = mx; sb.content_margin_top = my; sb.content_margin_bottom = my; return sb


func _lbl(txt: String, sz: int, col: Color) -> Label:
	var l := Label.new(); l.text = txt; l.add_theme_font_size_override("font_size", sz); l.add_theme_color_override("font_color", col); l.add_theme_constant_override("outline_size", 2); return l


func _btn(txt: String, sz: int, cb: Callable, style: String) -> Button:
	var b := Button.new(); b.text = txt; b.add_theme_font_size_override("font_size", sz); PixelUiTheme.style_button(b, style); b.pressed.connect(cb); return b
