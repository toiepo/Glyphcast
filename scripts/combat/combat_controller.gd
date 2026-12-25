class_name CombatController
extends Node

enum State { NORMAL, STORY, PAUSED, PERK_SELECT, VICTORY, GAME_OVER }

@onready var player: PlayerEntity = $"../World/Player"
@onready var enemies_root: Node2D = $"../World/Enemies"
@onready var projectiles_root: Node2D = $"../World/Projectiles"
@onready var vfx_root: Node2D = $"../World/Vfx"
@onready var arena_renderer: ArenaRenderer = $"../World/ArenaRenderer"
@onready var camera: Camera2D = $"../Camera2D"
@onready var joystick: FloatingJoystick = $"../HudLayer/FloatingJoystick"
@onready var skill_bar: SkillBar = $"../HudLayer/SkillBar"
@onready var story_banner: StoryBanner = $"../StoryLayer/StoryBanner"
@onready var story_layer: CanvasLayer = $"../StoryLayer"
@onready var perk_picker: PerkPicker = $"../ModalLayer/PerkPicker"
@onready var modal_layer: CanvasLayer = $"../ModalLayer"
@onready var result_panel: PanelContainer = $"../ModalLayer/ResultPanel"
@onready var result_label: Label = $"../ModalLayer/ResultPanel/VBox/ResultLabel"
@onready var endless_btn: Button = $"../ModalLayer/ResultPanel/VBox/EndlessBtn"

var state: State = State.NORMAL
var skill_executor: SkillExecutor = null
var wave_spawner: WaveSpawner = null
var sfx: ProceduralSfx = null
var bgm: ProceduralBgm = null
var hitstop: HitstopController = null
var boss_intro: BossIntroPopup = null
var _pause_panel: PanelContainer = null
var _pause_mute_btn: Button = null
var _shown_boss_intros: Dictionary = {}


func _ready() -> void:
	_setup_subsystems()
	_build_boss_intro()
	_build_pause_panel()
	_connect_signals()
	start_fresh_run(GameState.start_in_endless)


func _build_boss_intro() -> void:
	boss_intro = BossIntroPopup.new()
	boss_intro.process_mode = Node.PROCESS_MODE_ALWAYS
	story_layer.add_child(boss_intro)
	boss_intro.intro_closed.connect(_on_story_closed)


func _setup_subsystems() -> void:
	sfx = ProceduralSfx.new()
	add_child(sfx)
	bgm = ProceduralBgm.new()
	add_child(bgm)
	hitstop = HitstopController.new()
	hitstop.target_camera = camera
	add_child(hitstop)
	skill_executor = SkillExecutor.new()
	skill_executor.player = player
	skill_executor.vfx_parent = vfx_root
	skill_executor.hitstop = hitstop
	add_child(skill_executor)
	wave_spawner = WaveSpawner.new()
	wave_spawner.enemies_parent = enemies_root
	wave_spawner.projectiles_parent = projectiles_root
	wave_spawner.vfx_parent = vfx_root
	wave_spawner.arena_bounds = arena_renderer.arena_bounds
	add_child(wave_spawner)

	player.joystick = joystick
	player.projectiles_parent = projectiles_root
	player.vfx_parent = vfx_root
	player.arena_bounds = arena_renderer.arena_bounds


func _build_pause_panel() -> void:
	_pause_panel = PanelContainer.new()
	PixelUiTheme.apply_to_tree(_pause_panel)
	_pause_panel.add_theme_stylebox_override("panel", PixelUiTheme.make_panel_box("gold"))
	_pause_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	_pause_panel.visible = false
	_pause_panel.position = Vector2(158, 62)
	_pause_panel.size = Vector2(164, 146)
	if result_panel != null:
		PixelUiTheme.apply_to_tree(result_panel)
		result_panel.add_theme_stylebox_override("panel", PixelUiTheme.make_panel_box("gold"))

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 5)
	_pause_panel.add_child(vbox)

	var lbl := Label.new()
	lbl.text = "TẠM DỪNG"
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.34))
	vbox.add_child(lbl)

	var resume_btn := Button.new()
	resume_btn.text = "TIẾP TỤC"
	resume_btn.add_theme_font_size_override("font_size", 8)
	resume_btn.pressed.connect(toggle_pause)
	vbox.add_child(resume_btn)

	var restart_btn := Button.new()
	restart_btn.text = "CHƠI LẠI"
	restart_btn.add_theme_font_size_override("font_size", 8)
	restart_btn.pressed.connect(func(): start_fresh_run(GameState.start_in_endless))
	vbox.add_child(restart_btn)

	_pause_mute_btn = Button.new()
	_pause_mute_btn.add_theme_font_size_override("font_size", 8)
	_pause_mute_btn.pressed.connect(func():
		GameState.toggle_sfx_muted()
		if bgm != null:
			bgm.sync_mute()
		_refresh_pause_mute()
	)
	vbox.add_child(_pause_mute_btn)

	var home_btn := Button.new()
	home_btn.text = "VỀ SẢNH CHÍNH"
	home_btn.add_theme_font_size_override("font_size", 8)
	home_btn.pressed.connect(go_home)
	vbox.add_child(home_btn)

	modal_layer.add_child(_pause_panel)
	_refresh_pause_mute()


