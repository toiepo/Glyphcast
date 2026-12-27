class_name HallModals
extends Control

signal hero_changed
signal shop_changed
signal audio_toggled
signal modal_visibility_changed(is_open: bool)

const _Meta := preload("res://scripts/data/lobby_meta_service.gd")
const _Chap := preload("res://scripts/data/chapter_catalog.gd")
const _ModalHeroes := preload("res://scripts/lobby/modal_heroes.gd")
const _ModalShop := preload("res://scripts/lobby/modal_shop.gd")
const _ModalQuests := preload("res://scripts/lobby/modal_quests.gd")
const _ModalInventory := preload("res://scripts/lobby/modal_inventory.gd")
const _ModalForge := preload("res://scripts/lobby/modal_forge.gd")
const _ModalSummon := preload("res://scripts/lobby/modal_summon.gd")
const _ModalProfile := preload("res://scripts/lobby/modal_profile.gd")
const _ModalMail := preload("res://scripts/lobby/modal_mail.gd")
const _ModalEvents := preload("res://scripts/lobby/modal_events.gd")
const _ModalSettings := preload("res://scripts/lobby/modal_settings.gd")

var _dim: ColorRect = null
var _gate_panel: PanelContainer = null
var _heroes_modal: PanelContainer = null
var _shop_modal: PanelContainer = null
var _quests_modal: PanelContainer = null
var _inventory_modal: PanelContainer = null
var _forge_modal: PanelContainer = null
var _summon_modal: PanelContainer = null
var _profile_modal: PanelContainer = null
var _mail_modal: PanelContainer = null
var _events_modal: PanelContainer = null
var _settings_modal: PanelContainer = null

var _stage_lbl: Label = null
var _stage_prev: Button = null
var _stage_next: Button = null
var _enter_btn: Button = null
var _endless_btn: Button = null
var _dossier_title: Label = null
var _dossier_desc: Label = null
var _dossier_tags: Label = null
var _dao_tam_lbl: Label = null
var _chapter_btns: Array[Button] = []


func _ready() -> void:
	PixelUiTheme.apply_to_tree(self)
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	position = Vector2.ZERO
	size = Vector2(480, 270)
	z_index = 40
	_dim = ColorRect.new()
	_dim.color = Color(0.02, 0.015, 0.04, 0.78)
	_dim.size = Vector2(480, 270)
	add_child(_dim)
	_build_gate_modal()
	_heroes_modal = _ModalHeroes.new()
	_heroes_modal.closed.connect(close_all)
	_heroes_modal.changed.connect(func(): hero_changed.emit())
	_heroes_modal.training_requested.connect(start_training)
	add_child(_heroes_modal)
	_shop_modal = _ModalShop.new()
	_shop_modal.closed.connect(close_all)
	_shop_modal.changed.connect(func(): shop_changed.emit())
	add_child(_shop_modal)
	_quests_modal = _ModalQuests.new()
	_quests_modal.closed.connect(close_all)
	_quests_modal.changed.connect(func(): hero_changed.emit(); shop_changed.emit())
	add_child(_quests_modal)
	_inventory_modal = _ModalInventory.new()
	_inventory_modal.closed.connect(close_all)
	_inventory_modal.changed.connect(func(): shop_changed.emit())
	add_child(_inventory_modal)
	_forge_modal = _ModalForge.new()
	_forge_modal.closed.connect(close_all)
	_forge_modal.changed.connect(func(): shop_changed.emit())
	add_child(_forge_modal)
	_summon_modal = _ModalSummon.new()
	_summon_modal.closed.connect(close_all)
	_summon_modal.changed.connect(func(): hero_changed.emit(); shop_changed.emit())
	add_child(_summon_modal)
	_profile_modal = _ModalProfile.new()
	_profile_modal.closed.connect(close_all)
	_profile_modal.changed.connect(func(): shop_changed.emit())
	add_child(_profile_modal)
	_mail_modal = _ModalMail.new()
	_mail_modal.closed.connect(close_all)
	_mail_modal.changed.connect(func(): shop_changed.emit())
	add_child(_mail_modal)
	_events_modal = _ModalEvents.new()
	_events_modal.closed.connect(close_all)
	_events_modal.changed.connect(func(): shop_changed.emit())
	add_child(_events_modal)
	_settings_modal = _ModalSettings.new()
	_settings_modal.closed.connect(close_all)
	_settings_modal.changed.connect(func(): shop_changed.emit())
	_settings_modal.audio_toggled.connect(func(): audio_toggled.emit())
	add_child(_settings_modal)


