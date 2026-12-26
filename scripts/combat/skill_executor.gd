class_name SkillExecutor
extends Node

const _Mage := preload("res://scripts/combat/skill_exec_mage.gd")
const _Paladin := preload("res://scripts/combat/skill_exec_paladin.gd")
const _Assassin := preload("res://scripts/combat/skill_exec_assassin.gd")
const _Swordmaster := preload("res://scripts/combat/skill_exec_swordmaster.gd")
const _Ranger := preload("res://scripts/combat/skill_exec_ranger.gd")
const _Stats := preload("res://scripts/entities/player_stats_helper.gd")
const _Scheduler := preload("res://scripts/combat/combat_sync_scheduler.gd")

var player: PlayerEntity = null
var vfx_parent: Node2D = null
var hitstop: HitstopController = null
var sync_scheduler: _Scheduler = null
var controller: Node = null


func find_target_pos(skill: SkillData) -> Vector2:
	if player == null:
		return Vector2(240, 135)
	var enemies := SkillExecutorHelpers.alive_enemies(get_tree())
	if enemies.is_empty():
		return player.global_position + player.get_last_facing() * 64.0
	match skill.target_mode:
		SkillData.TargetMode.SELF_AOE:
			return player.global_position
		SkillData.TargetMode.CLUSTER:
			return SkillExecutorHelpers.find_cluster_center(enemies, 48.0)
		SkillData.TargetMode.NEAREST_FROZEN_OR_SHIELD, SkillData.TargetMode.LINE_PIERCE:
			return SkillExecutorHelpers.find_priority_breaker(player.global_position, enemies)
		SkillData.TargetMode.BACKLINE_OR_BURN:
			return SkillExecutorHelpers.pick_arc_first(enemies).global_position
		SkillData.TargetMode.DASH_DIR:
			return player.global_position + player.get_last_facing() * 92.0
		_:
			return player.global_position


func execute_skill(skill: SkillData, result: StringName) -> void:
	if player == null or skill == null:
		return
	if sync_scheduler == null:
		sync_scheduler = _Scheduler.new()
		add_child(sync_scheduler)
	player.play_cast_anim(maxf(0.28, skill.windup_sec + skill.active_sec))
	if vfx_parent != null:
		SkillVfxPlayer.spawn_cast_anticipation(vfx_parent, player.global_position, skill.accent_color, maxf(0.08, skill.windup_sec))
	var crit: float = _Stats.compute_crit_roll()
	var mult: float = (
		GameState.get_skill_power_mult()
		* float(GameState.perk_mods.get("skill_dmg_mult", 1.0))
		* (1.0 + float(GameState.get_skill_level(skill.id) - 1) * 0.15)
		* crit
	)
	var is_awakened: bool = false
	if GameState.consume_awakened():
		is_awakened = true
		mult *= 1.35
		BoxVfx.spawn_text(vfx_parent, player.global_position + Vector2(0, -28), "AWAKENED!", Color(1.0, 0.92, 0.35), 9)
		if GameState.get_selected_hero().id == &"runebreaker":
			var sig_mp: float = 15.0 + float(_Stats.get_sig_level(&"runebreaker")) * 4.0
			player.add_mana(sig_mp)
			BoxVfx.spawn_text(vfx_parent, player.global_position + Vector2(0, -38), "+%d MP" % int(round(sig_mp)), Color(0.42, 0.96, 0.9), 8)
	else:
		GameState.add_glyph_charge(1)

	if _Mage.execute(self, skill, mult, is_awakened, result): return
	if _Paladin.execute(self, skill, mult, is_awakened, result): return
	if _Assassin.execute(self, skill, mult, is_awakened, result): return
	if _Swordmaster.execute(self, skill, mult, is_awakened, result): return
	_Ranger.execute(self, skill, mult, is_awakened, result)


func can_apply_impact() -> bool:
	if player == null or not is_instance_valid(player) or player._is_dead:
		return false
	if controller != null and controller.get("state") != CombatController.State.NORMAL:
		return false
	return true


func schedule_impact(delay_sec: float, callback: Callable) -> void:
	sync_scheduler.schedule(delay_sec, callback)


func trigger_impact_hitstop(skill: SkillData, is_awakened: bool, result: StringName) -> void:
	if hitstop == null:
		return
	var scale_m: float = 1.35 if is_awakened else (1.15 if result == &"perfect" else 1.0)
	hitstop.trigger(skill.hitstop_sec * scale_m, skill.shake_px * scale_m, true)


func spawn_telegraph(pos: Vector2, radius: float, color: Color, dur: float) -> void:
	if vfx_parent != null:
		BoxVfx.spawn_ring(vfx_parent, pos, radius, color, maxf(0.12, dur))


func spawn_shatter_burst(pos: Vector2, dmg: float) -> void:
	BoxVfx.spawn_ring(vfx_parent, pos, 44.0, Color(0.55, 0.92, 1.0), 0.3)
	BoxVfx.spawn_text(vfx_parent, pos + Vector2(0, -22), "SHATTER!", Color(0.55, 0.95, 1.0), 9)
	SkillVfxPlayer.spawn(vfx_parent, "impacts__crit-hit", pos, Color(0.65, 0.96, 1.0), 0.48, 0.0, true, 1.7)
	EventBus.reaction_triggered.emit(&"shatter", pos)
	for other in SkillExecutorHelpers.alive_enemies(get_tree()):
		if other.global_position.distance_to(pos) <= 44.0:
			other.break_shield()
			other.take_damage(dmg, true, false)
