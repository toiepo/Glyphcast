class_name SkillExecSwordmaster
extends RefCounted

const _Stats := preload("res://scripts/entities/player_stats_helper.gd")


static func execute(ex: SkillExecutor, skill: SkillData, mult: float, is_awk: bool, res: StringName) -> bool:
	match skill.id:
		&"crescent_parry": _crescent_parry(ex, skill, mult, is_awk, res); return true
		&"tempest_iaido": _tempest_iaido(ex, skill, mult, is_awk, res); return true
		&"whirlwind_blade": _whirlwind_blade(ex, skill, mult, is_awk, res); return true
		&"heaven_cleave": _heaven_cleave(ex, skill, mult, is_awk, res); return true
		&"phantom_nine_slashes": _phantom_nine(ex, skill, mult, is_awk, res); return true
		_: return false


static func _bleed_dps() -> float:
	return 6.0 + float(_Stats.get_sig_level(&"sword_master")) * 1.5


static func _crescent_parry(ex: SkillExecutor, skill: SkillData, mult: float, is_awk: bool, res: StringName) -> void:
	var p: PlayerEntity = ex.player
	p.activate_parry_window(0.65, skill.aoe_radius, 25.0)
	var delay: float = maxf(0.08, skill.windup_sec + skill.impact_delay_sec)
	ex.spawn_telegraph(p.global_position, skill.aoe_radius, skill.accent_color, delay)
	ex.schedule_impact(delay, func():
		if not ex.can_apply_impact(): return
		var pos: Vector2 = p.global_position
		var facing: Vector2 = p.get_last_facing()
		BoxVfx.spawn_ring(ex.vfx_parent, pos + facing * 12.0, skill.aoe_radius * 0.8, skill.accent_color, 0.24)
		SkillVfxPlayer.spawn(ex.vfx_parent, skill.vfx_sheet_id, pos + facing * 18.0, skill.accent_color, 0.55, facing.angle(), true, 1.7)
		var bd: float = _bleed_dps()
		var hits: int = 0
		for e in SkillExecutorHelpers.alive_enemies(ex.get_tree()):
			if e.global_position.distance_to(pos) <= skill.aoe_radius:
				e.take_damage(skill.base_power * mult, true, false)
				e.status.apply_bleed(3.0, bd)
				hits += 1
		ex.trigger_impact_hitstop(skill, is_awk, res)
		EventBus.skill_impact_applied.emit(skill.id, pos, hits)
	)


static func _tempest_iaido(ex: SkillExecutor, skill: SkillData, mult: float, is_awk: bool, res: StringName) -> void:
	var target_pos: Vector2 = ex.find_target_pos(skill)
	var dir: Vector2 = (target_pos - ex.player.global_position).normalized()
	if dir.length() < 0.1: dir = ex.player.get_last_facing()
	var delay: float = maxf(0.08, skill.windup_sec + skill.impact_delay_sec)
	BoxVfx.spawn_bolt(ex.vfx_parent, ex.player.global_position, ex.player.global_position + dir * 48.0, skill.accent_color, delay)
	ex.schedule_impact(delay, func():
		if not ex.can_apply_impact(): return
		var p: PlayerEntity = ex.player
		var origin: Vector2 = p.global_position
		var end_pos: Vector2 = SkillExecutorHelpers.raycast_beam_end(ex.controller, origin, origin + dir * skill.aoe_radius, ex.vfx_parent, skill.accent_color)
		var dash_dist: float = minf(96.0, origin.distance_to(end_pos))
		p.global_position = SkillExecutorHelpers.resolve_dash_dest(ex.controller, origin + dir * dash_dist, p)
		p.grant_dash_invuln(0.25)
		BoxVfx.spawn_bolt(ex.vfx_parent, origin, end_pos, skill.accent_color, 0.24)
		SkillVfxPlayer.spawn_timed(ex.vfx_parent, skill.vfx_sheet_id, origin.lerp(end_pos, 0.5), skill.accent_color, 0.65, 0.38, dir.angle(), true, 12)
		var bd: float = _bleed_dps()
		var hits: int = 0
		for e in SkillExecutorHelpers.alive_enemies(ex.get_tree()):
			if SkillExecutorHelpers.dist_point_to_segment(e.global_position, origin, end_pos) <= e.get_hit_radius() + 18.0:
				e.break_shield(); e.status.apply_bleed(3.0, bd); e.take_damage(skill.base_power * mult, true, false)
				hits += 1
		ex.trigger_impact_hitstop(skill, is_awk, res)
		EventBus.skill_impact_applied.emit(skill.id, p.global_position, hits)
	)