func _build_gate_modal() -> void:
	_gate_panel = PanelContainer.new()
	_gate_panel.visible = false
	_gate_panel.add_theme_stylebox_override("panel", _glass_box(Color(0.05, 0.07, 0.12, 0.90), Color(0.45, 0.86, 0.96, 0.65), 1, 5, 6, 5))
	_gate_panel.position = Vector2(18, 24)
	_gate_panel.size = Vector2(444, 224)
	add_child(_gate_panel)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 4)
	_gate_panel.add_child(root)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 6)
	root.add_child(hdr)
	var t := Label.new()
	t.text = "HỒI KÝ BÍ CẢNH"
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.add_theme_font_size_override("font_size", 10)
	t.add_theme_color_override("font_color", Color(0.58, 0.96, 1.0))
	t.add_theme_constant_override("outline_size", 2)
	hdr.add_child(t)
	var close_btn := Button.new()
	close_btn.text = "Trở Về"
	close_btn.custom_minimum_size = Vector2(56, 20)
	close_btn.add_theme_font_size_override("font_size", 8)
	PixelUiTheme.style_button(close_btn, "normal")
	close_btn.pressed.connect(close_all)
	hdr.add_child(close_btn)

	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 6)
	root.add_child(split)

	# Left panel (34%): 4 Chapter timeline
	var left := PanelContainer.new()
	left.custom_minimum_size = Vector2(146, 0)
	left.add_theme_stylebox_override("panel", _glass_box(Color(0.06, 0.08, 0.14, 0.88), Color(0.76, 0.64, 0.34, 0.55), 1, 4, 4, 4))
	split.add_child(left)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 4)
	left.add_child(lv)
	_chapter_btns.clear()
	var chapters := _Chap.get_chapters()
	for ci in range(chapters.size()):
		var ch: Dictionary = chapters[ci]
		var st_idx: int = int(ch.get("stage_id", 1))
		var cb := Button.new()
		cb.text = String(ch.get("short_name", ch.get("chapter_name", "")))
		cb.custom_minimum_size = Vector2(0, 26)
		cb.alignment = HORIZONTAL_ALIGNMENT_LEFT
		cb.clip_text = true
		cb.add_theme_font_size_override("font_size", 7)
		cb.pressed.connect(func():
			var mx: int = int(SaveManager.data["max_unlocked_stage"])
			GameState.selected_stage_idx = clampi(st_idx, 1, mx)
			_refresh_gate()
		)
		lv.add_child(cb)
		_chapter_btns.append(cb)
	_dao_tam_lbl = Label.new()
	_dao_tam_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dao_tam_lbl.add_theme_font_size_override("font_size", 7)
	_dao_tam_lbl.add_theme_color_override("font_color", Color(0.56, 0.94, 1.0))
	lv.add_child(_dao_tam_lbl)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	lv.add_child(row)
	_stage_prev = Button.new(); _stage_prev.text = "◀"; _stage_prev.custom_minimum_size = Vector2(22, 20)
	_stage_prev.add_theme_font_size_override("font_size", 8); PixelUiTheme.style_button(_stage_prev, "normal")
	_stage_prev.pressed.connect(func(): GameState.selected_stage_idx = maxi(1, GameState.selected_stage_idx - 1); _refresh_gate())
	row.add_child(_stage_prev)
	_stage_lbl = Label.new()
	_stage_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stage_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stage_lbl.clip_text = true
	_stage_lbl.add_theme_font_size_override("font_size", 7)
	_stage_lbl.add_theme_color_override("font_color", Color(1.0, 0.96, 0.86))
	_stage_lbl.add_theme_constant_override("outline_size", 2)
	row.add_child(_stage_lbl)
	_stage_next = Button.new(); _stage_next.text = "▶"; _stage_next.custom_minimum_size = Vector2(22, 20)
	_stage_next.add_theme_font_size_override("font_size", 8); PixelUiTheme.style_button(_stage_next, "normal")
	_stage_next.pressed.connect(func(): GameState.selected_stage_idx = mini(int(SaveManager.data["max_unlocked_stage"]), GameState.selected_stage_idx + 1); _refresh_gate())
	row.add_child(_stage_next)

	# Right panel (66%): Arena diorama + dossier card + CTAs
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 4)
	split.add_child(right)

	var dio_frame := PanelContainer.new()
	dio_frame.add_theme_stylebox_override("panel", _glass_box(Color(0.04, 0.05, 0.09, 0.96), Color(0.84, 0.68, 0.30, 0.72), 1, 4, 2, 2))
	right.add_child(dio_frame)
	var dio := TextureRect.new()
	dio.custom_minimum_size = Vector2(0, 96)
	dio.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	dio.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	dio.texture = load("res://assets/ui/diorama_chapters.png") as Texture2D if ResourceLoader.exists("res://assets/ui/diorama_chapters.png") else null
	dio_frame.add_child(dio)

	var dossier := PanelContainer.new()
	dossier.add_theme_stylebox_override("panel", _glass_box(Color(0.05, 0.07, 0.12, 0.90), Color(0.38, 0.86, 0.98, 0.55), 1, 4, 6, 4))
	right.add_child(dossier)
	var dv := VBoxContainer.new(); dv.add_theme_constant_override("separation", 1); dossier.add_child(dv)
	_dossier_title = Label.new()
	_dossier_title.add_theme_font_size_override("font_size", 8)
	_dossier_title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.38))
	_dossier_title.add_theme_constant_override("outline_size", 2)
	dv.add_child(_dossier_title)
	_dossier_desc = Label.new()
	_dossier_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dossier_desc.add_theme_font_size_override("font_size", 7)
	_dossier_desc.add_theme_color_override("font_color", Color(0.88, 0.92, 0.98))
	dv.add_child(_dossier_desc)
	_dossier_tags = Label.new()
	_dossier_tags.clip_text = true
	_dossier_tags.add_theme_font_size_override("font_size", 7)
	_dossier_tags.add_theme_color_override("font_color", Color(0.58, 0.94, 1.0))
	dv.add_child(_dossier_tags)

	var cta_row := HBoxContainer.new()
	cta_row.add_theme_constant_override("separation", 4)
	right.add_child(cta_row)

	_enter_btn = Button.new()
	_enter_btn.text = "KHAI CHIẾN"
	_enter_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_enter_btn.custom_minimum_size = Vector2(0, 24)
	_enter_btn.add_theme_font_size_override("font_size", 8)
	PixelUiTheme.style_button(_enter_btn, "gold")
	_enter_btn.pressed.connect(func():
		if not _Meta.consume_stamina(1): _refresh_gate(); return
		GameState.start_in_endless = false; GameState.start_in_training = false; GameState.training_hero_id = &""
		get_tree().call_deferred("change_scene_to_file", "res://scenes/main/combat_scene.tscn")
	)
	cta_row.add_child(_enter_btn)

	_endless_btn = Button.new()
	_endless_btn.custom_minimum_size = Vector2(88, 24)
	_endless_btn.add_theme_font_size_override("font_size", 7)
	PixelUiTheme.style_button(_endless_btn, "teal")
	_endless_btn.pressed.connect(func():
		if not _Meta.consume_stamina(1): _refresh_gate(); return
		GameState.start_in_endless = true; GameState.start_in_training = false; GameState.training_hero_id = &""
		get_tree().call_deferred("change_scene_to_file", "res://scenes/main/combat_scene.tscn")
	)
	cta_row.add_child(_endless_btn)

	var train_btn := Button.new()
	train_btn.text = "PHÒNG TẬP"
	train_btn.custom_minimum_size = Vector2(64, 24)
	train_btn.add_theme_font_size_override("font_size", 7)
	PixelUiTheme.style_button(train_btn, "green")
	train_btn.pressed.connect(func(): start_training(GameState.get_selected_hero().id))
	cta_row.add_child(train_btn)


