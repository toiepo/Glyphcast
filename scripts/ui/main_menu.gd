extends Control

const _Prog := preload("res://scripts/data/progression_service.gd")
const _Meta := preload("res://scripts/data/lobby_meta_service.gd")
const _QCat := preload("res://scripts/data/quest_catalog.gd")
const _Quest := preload("res://scripts/data/quest_service.gd")
const _Cache := preload("res://scripts/vfx/procedural_sprite_cache.gd")
const _Toast := preload("res://scripts/lobby/lobby_toast.gd")
const _ICONS := "res://assets/ui/hall_icons/"

var hall_world: HallWorld = null
var hall_modals: HallModals = null
var bgm: ProceduralBgm = null
var _joystick: FloatingJoystick = null
var _portrait_rect: TextureRect = null
var _lv_lbl: Label = null
var _hero_name_lbl: Label = null
var _xp_bar: ProgressBar = null
var _gold_lbl: Label = null
var _stam_lbl: Label = null
var _gem_lbl: Label = null
var _quest_dot: PanelContainer = null
var _mail_dot: PanelContainer = null
var _event_dot: PanelContainer = null
var _interact_btn: Button = null
var _toast: _Toast = null
var _active_zone: StringName = &""


func _ready() -> void:
	PixelUiTheme.apply_to_tree(self)
	bgm = ProceduralBgm.new()
	add_child(bgm)
	bgm.play_track("hall")
	_build_hall()
	_build_hud()
	hall_modals = HallModals.new()
	add_child(hall_modals)
	hall_modals.hero_changed.connect(func():
		hall_world.sync_active_hero()
		_refresh_hud()
	)
	hall_modals.shop_changed.connect(_refresh_hud)
	hall_modals.audio_toggled.connect(func():
		if bgm != null:
			bgm.sync_mute()
	)
	hall_modals.modal_visibility_changed.connect(func(is_open: bool):
		hall_world.move_enabled = not is_open
		_joystick.enabled = not is_open
		_apply_joystick_visibility(is_open)
		_interact_btn.visible = (not is_open and _active_zone != &"")
		if not is_open:
			hall_world.reset_walk_lock()
		else:
			_joystick.force_release()
		_refresh_hud()
	)
	_toast = _Toast.new()
	add_child(_toast)
	_apply_joystick_visibility(false)
	_refresh_hud()


func show_toast(msg: String, accent: Color = Color(0.133, 0.827, 0.933)) -> void:
	if _toast != null:
		_toast.show_toast(msg, accent)


func _apply_joystick_visibility(modal_open: bool) -> void:
	if _joystick == null:
		return
	var jmode: int = clampi(int(SaveManager.data.get("joystick_mode", 0)), 0, 2)
	if modal_open:
		_joystick.visible = false
	elif jmode == 2:
		var k_down: bool = Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_RIGHT)
		_joystick.visible = not k_down
	else:
		_joystick.visible = true


func _process(_delta: float) -> void:
	if hall_modals != null and not hall_modals.is_any_open() and int(SaveManager.data.get("joystick_mode", 0)) == 2:
		_apply_joystick_visibility(false)


func _build_hall() -> void:
	hall_world = HallWorld.new()
	add_child(hall_world)
	_joystick = FloatingJoystick.new()
	_joystick.rest_center = Vector2(44.0, 224.0)
	_joystick.max_radius_px = 22.0
	_joystick.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_joystick)
	_joystick.force_release()
	hall_world.joystick = _joystick
	hall_world.nearby_zone_changed.connect(_on_zone_changed)
	hall_world.zone_clicked.connect(func(zone_id: StringName):
		if hall_modals != null and not hall_modals.is_any_open():
			_open_zone(zone_id)
	)
	hall_world.gate_entered.connect(func():
		if hall_modals != null and not hall_modals.is_any_open():
			hall_modals.open_gate()
	)