static func _whirlwind_blade(ex: SkillExecutor, skill: SkillData, mult: float, is_awk: bool, res: StringName) -> void:
	var delay: float = maxf(0.08, skill.windup_sec + skill.impact_delay_sec)
	ex.spawn_telegraph(ex.player.global_position, skill.aoe_radius, skill.accent_color, delay)
	ex.schedule_impact(delay, func():
		if not ex.can_apply_impact(): return
		var pos: Vector2 = ex.player.global_position
		BoxVfx.spawn_ring(ex.vfx_parent, pos, skill.aoe_radius, skill.accent_color, 0.3)
		SkillVfxPlayer.spawn_timed(ex.vfx_parent, skill.vfx_sheet_id, pos, skill.accent_color, 0.72, 0.44, 0.0, true, 12)
		var bd: float = _bleed_dps()
		var hits: int = 0
		for e in SkillExecutorHelpers.alive_enemies(ex.get_tree()):
			var d: float = e.global_position.distance_to(pos)
			if d <= skill.aoe_radius:
				e.take_damage(skill.base_power * mult, true, false)
				e.status.apply_bleed(3.5, bd)
				e.apply_knockback(((e.global_position - pos).normalized() if d > 0.1 else Vector2.UP) * 140.0)
				hits += 1
		ex.trigger_impact_hitstop(skill, is_awk, res)
		EventBus.skill_impact_applied.emit(skill.id, pos, hits)
	)


static func _heaven_cleave(ex: SkillExecutor, skill: SkillData, mult: float, is_awk: bool, res: StringName) -> void:
	var target_pos: Vector2 = ex.find_target_pos(skill)
	var dir: Vector2 = (target_pos - ex.player.global_position).normalized()
	if dir.length() < 0.1: dir = ex.player.get_last_facing()
	var delay: float = maxf(0.08, skill.windup_sec + skill.impact_delay_sec)
	BoxVfx.spawn_bolt(ex.vfx_parent, ex.player.global_position, ex.player.global_position + dir * 56.0, Color(1.0, 0.88, 0.38), delay)
	ex.schedule_impact(delay, func():
		if not ex.can_apply_impact(): return
		var origin: Vector2 = ex.player.global_position
		var end_pos: Vector2 = SkillExecutorHelpers.raycast_beam_end(ex.controller, origin, origin + dir * skill.aoe_radius, ex.vfx_parent, skill.accent_color)
		BoxVfx.spawn_bolt(ex.vfx_parent, origin, end_pos, Color(1.0, 0.85, 0.36), 0.28)
		SkillVfxPlayer.spawn_timed(ex.vfx_parent, skill.vfx_sheet_id, origin.lerp(end_pos, 0.4), Color(1.0, 0.85, 0.36), 0.72, 0.46, dir.angle(), true, 12)
		var bd: float = _bleed_dps()
		var hits: int = 0
		for e in SkillExecutorHelpers.alive_enemies(ex.get_tree()):
			if SkillExecutorHelpers.dist_point_to_segment(e.global_position, origin, end_pos) <= e.get_hit_radius() + 20.0:
				var d_mult: float = 1.5 if e.status.is_bleeding() else 1.0
				e.take_damage(skill.base_power * mult * d_mult, true, false)
				e.status.apply_bleed(4.0, bd)
				hits += 1
		ex.trigger_impact_hitstop(skill, is_awk, res)
		EventBus.skill_impact_applied.emit(skill.id, end_pos, hits)
	)


static func _phantom_nine(ex: SkillExecutor, skill: SkillData, mult: float, is_awk: bool, res: StringName) -> void:
	ex.player.grant_dash_invuln(0.45)
	ex.spawn_telegraph(ex.player.global_position, skill.aoe_radius, skill.accent_color, 0.12)
	var total_hits := {"count": 0}
	var bd: float = _bleed_dps()
	for wave in range(3):
		ex.schedule_impact(0.12 + float(wave) * 0.12, func():
			if not ex.can_apply_impact(): return
			var pos: Vector2 = ex.player.global_position
			BoxVfx.spawn_ring(ex.vfx_parent, pos, skill.aoe_radius * (0.85 + float(wave) * 0.08), skill.accent_color, 0.2)
			SkillVfxPlayer.spawn_timed(ex.vfx_parent, skill.vfx_sheet_id, pos, skill.accent_color, 0.68, 0.32, float(wave) * 0.7, true, 12)
			for e in SkillExecutorHelpers.alive_enemies(ex.get_tree()):
				if e.global_position.distance_to(pos) <= skill.aoe_radius:
					e.take_damage(skill.base_power * mult, true, false)
					e.status.apply_bleed(4.5, bd)
					total_hits["count"] = int(total_hits["count"]) + 1
			if wave == 2:
				ex.trigger_impact_hitstop(skill, is_awk, res)
				EventBus.skill_impact_applied.emit(skill.id, pos, int(total_hits["count"]))
		)