func _refresh_pause_mute() -> void:
	if _pause_mute_btn != null:
		_pause_mute_btn.text = "ÂM THANH: TẮT" if GameState.is_sfx_muted() else "ÂM THANH: BẬT"


func toggle_pause() -> void:
	if state == State.NORMAL:
		state = State.PAUSED
		get_tree().paused = true
		joystick.enabled = false
		joystick.force_release()
		skill_bar.input_enabled = false
		skill_bar.force_release_attack()
		_refresh_pause_mute()
		_pause_panel.visible = true
	elif state == State.PAUSED:
		state = State.NORMAL
		_pause_panel.visible = false
		get_tree().paused = false
		joystick.enabled = true
		skill_bar.input_enabled = true


func _connect_signals() -> void:
	EventBus.skill_cast_requested.connect(_on_skill_cast_requested)
	EventBus.story_line_requested.connect(_on_story_line_requested)
	EventBus.wave_progressed.connect(_on_wave_progressed)
	EventBus.boss_hp_changed.connect(_on_boss_hp_changed)
	EventBus.perk_selected.connect(_on_perk_selected)
	skill_bar.attack_hold_changed.connect(func(held): player.attack_held = held)
	story_banner.story_closed.connect(_on_story_closed)
	player.died.connect(_on_player_died)
	player.parry_succeeded.connect(func(_s): sfx.play("parry", 1.0))
	wave_spawner.perk_milestone_reached.connect(_on_perk_milestone)
	wave_spawner.campaign_cleared.connect(_on_campaign_cleared)


func start_fresh_run(endless: bool) -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	hitstop.force_reset()
	if _pause_panel != null:
		_pause_panel.visible = false
	if boss_intro != null:
		boss_intro.close_now()
	_shown_boss_intros.clear()
	result_panel.visible = false
	perk_picker.visible = false
	story_banner.close_now()
	for child in projectiles_root.get_children():
		child.queue_free()
	GameState.reset_run()
	GameState.start_in_endless = endless
	player.reset_player(Vector2(140.0, arena_renderer.arena_bounds.get_center().y))
	player.combat_active = true
	joystick.enabled = true
	skill_bar.input_enabled = true
	state = State.NORMAL
	if arena_renderer != null:
		arena_renderer.set_biome_for_stage(GameState.selected_stage_idx, endless)
	if bgm != null:
		bgm.play_track("combat")
	wave_spawner.start_stage(GameState.selected_stage_idx, endless)


func _is_free_overcharge_cinder(skill: SkillData) -> bool:
	return skill != null and skill.id == &"cinder_meteor" and GameState.is_overcharge_active() and float(GameState.perk_mods.get("overcharge_free_mana", 0.0)) > 0.0


func _on_skill_cast_requested(skill: SkillData) -> void:
	if state != State.NORMAL or skill == null or not skill_bar.is_skill_ready(skill):
		return
	if not _is_free_overcharge_cinder(skill):
		player.spend_mana(skill.mana_cost)
	var cd_scale: float = maxf(0.5, 1.0 - float(GameState.get_skill_level(skill.id) - 1) * 0.05)
	EventBus.skill_cooldown_started.emit(skill.id, skill.cooldown_sec * cd_scale)
	sfx.play("cast", 1.0)
	skill_executor.execute_skill(skill, &"normal")


func _on_wave_progressed(wave_idx: int, _total_waves: int, is_endless: bool) -> void:
	var line: Dictionary = StoryData.get_wave_intro(GameState.selected_stage_idx, wave_idx, is_endless, GameState.get_selected_hero().id)
	if not line.is_empty():
		_on_story_line_requested(line["speaker"], line["text"], line["color"], bool(line["pause"]))


