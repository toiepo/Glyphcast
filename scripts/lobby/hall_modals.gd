class_name HallModals
extends Control

signal hero_changed
signal shop_changed
signal modal_visibility_changed(is_open: bool)

const _ModalHeroes := preload("res://scripts/lobby/modal_heroes.gd")
const _ModalShop := preload("res://scripts/lobby/modal_shop.gd")
const _ModalQuests := preload("res://scripts/lobby/modal_quests.gd")
const _ModalInventory := preload("res://scripts/lobby/modal_inventory.gd")

var _dim: ColorRect = null
var _gate_panel: PanelContainer = null
var _heroes_modal: PanelContainer = null
var _shop_modal: PanelContainer = null
var _quests_modal: PanelContainer = null
var _inventory_modal: PanelContainer = null

var _stage_lbl: Label = null
var _stage_prev: Button = null
var _stage_next: Button = null
var _enter_btn: Button = null
var _endless_btn: Button = null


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


func _build_gate_modal() -> void:
	_gate_panel = PanelContainer.new()
	_gate_panel.visible = false
	_gate_panel.add_theme_stylebox_override("panel", PixelUiTheme.make_panel_box("teal"))
	_gate_panel.position = Vector2(100, 48)
	_gate_panel.size = Vector2(280, 174)
	add_child(_gate_panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	_gate_panel.add_child(v)

	var t := Label.new()
	t.text = "CỔNG HẦM NGỤC"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 11)
	t.add_theme_color_override("font_color", Color(0.56, 0.96, 0.94))
	t.add_theme_constant_override("outline_size", 2)
	v.add_child(t)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	v.add_child(row)

	_stage_prev = Button.new()
	_stage_prev.text = "◀"
	_stage_prev.custom_minimum_size = Vector2(28, 26)
	_stage_prev.add_theme_font_size_override("font_size", 9)
	PixelUiTheme.style_button(_stage_prev, "normal")
	_stage_prev.pressed.connect(func(): GameState.selected_stage_idx = maxi(1, GameState.selected_stage_idx - 1); _refresh_gate())
	row.add_child(_stage_prev)

	var stage_card := PanelContainer.new()
	stage_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage_card.add_theme_stylebox_override("panel", PixelUiTheme.make_panel_box("sub"))
	row.add_child(stage_card)

	_stage_lbl = Label.new()
	_stage_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stage_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_stage_lbl.add_theme_font_size_override("font_size", 9)
	_stage_lbl.add_theme_color_override("font_color", Color(1.0, 0.97, 0.91))
	_stage_lbl.add_theme_constant_override("outline_size", 2)
	stage_card.add_child(_stage_lbl)

	_stage_next = Button.new()
	_stage_next.text = "▶"
	_stage_next.custom_minimum_size = Vector2(28, 26)
	_stage_next.add_theme_font_size_override("font_size", 9)
	PixelUiTheme.style_button(_stage_next, "normal")
	_stage_next.pressed.connect(func(): GameState.selected_stage_idx = mini(int(SaveManager.data["max_unlocked_stage"]), GameState.selected_stage_idx + 1); _refresh_gate())
	row.add_child(_stage_next)

	_enter_btn = Button.new()
	_enter_btn.text = "KHÁM PHÁ HẦM NGỤC"
	_enter_btn.custom_minimum_size = Vector2(0, 28)
	_enter_btn.add_theme_font_size_override("font_size", 9)
	PixelUiTheme.style_button(_enter_btn, "teal")
	_enter_btn.pressed.connect(func(): GameState.start_in_endless = false; get_tree().call_deferred("change_scene_to_file", "res://scenes/main/combat_scene.tscn"))
	v.add_child(_enter_btn)

	_endless_btn = Button.new()
	_endless_btn.custom_minimum_size = Vector2(0, 25)
	_endless_btn.add_theme_font_size_override("font_size", 8)
	PixelUiTheme.style_button(_endless_btn, "gold")
	_endless_btn.pressed.connect(func(): GameState.start_in_endless = true; get_tree().call_deferred("change_scene_to_file", "res://scenes/main/combat_scene.tscn"))
	v.add_child(_endless_btn)

	var close_btn := Button.new()
	close_btn.text = "Đóng"
	close_btn.custom_minimum_size = Vector2(96, 22)
	close_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close_btn.add_theme_font_size_override("font_size", 8)
	PixelUiTheme.style_button(close_btn, "normal")
	close_btn.pressed.connect(close_all)
	v.add_child(close_btn)


func open_gate() -> void: _hide_panels(); _refresh_gate(); _gate_panel.visible = true; _show_shell()
func open_heroes() -> void: _hide_panels(); _heroes_modal.open_view(); _show_shell()
func open_shop() -> void: _hide_panels(); _shop_modal.open_view(); _show_shell()
func open_quests() -> void: _hide_panels(); _quests_modal.open_view(); _show_shell()
func open_inventory() -> void: _hide_panels(); _inventory_modal.open_view(); _show_shell()
func close_all() -> void: _hide_panels(); visible = false; mouse_filter = Control.MOUSE_FILTER_IGNORE; modal_visibility_changed.emit(false)
func is_any_open() -> bool: return visible


func _hide_panels() -> void:
	for p in [_gate_panel, _heroes_modal, _shop_modal, _quests_modal, _inventory_modal]:
		if p != null: p.visible = false


func _show_shell() -> void: visible = true; mouse_filter = Control.MOUSE_FILTER_STOP; modal_visibility_changed.emit(true)


func _refresh_gate() -> void:
	var st: StageData = StageLibrary.get_stage(GameState.selected_stage_idx)
	_stage_lbl.text = st.title
	_stage_prev.disabled = (GameState.selected_stage_idx <= 1)
	_stage_next.disabled = (GameState.selected_stage_idx >= int(SaveManager.data["max_unlocked_stage"]))
	var best_e: int = int(SaveManager.data["endless_best_wave"])
	_endless_btn.text = "ENDLESS ABYSS (Kỷ lục: Wave %d)" % best_e
	_endless_btn.disabled = (int(SaveManager.data["max_unlocked_stage"]) < 10 and best_e == 0)
