extends Control

var hall_world: HallWorld = null
var hall_modals: HallModals = null
var bgm: ProceduralBgm = null
var _joystick: FloatingJoystick = null
var _portrait_rect: TextureRect = null
var _top_lbl: Label = null
var _mute_btn: Button = null
var _interact_btn: Button = null
var _active_zone: StringName = &""


func _ready() -> void:
	PixelUiTheme.apply_to_tree(self)
	bgm = ProceduralBgm.new()
	add_child(bgm)
	bgm.play_track("hall")
	_build_hall()
	_build_hud()
	# Add modals LAST so they render ON TOP of TopBar, Joystick, and Interact button
	hall_modals = HallModals.new()
	add_child(hall_modals)
	hall_modals.hero_changed.connect(func():
		hall_world.sync_active_hero()
		_refresh_hud()
	)
	hall_modals.shop_changed.connect(_refresh_hud)
	hall_modals.modal_visibility_changed.connect(func(is_open: bool):
		hall_world.move_enabled = not is_open
		_joystick.enabled = not is_open
		_interact_btn.visible = (not is_open and _active_zone != &"")
		if not is_open:
			hall_world.reset_walk_lock()
		else:
			_joystick.force_release()
	)
	_refresh_hud()


func _build_hall() -> void:
	hall_world = HallWorld.new()
	add_child(hall_world)

	_joystick = FloatingJoystick.new()
	_joystick.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_joystick)
	hall_world.joystick = _joystick

	hall_world.nearby_zone_changed.connect(_on_zone_changed)
	hall_world.gate_entered.connect(func():
		if hall_modals != null and not hall_modals.is_any_open():
			hall_modals.open_gate()
	)


func _build_hud() -> void:
	# Compact Dark Fantasy Pixel Top Bar
	var top := PanelContainer.new()
	top.add_theme_stylebox_override("panel", PixelUiTheme.make_panel_box("gold"))
	top.position = Vector2(6, 3)
	top.size = Vector2(468, 28)
	add_child(top)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	top.add_child(row)

	_portrait_rect = TextureRect.new()
	_portrait_rect.custom_minimum_size = Vector2(18, 18)
	_portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	row.add_child(_portrait_rect)

	_top_lbl = Label.new()
	_top_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_top_lbl.add_theme_font_size_override("font_size", 9)
	_top_lbl.add_theme_color_override("font_color", Color(1.0, 0.95, 0.72))
	row.add_child(_top_lbl)

	# Quick-tap corner pills (also walkable in Hall!)
	for entry in [["Tướng", "heroes"], ["Shop", "shop"], ["Cổng", "gate"]]:
		var b := Button.new()
		b.text = entry[0]
		b.custom_minimum_size = Vector2(36, 18)
		b.add_theme_font_size_override("font_size", 8)
		var zone: String = entry[1]
		b.pressed.connect(func(): _open_zone(StringName(zone)))
		row.add_child(b)

	_mute_btn = Button.new()
	_mute_btn.custom_minimum_size = Vector2(46, 18)
	_mute_btn.add_theme_font_size_override("font_size", 8)
	_mute_btn.pressed.connect(func():
		GameState.toggle_sfx_muted()
		if bgm != null:
			bgm.sync_mute()
		_refresh_hud()
	)
	row.add_child(_mute_btn)

	# Contextual Interact button (bottom-right when standing near Gate/Heroes/Shop)
	_interact_btn = Button.new()
	_interact_btn.visible = false
	_interact_btn.position = Vector2(364, 224)
	_interact_btn.size = Vector2(104, 34)
	_interact_btn.modulate = Color(1.0, 0.88, 0.35)
	_interact_btn.add_theme_font_size_override("font_size", 9)
	_interact_btn.pressed.connect(func(): _open_zone(_active_zone))
	add_child(_interact_btn)

	var hint := Label.new()
	hint.text = "WASD / Kéo để đi lại • Bắc: Cổng • Trái: Tướng • Phải: Shop"
	hint.position = Vector2(10, 246)
	hint.size = Vector2(348, 18)
	hint.add_theme_font_size_override("font_size", 8)
	hint.add_theme_color_override("font_color", Color(0.92, 0.94, 1.0, 0.95))
	add_child(hint)


func _on_zone_changed(zone_id: StringName, prompt_text: String) -> void:
	_active_zone = zone_id
	_interact_btn.visible = (zone_id != &"")
	_interact_btn.text = prompt_text


func _open_zone(zone_id: StringName) -> void:
	if zone_id == &"gate":
		hall_modals.open_gate()
	elif zone_id == &"heroes":
		hall_modals.open_heroes()
	elif zone_id == &"shop":
		hall_modals.open_shop()


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var k := event as InputEventKey
		if hall_modals.is_any_open() and k.keycode == KEY_ESCAPE:
			hall_modals.close_all()
		elif not hall_modals.is_any_open() and (k.keycode == KEY_E or k.keycode == KEY_ENTER or k.keycode == KEY_SPACE):
			if _active_zone != &"":
				_open_zone(_active_zone)


func _refresh_hud() -> void:
	var h: HeroData = GameState.get_selected_hero()
	var ppath: String = "res://assets/portraits/portrait_%s.png" % String(h.id)
	_portrait_rect.texture = load(ppath) as Texture2D if ResourceLoader.exists(ppath) else null
	_top_lbl.text = "%s | V:%d | T%d/10 | HS:%d/3" % [
		h.display_name, GameState.gold, int(SaveManager.data["max_unlocked_stage"]), GameState.get_revive_potions()
	]
	_mute_btn.text = "Loa: TẮT" if GameState.is_sfx_muted() else "Loa: BẬT"