func _build_hud() -> void:
	_build_hero_badge()
	_gold_lbl = _build_resource_pill(Vector2(120, 8), Vector2(56, 22), "icon_coin.png")
	_stam_lbl = _build_resource_pill(Vector2(178, 8), Vector2(54, 22), "icon_stage.png")
	var stam_hit := Button.new()
	stam_hit.position = Vector2(178, 8); stam_hit.size = Vector2(54, 22)
	stam_hit.flat = true; stam_hit.focus_mode = Control.FOCUS_NONE
	stam_hit.pressed.connect(func():
		if _Meta.get_stamina() >= _Meta.get_stamina_max():
			show_toast("Thể lực đã đầy (%d/%d)!" % [_Meta.get_stamina(), _Meta.get_stamina_max()], Color(0.35, 0.92, 0.65))
		elif _Meta.refill_stamina_with_gems(20):
			_refresh_hud()
			show_toast("Đã hồi đầy Thể lực (-20 KC)!", Color(1.0, 0.85, 0.32))
		else:
			show_toast("Không đủ Kim Cương (cần 20 KC)!", Color(1.0, 0.38, 0.38))
	)
	add_child(stam_hit)
	_gem_lbl = _build_resource_pill(Vector2(234, 8), Vector2(54, 22), "icon_gem.png")

	var defs := [
		["Túi", "inventory", "icon_bag.png", 35],
		["N.Vụ", "quests", "icon_quest.png", 35],
		["Thư", "mail", "icon_mail.png", 35],
		["Sự Kiện", "events", "icon_event.png", 35],
		["Cài Đặt", "settings", "icon_settings.png", 35],
	]
	var cx: float = 292.0
	for d in defs:
		var bw: float = float(d[3])
		var zone: String = String(d[1])
		var b: Button = _make_icon_button(Vector2(cx, 3), Vector2(bw, 32), String(d[0]), _ICONS + String(d[2]))
		if zone == "quests":
			_quest_dot = _make_alert_dot(); _quest_dot.position = Vector2(bw - 9.0, -1.0); b.add_child(_quest_dot)
		elif zone == "mail":
			_mail_dot = _make_alert_dot(); _mail_dot.position = Vector2(bw - 9.0, -1.0); b.add_child(_mail_dot)
		elif zone == "events":
			_event_dot = _make_alert_dot(); _event_dot.position = Vector2(bw - 9.0, -1.0); b.add_child(_event_dot)
		b.pressed.connect(func(): _open_zone(StringName(zone)))
		add_child(b)
		cx += bw + 2.0

	_interact_btn = Button.new()
	_interact_btn.visible = false
	_interact_btn.position = Vector2(366, 210)
	_interact_btn.size = Vector2(104, 32)
	_interact_btn.add_theme_font_size_override("font_size", 9)
	PixelUiTheme.style_button(_interact_btn, "gold")
	_interact_btn.pressed.connect(func(): _open_zone(_active_zone))
	add_child(_interact_btn)

	var hint_pill := PanelContainer.new()
	hint_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_pill.add_theme_stylebox_override("panel", _make_box(Color(0.05, 0.06, 0.11, 0.80), Color(0.45, 0.86, 0.96, 0.45), 1, 4, 6, 1))
	hint_pill.position = Vector2(124, 249)
	hint_pill.size = Vector2(232, 17)
	add_child(hint_pill)
	var hint := _lbl("Di chuyển đến khu vực hoặc chạm để tương tác", 7, Color(0.96, 0.95, 0.90))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint_pill.add_child(hint)