func _on_story_line_requested(speaker: String, text: String, color: Color, pause_game: bool) -> void:
	if pause_game and state == State.NORMAL:
		state = State.STORY
		get_tree().paused = true
		joystick.enabled = false
		joystick.force_release()
		skill_bar.input_enabled = false
		skill_bar.force_release_attack()
		story_banner.process_mode = Node.PROCESS_MODE_ALWAYS
	else:
		story_banner.process_mode = Node.PROCESS_MODE_INHERIT
	story_banner.show_line(speaker, text, color, pause_game)


func _on_boss_hp_changed(boss_name: String, hp: float, _max_hp: float, vis: bool) -> void:
	if not vis or hp <= 0.0 or boss_intro == null or _shown_boss_intros.has(boss_name):
		return
	var bkey: String = ""
	var sub: String = ""
	var quote: String = ""
	var acc := Color(1.0, 0.35, 0.42)
	var hid: StringName = GameState.get_selected_hero().id
	if boss_name.contains("Warden"):
		bkey = "iron_warden"
		sub = "Cai Ngục Sắt — Boss Tầng 5"
		quote = "\"Con trai... Lớp giáp này không còn biết đến tình phụ tử!\"" if hid == &"iron_paladin" else "\"Ta khóa linh hồn nơi đây để không ai đánh thức tầng đáy!\""
		acc = Color(0.95, 0.34, 0.4)
	elif boss_name.contains("Malakor") or boss_name.contains("Archlich"):
		bkey = "archlich"
		sub = "Chúa Tể Ấn Cổ — Boss Tầng 10"
		quote = "\"Linh hồn Cổng Bắc đang nuôi ta đấy!\"" if hid == &"frost_stalker" else ("\"Cha ngươi đã chọn sai phe rồi!\"" if hid == &"iron_paladin" else "\"Học trò của ta... ngươi vẫn chưa hiểu sao?\"")
		acc = Color(0.76, 0.44, 1.0)
	if bkey.is_empty():
		return
	_shown_boss_intros[boss_name] = true
	if sfx != null:
		sfx.play("boss_warn", 1.0)
	if bgm != null:
		bgm.play_track("boss")
	if state == State.NORMAL:
		state = State.STORY
		get_tree().paused = true
		joystick.enabled = false
		joystick.force_release()
		skill_bar.input_enabled = false
		skill_bar.force_release_attack()
	boss_intro.show_boss(bkey, boss_name.to_upper(), sub, quote, acc)


func _on_story_closed() -> void:
	if state == State.STORY:
		get_tree().paused = false
		state = State.NORMAL
		joystick.enabled = true
		skill_bar.input_enabled = true


func _on_perk_milestone() -> void:
	state = State.PERK_SELECT
	player.combat_active = false
	joystick.enabled = false
	joystick.force_release()
	skill_bar.input_enabled = false
	skill_bar.force_release_attack()
	perk_picker.open_random_choices()


func _on_perk_selected(perk: PerkData) -> void:
	GameState.apply_perk(perk)
	perk_picker.visible = false
	player.combat_active = true
	joystick.enabled = true
	skill_bar.input_enabled = true
	state = State.NORMAL
	wave_spawner.resume_next_wave()


func _on_campaign_cleared(stage_idx: int, gold_reward: int) -> void:
	for orb in get_tree().get_nodes_in_group("pickups"):
		if orb is PickupOrb and is_instance_valid(orb):
			(orb as PickupOrb).collect(player)
	get_tree().paused = false
	state = State.VICTORY
	player.combat_active = false
	joystick.enabled = false
	skill_bar.input_enabled = false
	GameState.record_stage_clear(stage_idx, gold_reward)
	var line: Dictionary = StoryData.get_victory_line(stage_idx, GameState.get_selected_hero().id)
	story_banner.show_line(line["speaker"], line["text"], line["color"], false)
	result_label.text = "THÔNG TẦNG %d!\n+%d Vàng (Tổng: %d)" % [stage_idx, gold_reward, GameState.gold]
	endless_btn.visible = (stage_idx >= 10)
	result_panel.visible = true


func _on_player_died() -> void:
	get_tree().paused = false
	state = State.GAME_OVER
	player.combat_active = false
	joystick.enabled = false
	skill_bar.input_enabled = false
	SaveManager.save_now()
	result_label.text = "GỤC NGÃ (Wave %d)\nVàng: %d" % [wave_spawner.current_wave, GameState.gold]
	endless_btn.visible = false
	result_panel.visible = true


func go_home() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	SaveManager.save_now()
	get_tree().change_scene_to_file("res://scenes/main/main_menu.tscn")
