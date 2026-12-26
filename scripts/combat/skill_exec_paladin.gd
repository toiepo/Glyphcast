class_name SkillExecPaladin
extends RefCounted

const _Stats := preload("res://scripts/entities/player_stats_helper.gd")


static func execute(ex: SkillExecutor, skill: SkillData, mult: float, is_awk: bool, res: StringName) -> bool:
	match skill.id:
		&"aegis_bash": _aegis_bash(ex, skill, mult, is_awk, res); return true
		&"titan_breaker": _titan_breaker(ex, skill, mult, is_awk, res); return true
		&"consecrated_slam": _consecrated_slam(ex, skill, mult, is_awk, res); return true
		&"oath_of_valor": _oath_of_valor(ex, skill, is_awk, res); return true
		&"divine_judgment": _divine_judgment(ex, skill, mult, is_awk, res); return true
		_: return false


static func _aegis_bash(ex: SkillExecutor, skill: SkillData, mult: float, is_awk: bool, res: StringName) -> void:
	var p: PlayerEntity = ex.player
	var sig_lv: int = _Stats.get_sig_level(&"iron_paladin")
	p.activate_parry_window(0.7, 36.0, 20.0)
	var dir: Vector2 = p.get_last_facing()
	var enemies := SkillExecutorHelpers.alive_enemies(ex.get_tree())
	if not enemies.is_empty():
		var nearest: EnemyBase = enemies[0]
		for e in enemies:
			if e.global_position.distance_to(p.global_position) < nearest.global_position.distance_to(p.global_position):
				nearest = e
		dir = (nearest.global_position - p.global_position).normalized()
	var delay: float = maxf(0.08, skill.windup_sec + skill.impact_delay_sec)
	ex.spawn_telegraph(p.global_position + dir * 24.0, skill.aoe_radius * 0.72, skill.accent_color, delay)
	ex.schedule_impact(delay, func():
		if not ex.can_apply_impact(): return
		p.global_position = SkillExecutorHelpers.resolve_dash_dest(ex.controller, p.global_position + dir * 28.0, p)
		BoxVfx.spawn_ring(ex.vfx_parent, p.global_position, skill.aoe_radius * 0.72, skill.accent_color, 0.25)
		SkillVfxPlayer.spawn(ex.vfx_parent, skill.vfx_sheet_id, p.global_position, Color(0.55, 0.78, 1.0), 0.55, 0.0, true, 1.8)
		var dmg: float = skill.base_power * mult * (1.0 + float(sig_lv) * 0.08)
		var hits: int = 0
		for e in SkillExecutorHelpers.alive_enemies(ex.get_tree()):
			var d: float = e.global_position.distance_to(p.global_position)
			if d <= skill.aoe_radius:
				e.take_damage(dmg, true, false)
				e.status.apply_stun(1.8)
				e.apply_knockback(((e.global_position - p.global_position).normalized() if d > 0.1 else dir) * 140.0)
				hits += 1
		ex.trigger_impact_hitstop(skill, is_awk, res)
		EventBus.skill_impact_applied.emit(skill.id, p.global_position, hits)
	)


static func _titan_breaker(ex: SkillExecutor, skill: SkillData, mult: float, is_awk: bool, res: StringName) -> void:
	var center: Vector2 = ex.find_target_pos(skill)
	var delay: float = maxf(0.08, skill.windup_sec + skill.impact_delay_sec)
	ex.spawn_telegraph(center, skill.aoe_radius, skill.accent_color, delay)
	ex.schedule_impact(delay, func():
		if not ex.can_apply_impact(): return
		var dmg: float = skill.base_power * mult
		BoxVfx.spawn_ring(ex.vfx_parent, center, skill.aoe_radius, skill.accent_color, 0.26)
		SkillVfxPlayer.spawn_timed(ex.vfx_parent, skill.vfx_sheet_id, center, Color(1.0, 0.86, 0.48), 0.56, 0.42, 0.0, false, 12)
		SkillVfxPlayer.spawn_timed(ex.vfx_parent, skill.vfx_sheet_id, center, Color(1.0, 0.92, 0.65), 0.54, 0.42, 0.0, true, 13)
		var shatter_mult: float = float(GameState.perk_mods.get("shatter_mult", 1.0))
		var hits: int = 0
		for e in SkillExecutorHelpers.alive_enemies(ex.get_tree()):
			if e.global_position.distance_to(center) <= skill.aoe_radius:
				var was_frozen: bool = e.status.is_frozen()
				e.break_shield(); e.status.apply_exposed(4.5); e.take_damage(dmg, true, false)
				hits += 1
				if was_frozen and not e.is_dead:
					e.status.frozen_time = 0.0
					var pct: float = 0.04 if (e.data != null and e.data.is_boss) else 0.15
					ex.spawn_shatter_burst(e.global_position, e.max_hp * pct * shatter_mult)
		ex.trigger_impact_hitstop(skill, is_awk, res)
		EventBus.skill_impact_applied.emit(skill.id, center, hits)
	)