func _build_hero_badge() -> void:
	var badge := PanelContainer.new()
	badge.position = Vector2(4, 3)
	badge.size = Vector2(114, 32)
	badge.add_theme_stylebox_override("panel", _make_box(Color(0.05, 0.07, 0.12, 0.82), Color(0.76, 0.64, 0.34, 0.72), 1, 4, 3, 2))
	add_child(badge)

	var hrow := HBoxContainer.new()
	hrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hrow.add_theme_constant_override("separation", 3)
	badge.add_child(hrow)

	var pframe := PanelContainer.new()
	pframe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pframe.custom_minimum_size = Vector2(24, 24)
	pframe.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pframe.add_theme_stylebox_override("panel", _make_box(Color(0.10, 0.13, 0.18, 1.0), Color(0.90, 0.74, 0.32, 1.0), 1, 12, 1, 1))
	hrow.add_child(pframe)
	_portrait_rect = TextureRect.new()
	_portrait_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	pframe.add_child(_portrait_rect)

	var info := VBoxContainer.new()
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 0)
	hrow.add_child(info)
	_lv_lbl = _lbl("Lv.1", 7, Color(0.98, 0.85, 0.42))
	info.add_child(_lv_lbl)
	_hero_name_lbl = _lbl("", 7, Color(1.0, 0.97, 0.91))
	_hero_name_lbl.clip_text = true
	_hero_name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	info.add_child(_hero_name_lbl)

	var xprow := HBoxContainer.new()
	xprow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	xprow.add_theme_constant_override("separation", 2)
	info.add_child(xprow)
	xprow.add_child(_lbl("EXP", 7, Color(0.76, 0.86, 0.76)))
	_xp_bar = ProgressBar.new()
	_xp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_xp_bar.show_percentage = false
	_xp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_xp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_xp_bar.custom_minimum_size = Vector2(0, 5)
	_xp_bar.add_theme_stylebox_override("background", _make_box(Color(0.10, 0.14, 0.18, 1.0), Color(0.32, 0.42, 0.50, 0.9), 1, 2, 0, 0))
	_xp_bar.add_theme_stylebox_override("fill", _make_box(Color(0.30, 0.85, 0.36, 1.0), Color(0.65, 1.0, 0.65, 0.6), 0, 2, 0, 0))
	xprow.add_child(_xp_bar)

	var hit := Button.new()
	hit.position = Vector2(4, 3)
	hit.size = Vector2(114, 32)
	hit.flat = true
	hit.focus_mode = Control.FOCUS_NONE
	hit.tooltip_text = "Xem Hồ Sơ Người Chơi"
	hit.pressed.connect(func(): _open_zone(&"profile"))
	add_child(hit)


func _build_resource_pill(pos: Vector2, sz: Vector2, icon_file: String) -> Label:
	var pill := PanelContainer.new()
	pill.position = pos; pill.size = sz
	pill.add_theme_stylebox_override("panel", _make_box(Color(0.05, 0.07, 0.12, 0.82), Color(0.42, 0.84, 0.96, 0.56), 1, 4, 3, 2))
	add_child(pill)
	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 2); pill.add_child(row)
	var ic := TextureRect.new()
	ic.texture = load(_ICONS + icon_file) as Texture2D if ResourceLoader.exists(_ICONS + icon_file) else null
	ic.custom_minimum_size = Vector2(13, 13); ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	row.add_child(ic)
	var lb := _lbl("", 7, Color(1.0, 0.96, 0.88))
	lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL; lb.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(lb)
	return lb


func _make_icon_button(pos: Vector2, sz: Vector2, label_text: String, icon_path: String) -> Button:
	var b := Button.new()
	b.position = pos; b.size = sz; b.custom_minimum_size = sz; b.focus_mode = Control.FOCUS_NONE
	b.add_theme_stylebox_override("normal", _make_box(Color(0.05, 0.08, 0.14, 0.82), Color(0.42, 0.82, 0.94, 0.52), 1, 4, 1, 1))
	b.add_theme_stylebox_override("hover", _make_box(Color(0.14, 0.21, 0.30, 0.98), Color(1.0, 0.84, 0.42, 1.0), 1, 4, 1, 1))
	b.add_theme_stylebox_override("pressed", _make_box(Color(0.05, 0.08, 0.12, 0.98), Color(0.95, 0.78, 0.35, 1.0), 1, 4, 1, 1))
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE; v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER; v.add_theme_constant_override("separation", 0)
	b.add_child(v)
	var ic := TextureRect.new()
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic.texture = load(icon_path) as Texture2D if ResourceLoader.exists(icon_path) else null
	ic.custom_minimum_size = Vector2(16, 16); ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	v.add_child(ic)
	var lb := _lbl(label_text, 7, Color(1.0, 0.97, 0.90))
	lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; lb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(lb)
	return b


