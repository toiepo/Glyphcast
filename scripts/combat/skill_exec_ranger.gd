class_name SkillExecRanger
extends RefCounted

const _Stats := preload("res://scripts/entities/player_stats_helper.gd")

static func execute(ex: SkillExecutor, skill: SkillData, mult: float, is_awk: bool, res: StringName) -> bool:
	match skill.id:
		&"thorn_snare": _thorn_snare(ex, skill, mult, is_awk, res); return true
		&"piercing_gale_arrow": _gale_arrow(ex, skill, mult, is_awk, res); return true
		&"emerald_arrow_rain": _arrow_rain(ex, skill, mult, is_awk, res); return true
		&"spirit_wind_step": _wind_step(ex, skill, mult, is_awk, res); return true
		&"verdant_skyfall": _verdant_skyfall(ex, skill, mult, is_awk, res); return true
		_: return false

static func _poison_bonus() -> float: return float(_Stats.get_sig_level(&"sylvan_ranger")) * 1.5
static func _range_bonus() -> float: return 0.18 + float(_Stats.get_sig_level(&"sylvan_ranger")) * 0.05

static func _thorn_snare(ex: SkillExecutor, skill: SkillData, mult: float, is_awk: bool, res: StringName) -> void:
	var center: Vector2 = ex.find_target_pos(skill)
	var delay: float = maxf(0.08, skill.windup_sec + skill.impact_delay_sec)
	ex.spawn_telegraph(center, skill.aoe_radius, skill.accent_color, delay)
	ex.schedule_impact(delay, func():
		if not ex.can_apply_impact(): return
		BoxVfx.spawn_ring(ex.vfx_parent, center, skill.aoe_radius, skill.accent_color, 0.3)
		BoxVfx.spawn_ring(ex.vfx_parent, center, skill.aoe_radius * 0.58, Color(0.26, 0.76, 0.34), 0.36)
		SkillVfxPlayer.spawn_timed(ex.vfx_parent, skill.vfx_sheet_id, center, Color(0.24, 0.74, 0.32, 0.92), 0.62, 0.48, 0.0, false, 12)
		SkillVfxPlayer.spawn_timed(ex.vfx_parent, skill.vfx_sheet_id, center, Color(0.55, 1.0, 0.46, 0.85), 0.56, 0.48, 0.5, true, 13)
		var pdps: float = 6.0 + _poison_bonus(); var hits: int = 0
		for e in SkillExecutorHelpers.alive_enemies(ex.get_tree()):
			if e.global_position.distance_to(center) <= skill.aoe_radius:
				e.take_damage(skill.base_power * mult, true, false); e.status.apply_root(2.2); e.status.apply_poison(3.5, pdps); hits += 1
		ex.trigger_impact_hitstop(skill, is_awk, res); EventBus.skill_impact_applied.emit(skill.id, center, hits)
	)

static func _gale_arrow(ex: SkillExecutor, skill: SkillData, mult: float, is_awk: bool, res: StringName) -> void:
	var target_pos: Vector2 = ex.find_target_pos(skill)
	var dir: Vector2 = (target_pos - ex.player.global_position).normalized()
	if dir.length() < 0.1: dir = ex.player.get_last_facing()
	var windup: float = maxf(0.08, skill.windup_sec)
	BoxVfx.spawn_bolt(ex.vfx_parent, ex.player.global_position, ex.player.global_position + dir * 28.0, skill.accent_color, windup)
	ex.schedule_impact(windup, func():
		if not ex.can_apply_impact(): return
		var p: PlayerEntity = ex.player
		var spd: float = 295.0 + float(_Stats.get_sig_level(&"sylvan_ranger")) * 15.0
		var proj_parent: Node2D = p.projectiles_parent if p.projectiles_parent != null else ex.vfx_parent
		var obs: Node2D = SkillExecutorHelpers.get_obstacles(ex.controller, ex.get_tree())
		SkillVfxPlayer.spawn_timed(ex.vfx_parent, skill.vfx_sheet_id, p.global_position + dir * 16.0, Color(0.46, 1.0, 0.58), 0.46, 0.36, dir.angle(), true, 12)
		SkillExecutorHelpers.spawn_gale_arrow(proj_parent, ex.vfx_parent, obs, p.global_position, dir, spd, skill.base_power * mult, 99, true, 5.0 + _poison_bonus(), _range_bonus(), Callable())
		ex.trigger_impact_hitstop(skill, is_awk, res); EventBus.skill_impact_applied.emit(skill.id, p.global_position, 0)
	)

