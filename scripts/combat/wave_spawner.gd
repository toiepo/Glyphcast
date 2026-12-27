class_name WaveSpawner
extends Node

signal wave_cleared(wave_idx: int)
signal campaign_cleared(stage_idx: int, gold_reward: int)
signal perk_milestone_reached

const _ArenaObs := preload("res://scripts/combat/arena_obstacles.gd")
const _SideBg := preload("res://scripts/combat/side_scroller_bg_drawer.gd")

var enemies_parent: Node2D = null
var projectiles_parent: Node2D = null
var vfx_parent: Node2D = null
var arena_obstacles: _ArenaObs = null
var arena_bounds: Rect2 = Rect2(10, 32, 460, 228)

var stage_data: StageData = null
var current_wave: int = 0
var is_endless: bool = false
var _enemy_db: Dictionary = {}
var _active_count: int = 0
var _spawning: bool = false
var _paused_for_flow: bool = false
var _spawn_run_id: int = 0
var _pending_queue: PackedStringArray = PackedStringArray()
var _pending_idx: int = 0
var _pending_hp_mult: float = 1.0
var _spawn_timer: float = 0.0


func _ready() -> void:
	_enemy_db[&"goblin"] = load("res://resources/enemies/goblin_swarmer.tres")
	_enemy_db[&"shielder"] = load("res://resources/enemies/ironbound_shielder.tres")
	_enemy_db[&"sniper"] = load("res://resources/enemies/bone_sniper.tres")
	_enemy_db[&"bomber"] = load("res://resources/enemies/blight_bomber.tres")
	_enemy_db[&"hex_weaver"] = load("res://resources/enemies/hex_weaver.tres")
	_enemy_db[&"boss_warden"] = load("res://resources/enemies/iron_warden.tres")
	_enemy_db[&"boss_archlich"] = load("res://resources/enemies/archlich_malakor.tres")
	_enemy_db[&"boss_sword_saint"] = load("res://resources/enemies/sword_saint.tres")
	_enemy_db[&"boss_bone_fox"] = load("res://resources/enemies/bone_fox.tres")
	_enemy_db[&"boss_tomb_priest"] = load("res://resources/enemies/tomb_priest.tres")
	_enemy_db[&"boss_crimson_thunder"] = load("res://resources/enemies/crimson_thunder.tres")
	_enemy_db[&"ho_anh_tieu_yeu"] = load("res://resources/enemies/ho_anh_tieu_yeu.tres")
	_enemy_db[&"mo_binh_khien_go"] = load("res://resources/enemies/mo_binh_khien_go.tres")


func start_stage(p_stage_idx: int, endless_mode: bool = false) -> void:
	clear_all_enemies()
	is_endless = endless_mode
	stage_data = StageLibrary.get_stage(p_stage_idx)
	current_wave = 0
	_paused_for_flow = false
	next_wave()


func clear_all_enemies() -> void:
	_spawn_run_id += 1
	_spawning = false
	_pending_queue = PackedStringArray()
	_pending_idx = 0
	_spawn_timer = 0.0
	_active_count = 0
	if enemies_parent != null:
		for child in enemies_parent.get_children():
			child.queue_free()
	EventBus.boss_hp_changed.emit("", 0.0, 1.0, false)


func resume_next_wave() -> void:
	_paused_for_flow = false
	next_wave()


func get_total_waves() -> int:
	if is_endless or stage_data == null:
		return 0
	return stage_data.wave_queues.size()


func next_wave() -> void:
	current_wave += 1
	if is_endless:
		GameState.record_endless_wave(current_wave)
	EventBus.wave_progressed.emit(current_wave, get_total_waves(), is_endless)
	var hp_mult: float = (1.0 + 0.18 * float(maxi(0, current_wave - 1))) if is_endless else stage_data.hp_multiplier
	var queue: PackedStringArray = _build_wave_queue(current_wave)
	if not is_endless and stage_data != null and stage_data.stage_index == 1 and current_wave == 2:
		var rules := get_tree().get_first_node_in_group("stage_rules") if is_inside_tree() else null
		if rules != null and rules.has_method("trigger_mist_now"):
			rules.call("trigger_mist_now")
	_spawn_sequence(queue, hp_mult)


func _build_wave_queue(wave_idx: int) -> PackedStringArray:
	if is_endless:
		var q := PackedStringArray()
		for _i in range(4 + mini(wave_idx, 10)):
			q.append("goblin")
		q.append("shielder")
		q.append("sniper")
		if wave_idx % 2 == 0:
			q.append("bomber")
		if wave_idx % 3 == 0:
			q.append("hex_weaver")
		if wave_idx % 10 == 0:
			q.append("boss_archlich")
		elif wave_idx % 7 == 0:
			q.append("boss_sword_saint")
		elif wave_idx % 5 == 0:
			q.append("boss_warden")
		return q

	var wi: int = wave_idx - 1
	if stage_data != null and wi >= 0 and wi < stage_data.wave_queues.size():
		var sq := (stage_data.wave_queues[wi] as PackedStringArray).duplicate()
		if wi == stage_data.wave_queues.size() - 1:
			if stage_data.stage_index == 1 and not sq.has("boss_bone_fox"):
				sq.append("boss_bone_fox")
			elif stage_data.stage_index == 2 and not sq.has("boss_sword_saint"):
				sq.append("boss_sword_saint")
			elif stage_data.stage_index == 5 and not sq.has("boss_tomb_priest"):
				sq.append("boss_tomb_priest")
			elif stage_data.stage_index == 10 and not sq.has("boss_crimson_thunder"):
				sq.append("boss_crimson_thunder")
		return sq
	return PackedStringArray(["goblin", "goblin"])