func open_gate() -> void: _hide_panels(); _refresh_gate(); _gate_panel.visible = true; _show_shell()
func open_heroes() -> void: _hide_panels(); _heroes_modal.open_view(); _show_shell()
func open_shop() -> void: _hide_panels(); _shop_modal.open_view(); _show_shell()
func open_quests() -> void: _hide_panels(); _quests_modal.open_view(); _show_shell()
func open_inventory() -> void: _hide_panels(); _inventory_modal.open_view(); _show_shell()
func open_forge() -> void: _hide_panels(); _forge_modal.open_view(0); _show_shell()
func open_summon() -> void: _hide_panels(); _summon_modal.open_view(); _show_shell()
func open_profile() -> void: _hide_panels(); _profile_modal.open_view(); _show_shell()
func open_mail() -> void: _hide_panels(); _mail_modal.open_view(); _show_shell()
func open_events() -> void: _hide_panels(); _events_modal.open_view(); _show_shell()
func open_settings() -> void: _hide_panels(); _settings_modal.open_view(); _show_shell()
func start_training(hero_id: StringName = &"") -> void:
	GameState.start_in_endless = false
	GameState.start_in_training = true
	GameState.training_hero_id = hero_id if not hero_id.is_empty() else GameState.get_selected_hero().id
	get_tree().call_deferred("change_scene_to_file", "res://scenes/main/combat_scene.tscn")
