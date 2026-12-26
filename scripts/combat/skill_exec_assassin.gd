class_name SkillExecAssassin
extends RefCounted

const _Stats := preload("res://scripts/entities/player_stats_helper.gd")

static func execute(ex: SkillExecutor, skill: SkillData, mult: float, is_awk: bool, res: StringName) -> bool:
	match skill.id:
		&"frost_nova": _frost_nova(ex, skill, mult, is_awk, res); return true
		&"glacial_shuriken": _glacial_shuriken(ex, skill, mult, is_awk, res); return true
		&"shadow_blink": _shadow_blink(ex, skill, mult, is_awk, res); return true
		&"blizzard_flurry": _blizzard_flurry(ex, skill, mult, is_awk, res); return true
		&"absolute_zero": _absolute_zero(ex, skill, mult, is_awk, res); return true
		_: return false

static func _shatter_mult() -> float:
	return float(GameState.perk_mods.get("shatter_mult", 1.0)) * (1.0 + float(_Stats.get_sig_level(&"frost_stalker")) * 0.12)

static func _haste_dur() -> float:
	return 3.0 + float(_Stats.get_sig_level(&"frost_stalker")) * 0.25

static func _frost_nova(ex: SkillExecutor, skill: SkillData, mult: float, is_awk: bool, res: StringName) -> void:
	var radius: float = skill.aoe_radius * float(GameState.perk_mods.get("frost_radius_mult", 1.0))
	var delay: float = maxf(0.08, skill.windup_sec + skill.impact_delay_sec)
	ex.player.trigger_frost_haste(_haste_dur())
	ex.spawn_telegraph(ex.player.global_position, radius, skill.accent_color, delay)
	ex.schedule_impact(delay, func():
		if not ex.can_apply_impact(): return
		var pos: Vector2 = ex.player.global_position
		BoxVfx.spawn_ring(ex.vfx_parent, pos, radius, skill.accent_color, 0.32)
		SkillVfxPlayer.spawn_timed(ex.vfx_parent, skill.vfx_sheet_id, pos, Color(0.68, 0.92, 1.0), 0.54, 0.45, 0.0, true, 12)
		var hits: int = 0
		for e in SkillExecutorHelpers.alive_enemies(ex.get_tree()):
			var dist: float = e.global_position.distance_to(pos)
			if dist <= radius:
				e.take_damage(skill.base_power * mult, true, false); e.status.apply_frozen(2.2)
				e.apply_knockback(((e.global_position - pos).normalized() if dist > 0.1 else Vector2.UP) * 160.0); hits += 1
		ex.trigger_impact_hitstop(skill, is_awk, res); EventBus.skill_impact_applied.emit(skill.id, pos, hits)
	)

static func _glacial_shuriken(ex: SkillExecutor, skill: SkillData, mult: float, is_awk: bool, res: StringName) -> void:
	var target_pos: Vector2 = ex.find_target_pos(skill)
	var base_dir: Vector2 = (target_pos - ex.player.global_position).normalized()
	if base_dir.length() < 0.1: base_dir = ex.player.get_last_facing()
	var windup: float = maxf(0.08, skill.windup_sec)
	BoxVfx.spawn_bolt(ex.vfx_parent, ex.player.global_position, ex.player.global_position + base_dir * 26.0, skill.accent_color, windup)
	ex.schedule_impact(windup, func():
		if not ex.can_apply_impact(): return
		var p: PlayerEntity = ex.player; var dmg: float = skill.base_power * mult; var sm: float = _shatter_mult()
		SkillVfxPlayer.spawn(ex.vfx_parent, skill.vfx_sheet_id, p.global_position + base_dir * 18.0, Color(0.65, 0.94, 1.0), 0.4, base_dir.angle(), true, 1.8)
		var proj_parent: Node2D = p.projectiles_parent if p.projectiles_parent != null else ex.vfx_parent
		var obs: Node2D = SkillExecutorHelpers.get_obstacles(ex.controller, ex.get_tree())
		for deg in [-15.0, 0.0, 15.0]:
			SkillExecutorHelpers.spawn_piercing_shuriken(proj_parent, ex.vfx_parent, obs, p.global_position, base_dir.rotated(deg_to_rad(deg)), dmg, sm)
		ex.trigger_impact_hitstop(skill, is_awk, res); EventBus.skill_impact_applied.emit(skill.id, p.global_position, 0)
	)

