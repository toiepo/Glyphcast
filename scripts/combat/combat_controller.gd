class_name CombatController
extends Node

enum State { NORMAL, STORY, PAUSED, PERK_SELECT, VICTORY, GAME_OVER }

const _UI := preload("res://scripts/combat/combat_ui_helper.gd")
const _Prog := preload("res://scripts/data/progression_service.gd")
const _Scheduler := preload("res://scripts/combat/combat_sync_scheduler.gd")
const _TrainingMgr := preload("res://scripts/combat/training_arena_manager.gd")
const _StageRules := preload("res://scripts/combat/stage_rule_controller.gd")
const _Chap := preload("res://scripts/data/chapter_catalog.gd")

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
var training_manager: _TrainingMgr = null
var stage_rules: _StageRules = null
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
	stage_rules = _StageRules.new(); stage_rules.name = "StageRules"; stage_rules.add_to_group("stage_rules")
	stage_rules.player = player; stage_rules.projectiles_parent = projectiles_root; stage_rules.vfx_parent = vfx_root
	world_root.add_child(stage_rules)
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
	skill_bar.jump_requested.connect(func(): if state == State.NORMAL: player.try_jump())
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
	GameState.reset_run()
	if GameState.start_in_training:
		GameState.start_in_endless = false
		GameState.training_zero_cd = true
		wave_spawner.clear_all_enemies()
		wave_spawner.set_process(false)
		if arena_renderer != null: arena_renderer.set_theme("sword_ruins", Color(0.133, 0.827, 0.933))
		if stage_rules != null: stage_rules.configure_for_stage(1, true)
		if arena_obstacles != null and arena_obstacles.has_method("setup_layout"):
			arena_obstacles.call("setup_layout", {"obstacles": []}, arena_renderer.arena_bounds)
		if arena_renderer != null and arena_renderer.has_method("set_layout"):
			arena_renderer.call("set_layout", {"obstacles": []})
		player.reset_player(Vector2(105.0, 224.0))
		player.combat_active = true; joystick.enabled = true; skill_bar.input_enabled = true; state = State.NORMAL
		if training_manager == null:
			training_manager = _TrainingMgr.new()
			$"../HudLayer".add_child(training_manager)
		training_manager.setup(self)
		EventBus.wave_progressed.emit(0, 0, false)
		if bgm != null: bgm.play_track("combat")
		return
	if training_manager != null:
		training_manager.queue_free()
		training_manager = null
	wave_spawner.set_process(true)
	GameState.start_in_endless = endless
	var ch_cfg: Dictionary = _Chap.get_chapter_for_stage(GameState.selected_stage_idx)
	if arena_renderer != null:
		if endless: arena_renderer.set_biome_for_stage(GameState.selected_stage_idx, true)
		else: arena_renderer.set_theme(String(ch_cfg.get("parallax_theme", "sword_ruins")), _Chap.get_accent_color(ch_cfg))
	if stage_rules != null: stage_rules.configure_for_stage(GameState.selected_stage_idx, false)
	if arena_obstacles != null and arena_obstacles.has_method("setup_layout"):
		arena_obstacles.call("setup_layout", {"obstacles": []}, arena_renderer.arena_bounds)
	player.reset_player(Vector2(105.0, 224.0))
	player.combat_active = true; joystick.enabled = true; skill_bar.input_enabled = true; state = State.NORMAL
	if bgm != null: bgm.play_track("combat")
	wave_spawner.start_stage(GameState.selected_stage_idx, endless)

func _on_skill_cast_requested(skill: SkillData) -> void:
	if state != State.NORMAL or skill == null or not skill_bar.is_skill_ready(skill): return
	if skill.is_hidden and vfx_root != null:
		BoxVfx.spawn_light_pillar(vfx_root, player.global_position.x, 232.0, 48.0, skill.accent_color, 0.58)
	if GameState.start_in_training and GameState.training_zero_cd:
		EventBus.skill_cooldown_started.emit(skill.id, 0.15)
		sfx.play("cast", 1.0); skill_executor.execute_skill(skill, &"normal")
		return
	var free_cinder: bool = (skill.id == &"cinder_meteor" and GameState.is_overcharge_active() and float(GameState.perk_mods.get("overcharge_free_mana", 0.0)) > 0.0)
	if not free_cinder: player.spend_mana(skill.mana_cost)
	var cd_scale: float = maxf(0.5, 1.0 - float(GameState.get_skill_level(skill.id) - 1) * 0.05 - _Prog.get_global_cdr_reduction())
	EventBus.skill_cooldown_started.emit(skill.id, skill.cooldown_sec * cd_scale)
	sfx.play("cast", 1.0); skill_executor.execute_skill(skill, &"normal")

func _on_wave_progressed(wave_idx: int, _total_waves: int, is_endless: bool) -> void:
	if is_endless and wave_idx > 1 and (wave_idx - 1) % 3 == 0:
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
	if GameState.start_in_training:
		player.reset_player(player.global_position)
		return
	sync_scheduler.cancel_all()
	get_tree().paused = false; state = State.GAME_OVER; player.combat_active = false
	joystick.enabled = false; skill_bar.input_enabled = false; SaveManager.save_now()
	result_label.text = "GỤC NGÃ (Wave %d)\nVàng: %d" % [wave_spawner.current_wave, GameState.gold]
	endless_btn.visible = false; result_panel.visible = true

func go_home() -> void:
	if sync_scheduler != null: sync_scheduler.cancel_all()
	GameState.start_in_training = false
	GameState.training_hero_id = &""
	Engine.time_scale = 1.0; get_tree().paused = false; SaveManager.save_now()
	get_tree().call_deferred("change_scene_to_file", "res://scenes/main/main_menu.tscn")


func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo or state != State.NORMAL:
		return
	var k := (event as InputEventKey).keycode
	if k == KEY_F1 and stage_rules != null:
		stage_rules.trigger_mist_now()
	elif k == KEY_F2:
		for n in get_tree().get_nodes_in_group("enemies"):
			if n is BossBoneFox and is_instance_valid(n):
				var bf := n as BossBoneFox
				if bf.current_phase == 1:
					bf.hp = bf.max_hp * 0.5
					bf.take_damage(1.0, true, false)
	elif k == KEY_F3 and wave_spawner != null:
		wave_spawner.clear_all_enemies()
		wave_spawner.current_wave = maxi(0, wave_spawner.get_total_waves() - 1)
		wave_spawner.next_wave()