func close_all() -> void: _hide_panels(); visible = false; mouse_filter = Control.MOUSE_FILTER_IGNORE; modal_visibility_changed.emit(false)
func is_any_open() -> bool: return visible


func _hide_panels() -> void:
	for p in [_gate_panel, _heroes_modal, _shop_modal, _quests_modal, _inventory_modal, _forge_modal, _summon_modal, _profile_modal, _mail_modal, _events_modal, _settings_modal]:
		if p != null: p.visible = false


func _show_shell() -> void: visible = true; mouse_filter = Control.MOUSE_FILTER_STOP; modal_visibility_changed.emit(true)


func _refresh_gate() -> void:
	var idx: int = GameState.selected_stage_idx
	var mx: int = int(SaveManager.data["max_unlocked_stage"])
	var stam: int = _Meta.get_stamina()
	var smax: int = _Meta.get_stamina_max()
	_stage_lbl.text = "Tầng %d/%d" % [idx, mx]
	_stage_prev.disabled = (idx <= 1)
	_stage_next.disabled = (idx >= mx)

	var chapters := _Chap.get_chapters()
	var active_ch: Dictionary = _Chap.get_chapter_for_stage(idx)
	for ci in range(_chapter_btns.size()):
		var ch: Dictionary = chapters[ci]
		var st_id: int = int(ch.get("stage_id", 1))
		var gid: String = String(ch.get("reward_glyph_id", ""))
		var unlocked: bool = (mx >= st_id)
		var cleared: bool = (mx > st_id or _Chap.is_glyph_unlocked(gid))
		var b: Button = _chapter_btns[ci]
		b.disabled = not unlocked
		var tag_s: String = " ✓" if cleared else (" •" if unlocked else " 🔒")
		b.text = String(ch.get("short_name", "")) + tag_s
		var is_sel: bool = (st_id == int(active_ch.get("stage_id", 1)))
		PixelUiTheme.style_button(b, "gold" if is_sel else ("teal" if unlocked else "muted"))
	if _dao_tam_lbl != null:
		_dao_tam_lbl.text = "Đạo Tâm: %d / %d Bí Cảnh" % [_Chap.get_cleared_chapter_count(), chapters.size()]
	if _dossier_title != null:
		_dossier_title.text = String(active_ch.get("boss_name", "")).to_upper()
		_dossier_title.add_theme_color_override("font_color", _Chap.get_accent_color(active_ch))
	if _dossier_desc != null:
		_dossier_desc.text = String(active_ch.get("boss_story", ""))
	if _dossier_tags != null:
		_dossier_tags.text = "LUẬT MÀN: %s  •  CỔ ẤN: %s" % [String(active_ch.get("stage_rule_name", "")), String(active_ch.get("reward_glyph_name", ""))]

	_enter_btn.text = "KHAI CHIẾN (T:%d/%d)" % [stam, smax] if stam > 0 else "Hết Thể Lực"
	_enter_btn.disabled = (stam <= 0)
	var best_e: int = int(SaveManager.data["endless_best_wave"])
	_endless_btn.text = "ENDLESS (W%d)" % best_e
	_endless_btn.disabled = (stam <= 0) or (mx < 10 and best_e == 0)


func _glass_box(bg: Color, border: Color, bw: int, rad: int, mx: float, my: float) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg; sb.border_color = border
	sb.set_border_width_all(bw); sb.set_corner_radius_all(rad)
	sb.content_margin_left = mx; sb.content_margin_right = mx
	sb.content_margin_top = my; sb.content_margin_bottom = my
	return sb