static func _consecrated_slam(ex: SkillExecutor, skill: SkillData, mult: float, is_awk: bool, res: StringName) -> void:
	var delay: float = maxf(0.08, skill.windup_sec + skill.impact_delay_sec)
	ex.spawn_telegraph(ex.player.global_position, skill.aoe_radius, Color(1.0, 0.84, 0.28), delay)
	ex.schedule_impact(delay, func():
		if not ex.can_apply_impact(): return
		var pos: Vector2 = ex.player.global_position
		BoxVfx.spawn_ring(ex.vfx_parent, pos, skill.aoe_radius, Color(1.0, 0.84, 0.28), 0.34)
		SkillVfxPlayer.spawn_timed(ex.vfx_parent, skill.vfx_sheet_id, pos, Color(1.0, 0.9, 0.45), 0.58, 0.48, 0.0, true, 12)
		var hits: int = 0
		for e in SkillExecutorHelpers.alive_enemies(ex.get_tree()):
			var dist: float = e.global_position.distance_to(pos)
			if dist <= skill.aoe_radius:
				e.take_damage(skill.base_power * mult, true, false)
				e.status.apply_burn(3.0, 6.0)
				e.apply_knockback(((e.global_position - pos).normalized() if dist > 0.1 else Vector2.UP) * 165.0)
				hits += 1
		ex.trigger_impact_hitstop(skill, is_awk, res)
		EventBus.skill_impact_applied.emit(skill.id, pos, hits)
	)


static func _oath_of_valor(ex: SkillExecutor, skill: SkillData, is_awk: bool, res: StringName) -> void:
	var p: PlayerEntity = ex.player
	p.heal(p.max_hp * 0.25)
	p.activate_oath_buff(4.0, 0.35)
	BoxVfx.spawn_ring(ex.vfx_parent, p.global_position, skill.aoe_radius, Color(1.0, 0.94, 0.55), 0.34)
	BoxVfx.spawn_text(ex.vfx_parent, p.global_position + Vector2(0, -24), "BẤT KHUẤT!", Color(1.0, 0.92, 0.42), 9)
	SkillVfxPlayer.spawn(ex.vfx_parent, skill.vfx_sheet_id, p.global_position, Color(1.0, 0.94, 0.55), 0.65, 0.0, true, 1.5)
	ex.trigger_impact_hitstop(skill, is_awk, res)
	EventBus.skill_impact_applied.emit(skill.id, p.global_position, 0)


static func _divine_judgment(ex: SkillExecutor, skill: SkillData, mult: float, is_awk: bool, res: StringName) -> void:
	var target_pos: Vector2 = ex.find_target_pos(skill)
	var delay: float = maxf(0.08, skill.windup_sec + skill.impact_delay_sec)
	ex.spawn_telegraph(target_pos, skill.aoe_radius, skill.accent_color, delay)
	ex.schedule_impact(delay, func():
		if not ex.can_apply_impact(): return
		BoxVfx.spawn_ring(ex.vfx_parent, target_pos, skill.aoe_radius, skill.accent_color, 0.34)
		SkillVfxPlayer.spawn_timed(ex.vfx_parent, skill.vfx_sheet_id, target_pos, Color(1.0, 0.92, 0.42), 0.72, 0.56, 0.0, true, 12)
		SkillVfxPlayer.spawn_timed(ex.vfx_parent, "impacts__crit-hit", target_pos, Color(1.0, 0.96, 0.7), 0.56, 0.42, 0.0, true, 13)
		ex.player.heal(ex.player.max_hp * 0.1)
		var hits: int = 0
		for e in SkillExecutorHelpers.alive_enemies(ex.get_tree()):
			if e.global_position.distance_to(target_pos) <= skill.aoe_radius:
				e.break_shield(); e.status.apply_stun(1.6); e.take_damage(skill.base_power * mult, true, false)
				hits += 1
		ex.trigger_impact_hitstop(skill, is_awk, res)
		EventBus.skill_impact_applied.emit(skill.id, target_pos, hits)
	)