func _spawn_sequence(queue: PackedStringArray, hp_mult: float) -> void:
	_pending_queue = queue
	_pending_idx = 0
	_pending_hp_mult = hp_mult
	_spawn_timer = 0.0
	if queue.is_empty():
		_spawning = false
		_check_wave_done()
		return
	_spawning = true
	_spawn_enemy(StringName(_pending_queue[_pending_idx]), _pending_hp_mult)
	_pending_idx += 1
	if _pending_idx >= _pending_queue.size():
		_spawning = false
		_check_wave_done()
	else:
		_spawn_timer = 0.45


func _process(delta: float) -> void:
	if not _spawning or _paused_for_flow or not is_inside_tree():
		return
	_spawn_timer -= delta
	if _spawn_timer > 0.0:
		return
	if _pending_idx < _pending_queue.size():
		_spawn_enemy(StringName(_pending_queue[_pending_idx]), _pending_hp_mult)
		_pending_idx += 1
		_spawn_timer = 0.45
	if _pending_idx >= _pending_queue.size():
		_spawning = false
		_check_wave_done()


func _spawn_enemy(id: StringName, hp_mult: float) -> void:
	if not _enemy_db.has(id) or enemies_parent == null:
		return
	var data := _enemy_db[id] as EnemyData
	var enemy: EnemyBase
	if id == &"boss_tomb_priest" or data.id == &"tomb_priest":
		enemy = BossTombPriest.new()
	elif id == &"boss_bone_fox" or data.id == &"bone_fox":
		enemy = BossBoneFox.new()
	elif id == &"boss_crimson_thunder" or data.id == &"crimson_thunder":
		enemy = BossCrimsonThunder.new()
	elif id == &"boss_sword_saint" or data.id == &"sword_saint":
		enemy = BossSwordSaint.new()
	elif id == &"boss_archlich" or data.archetype == EnemyData.Archetype.BOSS_ARCHLICH or data.id == &"archlich_malakor":
		enemy = BossArchlich.new()
	elif id == &"boss_warden" or data.archetype == EnemyData.Archetype.BOSS_WARDEN or data.id == &"iron_warden" or data.is_boss:
		enemy = BossWarden.new()
	elif id == &"ho_anh_tieu_yeu" or data.id == &"ho_anh_tieu_yeu":
		enemy = EnemyHoAnh.new()
	elif id == &"mo_binh_khien_go" or data.id == &"mo_binh_khien_go":
		enemy = EnemyMoBinh.new()
	elif data.archetype == EnemyData.Archetype.HEX_WEAVER:
		enemy = EnemyHexWeaver.new()
	else:
		enemy = EnemyBase.new()
	enemy.arena_bounds = arena_bounds
	var desired: Vector2
	if enemy is BossArchlich or enemy is BossTombPriest:
		desired = Vector2(392.0, 108.0)
	elif data.is_boss:
		desired = Vector2(408.0, _SideBg.GROUND_Y - 20.0)
	elif data.archetype == EnemyData.Archetype.HEX_WEAVER:
		desired = Vector2(randf_range(340.0, 444.0), randf_range(104.0, 132.0))
	elif id == &"ho_anh_tieu_yeu" and current_wave == 2 and stage_data != null and stage_data.stage_index == 1:
		desired = Vector2(368.0, 174.0 - maxf(8.0, data.box_size.y * 0.5))
	elif data.archetype == EnemyData.Archetype.SNIPER and randf() < 0.5:
		desired = Vector2(randf_range(330.0, 405.0), 174.0 - maxf(8.0, data.box_size.y * 0.5))
	else:
		desired = Vector2(randf_range(375.0, 452.0), _SideBg.GROUND_Y - maxf(8.0, data.box_size.y * 0.5))
	var obs: _ArenaObs = arena_obstacles
	if obs == null and is_inside_tree():
		obs = get_tree().get_first_node_in_group("arena_obstacles") as _ArenaObs
	var spawn_pos: Vector2 = obs.find_clear_spawn_pos(desired, maxf(8.0, data.box_size.x * 0.5 + 2.0)) if obs != null else desired
	enemy.setup(data, hp_mult, spawn_pos, projectiles_parent, vfx_parent)
	enemy.enemy_died.connect(_on_enemy_died)
	enemies_parent.add_child(enemy)
	_active_count += 1


func _on_enemy_died(_enemy: EnemyBase) -> void:
	_active_count = maxi(0, _active_count - 1)
	_check_wave_done()


func _check_wave_done() -> void:
	if _spawning or _active_count > 0 or _paused_for_flow:
		return
	wave_cleared.emit(current_wave)
	if not is_endless:
		if current_wave >= get_total_waves():
			_paused_for_flow = true
			campaign_cleared.emit(stage_data.stage_index, stage_data.gold_clear_reward)
		elif current_wave in stage_data.perk_after_waves:
			_paused_for_flow = true
			perk_milestone_reached.emit()
		else:
			next_wave()
	else:
		GameState.add_gold(18 * current_wave)
		if current_wave % 3 == 0:
			_paused_for_flow = true
			perk_milestone_reached.emit()
		else:
			next_wave()
