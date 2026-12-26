class_name EnemyCombatHelper
extends RefCounted

const _Prog := preload("res://scripts/data/progression_service.gd")
const _Quest := preload("res://scripts/data/quest_service.gd")
const _Equip := preload("res://scripts/data/equipment_service.gd")
const _Loot := preload("res://scripts/entities/loot_drop.gd")
const _ArenaObs := preload("res://scripts/combat/arena_obstacles.gd")

const ALL_CLASSES := ["mage", "paladin", "assassin", "swordmaster", "ranger"]


static func get_obstacles(node: Node) -> _ArenaObs:
	return node.get_tree().get_first_node_in_group("arena_obstacles") as _ArenaObs if (node != null and node.is_inside_tree()) else null

static func move_steered(enemy: EnemyBase, dir: Vector2, step_dist: float) -> void:
	if step_dist <= 0.0: return
	var obs := get_obstacles(enemy); var rad: float = enemy.get_hit_radius()
	var steered: Vector2 = obs.steer_around(enemy.global_position, dir, rad) if obs != null else dir
	enemy.global_position += steered * step_dist
	if obs != null: enemy.global_position = obs.resolve_circle_collision(enemy.global_position, rad)

static func resolve_obstacles(enemy: EnemyBase) -> void:
	var obs := get_obstacles(enemy)
	if obs != null: enemy.global_position = obs.resolve_circle_collision(enemy.global_position, enemy.get_hit_radius())


static func handle_death_rewards(enemy: EnemyBase, give_reward: bool) -> void:
	if not give_reward or enemy.data == null:
		return
	GameState.register_kill()
	_Quest.record_kill(1)
	if enemy.data.is_boss or enemy is BossWarden or enemy is BossArchlich:
		var boss_arch: int = int(EnemyData.Archetype.BOSS_ARCHLICH) if (enemy is BossArchlich or enemy.data.archetype == EnemyData.Archetype.BOSS_ARCHLICH or enemy.data.id == &"archlich_malakor") else int(EnemyData.Archetype.BOSS_WARDEN)
		_Quest.record_boss_kill(boss_arch)

	var base_xp: int = _get_base_xp(enemy)
	var xp_gain: int = maxi(1, int(round(float(base_xp) * _Prog.get_greed_mult())))
	_Prog.add_player_xp(xp_gain)
	_Prog.add_hero_xp(GameState.get_selected_hero().id, xp_gain)

	var obs := get_obstacles(enemy)
	var clear_pos: Vector2 = obs.find_clear_spawn_pos(enemy.global_position, 6.0) if obs != null else enemy.global_position
	var pickup_parent: Node2D = _get_pickups_parent(enemy)
	var vfx: Node2D = enemy.vfx_parent
	if pickup_parent != null:
		var gold_orb := PickupOrb.new()
		pickup_parent.add_child(gold_orb)
		gold_orb.setup(PickupOrb.Kind.GOLD, clear_pos, float(enemy.data.gold_reward), vfx)
		if enemy.data.is_boss or randf() < 0.15:
			var heal_orb := PickupOrb.new()
			pickup_parent.add_child(heal_orb)
			heal_orb.setup(PickupOrb.Kind.HEAL, clear_pos, 0.18 if enemy.data.is_boss else 0.12, vfx)
	else:
		GameState.add_gold(enemy.data.gold_reward)

	_roll_loot_drops(enemy, obs)


static func _get_pickups_parent(enemy: EnemyBase) -> Node2D:
	var ctrl: Variant = enemy.get("controller")
	if ctrl != null and is_instance_valid(ctrl) and ctrl.get("pickups_root") is Node2D:
		return ctrl.get("pickups_root") as Node2D
	if enemy.is_inside_tree():
		var cc := enemy.get_tree().root.find_child("CombatController", true, false)
		if cc != null and cc.get("pickups_root") is Node2D:
			return cc.get("pickups_root") as Node2D
		if enemy.get_tree().current_scene != null:
			var p_node := enemy.get_tree().current_scene.find_child("Pickups", true, false) as Node2D
			if p_node != null: return p_node
	return enemy.vfx_parent


static func _is_archlich(enemy: EnemyBase) -> bool:
	return enemy is BossArchlich or (enemy.data != null and (enemy.data.archetype == EnemyData.Archetype.BOSS_ARCHLICH or enemy.data.id == &"archlich_malakor"))


static func _is_warden(enemy: EnemyBase) -> bool:
	return not _is_archlich(enemy) and (enemy is BossWarden or (enemy.data != null and (enemy.data.is_boss or enemy.data.archetype == EnemyData.Archetype.BOSS_WARDEN or enemy.data.id == &"iron_warden")))


static func _get_base_xp(enemy: EnemyBase) -> int:
	if _is_archlich(enemy) or _is_warden(enemy): return 50
	match enemy.data.archetype:
		EnemyData.Archetype.SHIELDER, EnemyData.Archetype.HEX_WEAVER: return 12
		EnemyData.Archetype.SNIPER, EnemyData.Archetype.BOMBER: return 10
		_: return 5

static func _roll_loot_drops(enemy: EnemyBase, obs: _ArenaObs) -> void:
	var arch := enemy.data.archetype
	var drop_count: int = 0
	if _is_archlich(enemy): drop_count = 2
	elif _is_warden(enemy): drop_count = 1
	elif arch == EnemyData.Archetype.SHIELDER or arch == EnemyData.Archetype.HEX_WEAVER:
		if randf() < 0.32: drop_count = 1
	elif randf() < 0.18:
		drop_count = 1
	if drop_count <= 0: return
	var parent: Node2D = _get_pickups_parent(enemy)
	if parent == null: parent = enemy.get_parent() as Node2D
	if parent == null: return
	var player := enemy.get_tree().get_first_node_in_group("player") as Node2D if enemy.is_inside_tree() else null
	var hero_cls: String = String(GameState.get_selected_hero().hero_class)
	for i in range(drop_count):
		var cls_k: String = hero_cls if randf() < 0.65 else ALL_CLASSES[randi() % ALL_CLASSES.size()]
		var rarity: int = _roll_rarity(enemy, arch)
		var item: Dictionary = _Equip.create_item_instance(cls_k, "", rarity)
		var offset := Vector2(float(i - 0) * 14.0 - (7.0 if drop_count > 1 else 0.0), randf_range(-4.0, 4.0))
		var drop_pos: Vector2 = obs.find_clear_spawn_pos(enemy.global_position + offset, 8.0) if obs != null else (enemy.global_position + offset)
		var drop := _Loot.new()
		parent.add_child(drop)
		drop.setup(item, drop_pos, player)


static func _roll_rarity(enemy: EnemyBase, arch: EnemyData.Archetype) -> int:
	var r: float = randf()
	var st: int = GameState.selected_stage_idx
	if _is_archlich(enemy):
		return 4 if r < 0.2 else (3 if r < 0.65 else 2)
	if _is_warden(enemy):
		return 3 if r < 0.35 else 2
	if arch == EnemyData.Archetype.SHIELDER or arch == EnemyData.Archetype.HEX_WEAVER:
		if st >= 6 and r < 0.1: return 3
		return 2 if r < 0.4 else 1
	if st >= 5 and r < 0.08: return 2
	return 1 if r < 0.3 else 0
