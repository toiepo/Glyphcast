class_name CombatController
extends Node

enum State { NORMAL, STORY, PAUSED, PERK_SELECT, VICTORY, GAME_OVER }

const _UI := preload("res://scripts/combat/combat_ui_helper.gd")
const _Prog := preload("res://scripts/data/progression_service.gd")
const _Scheduler := preload("res://scripts/combat/combat_sync_scheduler.gd")

@onready var world_root: Node2D = $"../World"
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
var sync_scheduler: _Scheduler = null
var arena_obstacles: Node2D = null
var pickups_root: Node2D = null
var sfx: ProceduralSfx = null
var bgm: ProceduralBgm = null
var hitstop: HitstopController = null
var boss_intro: BossIntroPopup = null
var _pause_panel: PanelContainer = null
var _pause_mute_btn: Button = null
var _shown_boss_intros: Dictionary = {}

func _ready() -> void:
	_setup_subsystems()
	boss_intro = _UI.build_boss_intro(story_layer, _on_story_closed)
	var p_res: Dictionary = _UI.build_pause_panel(self)
	_pause_panel = p_res["panel"] as PanelContainer
	_pause_mute_btn = p_res["mute_btn"] as Button
	_connect_signals()
	start_fresh_run(GameState.start_in_endless)

func _setup_subsystems() -> void:
	sfx = ProceduralSfx.new(); add_child(sfx)
	bgm = ProceduralBgm.new(); add_child(bgm)
	hitstop = HitstopController.new(); hitstop.target_camera = camera; add_child(hitstop)
	sync_scheduler = _Scheduler.new(); add_child(sync_scheduler)
	if ResourceLoader.exists("res://scripts/combat/arena_obstacles.gd"):
		var obs_script := load("res://scripts/combat/arena_obstacles.gd") as Script
		if obs_script != null:
			arena_obstacles = obs_script.new() as Node2D; arena_obstacles.name = "ArenaObstacles"; world_root.add_child(arena_obstacles)
	pickups_root = Node2D.new(); pickups_root.name = "Pickups"; world_root.add_child(pickups_root)
	skill_executor = SkillExecutor.new()
	skill_executor.player = player; skill_executor.vfx_parent = vfx_root
	skill_executor.hitstop = hitstop; skill_executor.sync_scheduler = sync_scheduler; skill_executor.controller = self
	add_child(skill_executor)
	wave_spawner = WaveSpawner.new()
	wave_spawner.enemies_parent = enemies_root; wave_spawner.projectiles_parent = projectiles_root
	wave_spawner.vfx_parent = vfx_root; wave_spawner.arena_bounds = arena_renderer.arena_bounds
	if arena_obstacles != null: wave_spawner.set("arena_obstacles", arena_obstacles)
	add_child(wave_spawner)
	player.joystick = joystick; player.projectiles_parent = projectiles_root; player.vfx_parent = vfx_root
	player.arena_bounds = arena_renderer.arena_bounds; player.sync_scheduler = sync_scheduler; player.controller = self

func spawn_loot_drop(item_dict: Dictionary, pos: Vector2) -> void:
	if item_dict.is_empty() or not ResourceLoader.exists("res://scripts/entities/loot_drop.gd"): return
	var ld_script := load("res://scripts/entities/loot_drop.gd") as Script
	if ld_script == null: return
	var drop := ld_script.new() as Node2D
	var clear_pos: Vector2 = arena_obstacles.call("find_clear_spawn_pos", pos, 8.0) if (arena_obstacles != null and arena_obstacles.has_method("find_clear_spawn_pos")) else pos
	(pickups_root if pickups_root != null else vfx_root).add_child(drop)
	if drop.has_method("setup"): drop.call("setup", item_dict, clear_pos, vfx_root)

func toggle_pause() -> void:
	if state == State.NORMAL:
		state = State.PAUSED; get_tree().paused = true
		joystick.enabled = false; joystick.force_release(); skill_bar.input_enabled = false; skill_bar.force_release_attack()
		_UI.refresh_pause_mute(_pause_mute_btn); _pause_panel.visible = true
	elif state == State.PAUSED:
		state = State.NORMAL; _pause_panel.visible = false; get_tree().paused = false
		joystick.enabled = true; skill_bar.input_enabled = true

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

func _exit_tree() -> void:
	for pair in [[EventBus.skill_cast_requested, _on_skill_cast_requested], [EventBus.story_line_requested, _on_story_line_requested], [EventBus.wave_progressed, _on_wave_progressed], [EventBus.boss_hp_changed, _on_boss_hp_changed], [EventBus.perk_selected, _on_perk_selected]]:
		if (pair[0] as Signal).is_connected(pair[1] as Callable):
			(pair[0] as Signal).disconnect(pair[1] as Callable)

func _on_boss_hp_changed(bn: String, hp: float, _m: float, vis: bool) -> void:
	_UI.handle_boss_hp(self, bn, hp, vis, _shown_boss_intros)

