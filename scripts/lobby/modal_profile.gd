class_name ModalProfile
extends PanelContainer

signal closed
signal changed

const _Prog := preload("res://scripts/data/progression_service.gd")
const _Meta := preload("res://scripts/data/lobby_meta_service.gd")
const _Chap := preload("res://scripts/data/chapter_catalog.gd")
const _Stats := preload("res://scripts/entities/player_stats_helper.gd")
const _Cache := preload("res://scripts/vfx/procedural_sprite_cache.gd")

var _portrait: TextureRect = null
var _name_lbl: Label = null
var _meta_lbl: Label = null
var _stats_lbl: Label = null
var _name_input: LineEdit = null
var _titles_box: GridContainer = null


func _init() -> void:
	visible = false
	add_theme_stylebox_override("panel", _glass(Color(0.051, 0.075, 0.129, 0.92), Color(0.831, 0.686, 0.216, 0.78), 1, 5, 6, 5))
	position = Vector2(36, 26)
	size = Vector2(408, 222)

	var root := VBoxContainer.new(); root.add_theme_constant_override("separation", 4); add_child(root)
	var hdr := HBoxContainer.new(); hdr.add_theme_constant_override("separation", 6); root.add_child(hdr)
	var title := _lbl("HỒ SƠ NGƯỜI CHƠI", 9, Color(0.97, 0.85, 0.39))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL; hdr.add_child(title)
	var cls_b := _btn("Trở Về", 7, func(): closed.emit(), "normal"); cls_b.custom_minimum_size = Vector2(48, 19); hdr.add_child(cls_b)

	var top := PanelContainer.new()
	top.add_theme_stylebox_override("panel", _glass(Color(0.07, 0.10, 0.17, 0.88), Color(0.133, 0.827, 0.933, 0.45), 1, 4, 5, 4))
	root.add_child(top)
	var trow := HBoxContainer.new(); trow.add_theme_constant_override("separation", 6); top.add_child(trow)
	_portrait = TextureRect.new(); _portrait.custom_minimum_size = Vector2(38, 38)
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; _portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	trow.add_child(_portrait)
	var info := VBoxContainer.new(); info.size_flags_horizontal = Control.SIZE_EXPAND_FILL; info.add_theme_constant_override("separation", 1); trow.add_child(info)
	_name_lbl = _lbl("", 9, Color(1.0, 0.96, 0.88)); info.add_child(_name_lbl)
	_meta_lbl = _lbl("", 7, Color(0.62, 0.92, 1.0)); info.add_child(_meta_lbl)

	var nrow := HBoxContainer.new(); nrow.add_theme_constant_override("separation", 4); root.add_child(nrow)
	nrow.add_child(_lbl("Tên hiển thị:", 7, Color(0.88, 0.92, 0.98)))
	_name_input = LineEdit.new(); _name_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_input.max_length = 18; _name_input.add_theme_font_size_override("font_size", 7); nrow.add_child(_name_input)
	var save_b := _btn("Lưu Tên", 7, func():
		if _Meta.set_player_name(_name_input.text): refresh(); changed.emit()
	, "teal"); save_b.custom_minimum_size = Vector2(56, 19); nrow.add_child(save_b)

	var stat_card := PanelContainer.new()
	stat_card.add_theme_stylebox_override("panel", _glass(Color(0.07, 0.10, 0.17, 0.88), Color(0.831, 0.686, 0.216, 0.40), 1, 4, 6, 4))
	root.add_child(stat_card)
	_stats_lbl = _lbl("", 7, Color(0.95, 0.96, 0.98)); _stats_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; stat_card.add_child(_stats_lbl)

	root.add_child(_lbl("DANH HIỆU (Nhấn để đổi):", 7, Color(0.97, 0.85, 0.39)))
	_titles_box = GridContainer.new(); _titles_box.columns = 2
	_titles_box.add_theme_constant_override("h_separation", 5); _titles_box.add_theme_constant_override("v_separation", 4)
	root.add_child(_titles_box)


func open_view() -> void: refresh(); visible = true


func refresh() -> void:
	var h: HeroData = GameState.get_selected_hero()
	var plv: int = _Prog.get_player_level()
	var pxp: int = _Prog.get_player_xp()
	var preq: int = _Prog.xp_required_for_level(plv)
	var stars: int = _Meta.get_hero_stars(h.id)
	var max_hp: float = _Stats.compute_max_hp(h)
	var atk: float = _Stats.compute_auto_dmg(h)
	var sp_pct: int = int(round(GameState.get_skill_power_mult() * 100.0))
	var crit_pct: int = int(round(_Prog.get_crit_chance() * 100.0))
	var power: int = int(round(max_hp + atk * 18.0 + float(sp_pct) * 2.0))
	var cleared: int = _Chap.get_cleared_chapter_count()

	_portrait.texture = _Cache.get_portrait(String(h.id))
	_name_lbl.text = "%s • Lv.%d %s (%s)" % [_Meta.get_player_name(), plv, h.display_name, "★".repeat(stars)]
	_meta_lbl.text = "Danh hiệu: %s  |  EXP: %d/%d  |  Đạo Tâm: %d/4 Bí Cảnh" % [_Meta.get_player_title(), pxp, preq, cleared]
	_name_input.text = _Meta.get_player_name()
	_stats_lbl.text = "Lực Chiến: %d   |   HP: %d   |   MP: 100   |   ATK: %.1f\nDEF: %d   |   Chí Mạng: %d%%   |   Kỹ Năng: %d%%   |   Vé: %d" % [
		power, int(round(max_hp)), atk, 12 + plv * 2, crit_pct, sp_pct, _Meta.get_tickets()
	]

	for ch in _titles_box.get_children(): ch.queue_free()
	var cur_t: String = _Meta.get_player_title()
	for ts in _Meta.TITLES:
		var t_str := String(ts)
		var b := _btn(t_str, 7, func(): _Meta.set_player_title(t_str); refresh(); changed.emit(), "gold" if t_str == cur_t else "normal")
		b.custom_minimum_size = Vector2(0, 20); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _titles_box.add_child(b)


func _glass(bg: Color, border: Color, bw: int, rad: int, mx: float, my: float) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new(); sb.bg_color = bg; sb.border_color = border; sb.set_border_width_all(bw); sb.set_corner_radius_all(rad)
	sb.content_margin_left = mx; sb.content_margin_right = mx; sb.content_margin_top = my; sb.content_margin_bottom = my; return sb


func _lbl(txt: String, sz: int, col: Color) -> Label:
	var l := Label.new(); l.text = txt; l.add_theme_font_size_override("font_size", sz); l.add_theme_color_override("font_color", col); l.add_theme_constant_override("outline_size", 2); return l


func _btn(txt: String, sz: int, cb: Callable, style: String) -> Button:
	var b := Button.new(); b.text = txt; b.add_theme_font_size_override("font_size", sz); PixelUiTheme.style_button(b, style); b.pressed.connect(cb); return b