static func _shadow_blink(ex: SkillExecutor, skill: SkillData, mult: float, is_awk: bool, res: StringName) -> void:
	var origin: Vector2 = ex.player.global_position; var dir: Vector2 = ex.player.get_last_facing()
	var delay: float = maxf(0.08, skill.windup_sec)
	SkillVfxPlayer.spawn(ex.vfx_parent, skill.vfx_sheet_id, origin, Color(0.68, 0.85, 1.0), 0.52, 0.0, true, 1.8)
	ex.schedule_impact(delay, func():
		if not ex.can_apply_impact(): return
		var p: PlayerEntity = ex.player
		p.global_position = SkillExecutorHelpers.resolve_dash_dest(ex.controller, origin + dir * 92.0, p)
		p.grant_dash_invuln(0.35); p.trigger_frost_haste(_haste_dur())
		BoxVfx.spawn_bolt(ex.vfx_parent, origin, p.global_position, Color(0.55, 0.78, 1.0), 0.2)
		SkillExecutorHelpers.spawn_ice_decoy(ex.vfx_parent, ex.controller, p, origin, skill.aoe_radius, skill.base_power * mult)
		ex.trigger_impact_hitstop(skill, is_awk, res)
	)

static func _blizzard_flurry(ex: SkillExecutor, skill: SkillData, mult: float, is_awk: bool, res: StringName) -> void:
	var delay: float = maxf(0.08, skill.windup_sec + skill.impact_delay_sec)
	ex.spawn_telegraph(ex.player.global_position, skill.aoe_radius, Color(0.62, 0.94, 1.0), delay)
	ex.schedule_impact(delay, func():
		if not ex.can_apply_impact(): return
		var pos: Vector2 = ex.player.global_position
		BoxVfx.spawn_ring(ex.vfx_parent, pos, skill.aoe_radius, Color(0.62, 0.94, 1.0), 0.36)
		SkillVfxPlayer.spawn_timed(ex.vfx_parent, skill.vfx_sheet_id, pos, Color(0.72, 0.96, 1.0), 0.85, 0.52, 0.0, true, 12)
		SkillVfxPlayer.spawn_timed(ex.vfx_parent, "melee__dagger-flurry", pos, Color(0.85, 0.98, 1.0), 0.65, 0.45, 0.0, true, 13)
		var frozen_hits: int = 0; var hits: int = 0
		for e in SkillExecutorHelpers.alive_enemies(ex.get_tree()):
			if e.global_position.distance_to(pos) <= skill.aoe_radius:
				if e.status.is_frozen(): frozen_hits += 1
				e.take_damage(skill.base_power * mult, true, false); hits += 1
		if frozen_hits > 0:
			var heal_pct: float = minf(0.28, float(frozen_hits) * 0.04)
			ex.player.heal(ex.player.max_hp * heal_pct)
			BoxVfx.spawn_text(ex.vfx_parent, pos + Vector2(0, -24), "HỒI %d%%!" % int(round(heal_pct * 100.0)), Color(0.45, 1.0, 0.72), 8)
		ex.trigger_impact_hitstop(skill, is_awk, res); EventBus.skill_impact_applied.emit(skill.id, pos, hits)
	)

static func _absolute_zero(ex: SkillExecutor, skill: SkillData, mult: float, is_awk: bool, res: StringName) -> void:
	var delay: float = maxf(0.08, skill.windup_sec + skill.impact_delay_sec)
	ex.spawn_telegraph(ex.player.global_position, skill.aoe_radius, skill.accent_color, delay)
	ex.schedule_impact(delay, func():
		if not ex.can_apply_impact(): return
		var pos: Vector2 = ex.player.global_position; var sm: float = _shatter_mult()
		BoxVfx.spawn_ring(ex.vfx_parent, pos, skill.aoe_radius, skill.accent_color, 0.36)
		SkillVfxPlayer.spawn_timed(ex.vfx_parent, skill.vfx_sheet_id, pos, Color(0.35, 0.82, 1.0), 0.78, 0.55, 0.0, false, 12)
		SkillVfxPlayer.spawn_timed(ex.vfx_parent, skill.vfx_sheet_id, pos, Color(0.65, 0.96, 1.0), 0.74, 0.55, 0.0, true, 13)
		var hits: int = 0
		for e in SkillExecutorHelpers.alive_enemies(ex.get_tree()):
			if e.global_position.distance_to(pos) <= skill.aoe_radius:
				var was_frozen: bool = e.status.is_frozen()
				e.take_damage(skill.base_power * mult, true, false)
				if was_frozen and not e.is_dead:
					e.status.frozen_time = 0.0
					ex.spawn_shatter_burst(e.global_position, e.max_hp * (0.05 if (e.data != null and e.data.is_boss) else 0.18) * sm)
				elif not e.is_dead:
					e.status.apply_frozen(3.0)
				hits += 1
		ex.trigger_impact_hitstop(skill, is_awk, res); EventBus.skill_impact_applied.emit(skill.id, pos, hits)
	)