static func _arrow_rain(ex: SkillExecutor, skill: SkillData, mult: float, is_awk: bool, res: StringName) -> void:
	var target_pos: Vector2 = ex.find_target_pos(skill)
	var total_delay: float = maxf(0.08, skill.windup_sec + skill.impact_delay_sec)
	var w0: float = maxf(0.08, skill.windup_sec); var step: float = maxf(0.04, (total_delay - w0) * 0.5)
	ex.spawn_telegraph(target_pos, skill.aoe_radius, skill.accent_color, total_delay)
	var total_hits := {"count": 0}; var wave_dmg: float = (skill.base_power / 3.0) * mult; var pdps: float = 10.0 + _poison_bonus()
	for wave in range(3):
		ex.schedule_impact(w0 + float(wave) * step, func():
			if not ex.can_apply_impact(): return
			BoxVfx.spawn_ring(ex.vfx_parent, target_pos, skill.aoe_radius * 0.9, skill.accent_color, 0.22)
			SkillVfxPlayer.spawn_timed(ex.vfx_parent, skill.vfx_sheet_id, target_pos, Color(0.4, 0.96, 0.52), 0.7, 0.38, float(wave) * 0.8, true, 12)
			for e in SkillExecutorHelpers.alive_enemies(ex.get_tree()):
				if e.global_position.distance_to(target_pos) <= skill.aoe_radius:
					e.take_damage(wave_dmg, true, false); e.status.apply_poison(4.0, pdps)
					total_hits["count"] = int(total_hits["count"]) + 1
			if wave == 2:
				ex.trigger_impact_hitstop(skill, is_awk, res)
				EventBus.skill_impact_applied.emit(skill.id, target_pos, int(total_hits["count"]))
		)

static func _wind_step(ex: SkillExecutor, skill: SkillData, mult: float, is_awk: bool, res: StringName) -> void:
	var p: PlayerEntity = ex.player; var origin: Vector2 = p.global_position; var away_dir: Vector2 = -p.get_last_facing()
	var enemies := SkillExecutorHelpers.alive_enemies(ex.get_tree())
	if not enemies.is_empty():
		var nearest: EnemyBase = enemies[0]
		for e in enemies:
			if e.global_position.distance_to(origin) < nearest.global_position.distance_to(origin): nearest = e
		if origin.distance_to(nearest.global_position) > 0.1: away_dir = (origin - nearest.global_position).normalized()
	p.heal(p.max_hp * 0.18); p.activate_speed_buff(3.0, 1.25); p.grant_dash_invuln(0.3)
	p.global_position = SkillExecutorHelpers.resolve_dash_dest(ex.controller, origin + away_dir * skill.aoe_radius, p)
	BoxVfx.spawn_bolt(ex.vfx_parent, origin, p.global_position, skill.accent_color, 0.22)
	SkillVfxPlayer.spawn_timed(ex.vfx_parent, skill.vfx_sheet_id, origin, Color(0.48, 0.98, 0.66), 0.44, 0.38, 0.0, true, 12)
	SkillVfxPlayer.spawn_timed(ex.vfx_parent, skill.vfx_sheet_id, p.global_position, Color(0.6, 1.0, 0.72), 0.55, 0.42, 0.0, true, 12)
	ex.schedule_impact(maxf(0.08, skill.windup_sec), func():
		if not ex.can_apply_impact(): return
		BoxVfx.spawn_ring(ex.vfx_parent, origin, 44.0, skill.accent_color, 0.24)
		var hits: int = 0
		for e in SkillExecutorHelpers.alive_enemies(ex.get_tree()):
			if e.global_position.distance_to(origin) <= 44.0: e.take_damage(skill.base_power * mult, true, false); hits += 1
		ex.trigger_impact_hitstop(skill, is_awk, res); EventBus.skill_impact_applied.emit(skill.id, origin, hits)
	)

static func _verdant_skyfall(ex: SkillExecutor, skill: SkillData, mult: float, is_awk: bool, res: StringName) -> void:
	var target_pos: Vector2 = ex.find_target_pos(skill)
	var windup: float = maxf(0.08, skill.windup_sec)
	var delay: float = maxf(0.08, windup + skill.impact_delay_sec)
	ex.spawn_telegraph(target_pos, skill.aoe_radius, skill.accent_color, delay)
	BoxVfx.spawn_bolt(ex.vfx_parent, target_pos + Vector2(12.0, -56.0), target_pos, Color(0.55, 1.0, 0.58), windup)
	ex.schedule_impact(windup, func():
		if not ex.can_apply_impact(): return
		SkillVfxPlayer.spawn_timed(ex.vfx_parent, skill.vfx_sheet_id, target_pos, Color(0.42, 1.0, 0.52), 0.72, 0.48, 0.0, true, 12)
	)
	ex.schedule_impact(delay, func():
		if not ex.can_apply_impact(): return
		BoxVfx.spawn_ring(ex.vfx_parent, target_pos, skill.aoe_radius, skill.accent_color, 0.36)
		SkillVfxPlayer.spawn_timed(ex.vfx_parent, "ice__blizzard-vortex", target_pos, Color(0.24, 0.78, 0.36, 0.92), 0.78, 0.54, 0.0, false, 12)
		SkillVfxPlayer.spawn_timed(ex.vfx_parent, "ice__blizzard-vortex", target_pos, Color(0.6, 1.0, 0.55), 0.74, 0.54, 0.4, true, 13)
		var pdps: float = 12.0 + _poison_bonus(); var hits: int = 0
		for e in SkillExecutorHelpers.alive_enemies(ex.get_tree()):
			if e.global_position.distance_to(target_pos) <= skill.aoe_radius:
				e.take_damage(skill.base_power * mult, true, false); e.status.apply_root(2.5); e.status.apply_poison(4.5, pdps); hits += 1
		ex.trigger_impact_hitstop(skill, is_awk, res); EventBus.skill_impact_applied.emit(skill.id, target_pos, hits)
	)