func start_fresh_run(endless: bool) -> void:
	Engine.time_scale = 1.0; get_tree().paused = false
	hitstop.force_reset(); sync_scheduler.cancel_all()
	if _pause_panel != null: _pause_panel.visible = false
	if boss_intro != null: boss_intro.close_now()
	_shown_boss_intros.clear(); result_panel.visible = false; perk_picker.visible = false; story_banner.close_now()
	_UI.clear_arena_nodes(self)
	GameState.reset_run(); GameState.start_in_endless = endless
	if arena_renderer != null: arena_renderer.set_biome_for_stage(GameState.selected_stage_idx, endless)
	_UI.apply_stage_layout(self, GameState.selected_stage_idx, endless, 1)
	player.reset_player(Vector2(140.0, arena_renderer.arena_bounds.get_center().y))
	player.combat_active = true; joystick.enabled = true; skill_bar.input_enabled = true; state = State.NORMAL
	if bgm != null: bgm.play_track("combat")
	wave_spawner.start_stage(GameState.selected_stage_idx, endless)

func _on_skill_cast_requested(skill: SkillData) -> void:
	if state != State.NORMAL or skill == null or not skill_bar.is_skill_ready(skill): return
	var free_cinder: bool = (skill.id == &"cinder_meteor" and GameState.is_overcharge_active() and float(GameState.perk_mods.get("overcharge_free_mana", 0.0)) > 0.0)
	if not free_cinder: player.spend_mana(skill.mana_cost)
	var cd_scale: float = maxf(0.5, 1.0 - float(GameState.get_skill_level(skill.id) - 1) * 0.05 - _Prog.get_global_cdr_reduction())
	EventBus.skill_cooldown_started.emit(skill.id, skill.cooldown_sec * cd_scale)
	sfx.play("cast", 1.0); skill_executor.execute_skill(skill, &"normal")

func _on_wave_progressed(wave_idx: int, _total_waves: int, is_endless: bool) -> void:
	if is_endless and wave_idx > 1 and (wave_idx - 1) % 3 == 0:
		_UI.apply_stage_layout(self, GameState.selected_stage_idx, true, wave_idx)
		if arena_renderer != null: arena_renderer.set_biome_for_stage(wave_idx, true)
	var line: Dictionary = StoryData.get_wave_intro(GameState.selected_stage_idx, wave_idx, is_endless, GameState.get_selected_hero().id)
	if not line.is_empty(): _on_story_line_requested(line["speaker"], line["text"], line["color"], bool(line["pause"]))

func _on_story_line_requested(speaker: String, text: String, color: Color, pause_game: bool) -> void:
	if pause_game and state == State.NORMAL:
		state = State.STORY; get_tree().paused = true
		joystick.enabled = false; joystick.force_release(); skill_bar.input_enabled = false; skill_bar.force_release_attack()
		story_banner.process_mode = Node.PROCESS_MODE_ALWAYS
	else: story_banner.process_mode = Node.PROCESS_MODE_INHERIT
	story_banner.show_line(speaker, text, color, pause_game)

func _on_story_closed() -> void:
	if state == State.STORY: get_tree().paused = false; state = State.NORMAL; joystick.enabled = true; skill_bar.input_enabled = true

func _on_perk_milestone() -> void:
	sync_scheduler.cancel_all()
	state = State.PERK_SELECT; player.combat_active = false
	joystick.enabled = false; joystick.force_release(); skill_bar.input_enabled = false; skill_bar.force_release_attack()
	perk_picker.open_random_choices()

func _on_perk_selected(perk: PerkData) -> void:
	GameState.apply_perk(perk); perk_picker.visible = false; player.combat_active = true
	joystick.enabled = true; skill_bar.input_enabled = true; state = State.NORMAL; wave_spawner.resume_next_wave()

func _on_campaign_cleared(stage_idx: int, gold_reward: int) -> void:
	sync_scheduler.cancel_all()
	for orb in get_tree().get_nodes_in_group("pickups"):
		if orb is PickupOrb and is_instance_valid(orb): (orb as PickupOrb).collect(player)
	for ld in get_tree().get_nodes_in_group("loot_drops"):
		if is_instance_valid(ld) and ld.has_method("collect_now"): ld.call("collect_now")
	get_tree().paused = false; state = State.VICTORY; player.combat_active = false; joystick.enabled = false; skill_bar.input_enabled = false
	_UI.finish_victory(self, stage_idx, gold_reward)

func _on_player_died() -> void:
	sync_scheduler.cancel_all()
	get_tree().paused = false; state = State.GAME_OVER; player.combat_active = false
	joystick.enabled = false; skill_bar.input_enabled = false; SaveManager.save_now()
	result_label.text = "GỤC NGÃ (Wave %d)\nVàng: %d" % [wave_spawner.current_wave, GameState.gold]
	endless_btn.visible = false; result_panel.visible = true

func go_home() -> void:
	if sync_scheduler != null: sync_scheduler.cancel_all()
	Engine.time_scale = 1.0; get_tree().paused = false; SaveManager.save_now()
	get_tree().call_deferred("change_scene_to_file", "res://scenes/main/main_menu.tscn")