func _make_alert_dot() -> PanelContainer:
	var dot := PanelContainer.new()
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE; dot.size = Vector2(9, 9)
	dot.add_theme_stylebox_override("panel", _make_box(Color(0.90, 0.18, 0.18, 1.0), Color(1.0, 0.86, 0.80, 0.9), 1, 5, 0, 0))
	var ex := _lbl("!", 7, Color.WHITE)
	ex.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; ex.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	dot.add_child(ex)
	return dot


func _has_claimable_quest() -> bool:
	for q in _QCat.QUESTS:
		if _Quest.can_claim(String(q["id"])): return true
	return false


func _on_zone_changed(zone_id: StringName, prompt_text: String) -> void:
	_active_zone = zone_id
	_interact_btn.visible = (zone_id != &"")
	_interact_btn.text = prompt_text


func _open_zone(zone_id: StringName) -> void:
	match zone_id:
		&"gate": hall_modals.open_gate()
		&"heroes": hall_modals.open_heroes()
		&"shop": hall_modals.open_shop()
		&"quests": hall_modals.open_quests()
		&"inventory": hall_modals.open_inventory()
		&"forge": hall_modals.open_forge()
		&"summon": hall_modals.open_summon()
		&"profile": hall_modals.open_profile()
		&"mail": hall_modals.open_mail()
		&"events": hall_modals.open_events()
		&"settings": hall_modals.open_settings()


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var k := event as InputEventKey
		if hall_modals.is_any_open() and k.keycode == KEY_ESCAPE:
			hall_modals.close_all()
		elif not hall_modals.is_any_open() and (k.keycode == KEY_E or k.keycode == KEY_ENTER or k.keycode == KEY_SPACE):
			if _active_zone != &"": _open_zone(_active_zone)


func _refresh_hud() -> void:
	var h: HeroData = GameState.get_selected_hero()
	var plv: int = _Prog.get_player_level()
	_portrait_rect.texture = _Cache.get_portrait(String(h.id))
	_lv_lbl.text = "Lv.%d" % plv
	_hero_name_lbl.text = h.display_name
	_xp_bar.max_value = float(_Prog.xp_required_for_level(plv))
	_xp_bar.value = float(_Prog.get_player_xp())
	_gold_lbl.text = "V: %d" % GameState.gold
	_stam_lbl.text = "T: %d/%d" % [_Meta.get_stamina(), _Meta.get_stamina_max()]
	_gem_lbl.text = "KC: %d" % _Meta.get_gems()
	if _quest_dot != null: _quest_dot.visible = _has_claimable_quest()
	if _mail_dot != null: _mail_dot.visible = _Meta.has_unclaimed_mail()
	if _event_dot != null: _event_dot.visible = _Meta.has_unclaimed_event_reward()
	if hall_modals != null and not hall_modals.is_any_open(): _apply_joystick_visibility(false)


func _make_box(bg: Color, border: Color, bw: int, radius: int, mx: float, my: float) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg; sb.border_color = border
	sb.set_border_width_all(bw); sb.set_corner_radius_all(radius)
	sb.content_margin_left = mx; sb.content_margin_right = mx
	sb.content_margin_top = my; sb.content_margin_bottom = my
	return sb


func _lbl(text: String, sz: int, col: Color) -> Label:
	var l := Label.new(); l.text = text
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	l.add_theme_constant_override("outline_size", 2)
	return l
