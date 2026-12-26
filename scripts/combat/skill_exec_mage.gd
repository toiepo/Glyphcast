class_name SkillExecMage
extends RefCounted

const _Stats := preload("res://scripts/entities/player_stats_helper.gd")

static func execute(ex: SkillExecutor, skill: SkillData, mult: float, is_awk: bool, res: StringName) -> bool:
	match skill.id:
		&"arcane_ward": _arcane_ward(ex, skill, is_awk, res); return true
		&"cinder_meteor": _cinder(ex, skill, mult, is_awk, res); return true
		&"arc_tempest": _arc(ex, skill, mult, is_awk, res); return true
		&"rune_shatter": _rune_shatter(ex, skill, mult, is_awk, res); return true
		&"arcane_cataclysm": _cataclysm(ex, skill, mult, is_awk, res); return true
		_: return false

static func _arcane_ward(ex: SkillExecutor, skill: SkillData, is_awk: bool, res: StringName) -> void:
	var p: PlayerEntity = ex.player
	p.activate_parry_window(skill.active_sec, skill.aoe_radius, 25.0)
	GameState.trigger_overcharge()
	GameState.overcharge_timer += float(_Stats.get_sig_level(&"runebreaker")) * 0.4
	BoxVfx.spawn_ring(ex.vfx_parent, p.global_position, skill.aoe_radius, skill.accent_color, 0.3)
	SkillVfxPlayer.spawn(ex.vfx_parent, skill.vfx_sheet_id, p.global_position, Color(0.42, 0.96, 0.92), 0.42, 0.0, true, 1.8)
	ex.trigger_impact_hitstop(skill, is_awk, res); EventBus.skill_impact_applied.emit(skill.id, p.global_position, 0)

static func _cinder(ex: SkillExecutor, skill: SkillData, mult: float, is_awk: bool, res: StringName) -> void:
	var overcharged: bool = GameState.consume_overcharge()
	var radius: float = skill.aoe_radius * float(GameState.perk_mods.get("cinder_radius_mult", 1.0)) * (1.3 if overcharged else 1.0)
	var dmg: float = skill.base_power * mult * (1.2 if overcharged else 1.0)
	var center: Vector2 = ex.find_target_pos(skill)
	var windup: float = maxf(0.06, skill.windup_sec)
	var delay: float = maxf(0.08, windup + skill.impact_delay_sec)
	ex.spawn_telegraph(center, radius, skill.accent_color, delay)
	BoxVfx.spawn_bolt(ex.vfx_parent, center + Vector2(-18.0, -54.0), center, skill.accent_color.lightened(0.25), delay)
	ex.schedule_impact(windup, func():
		if not ex.can_apply_impact(): return
		SkillVfxPlayer.spawn_timed(ex.vfx_parent, skill.vfx_sheet_id, center, Color(1.0, 0.85, 0.65), 0.58 if not overcharged else 0.74, maxf(0.45, skill.active_sec + 0.25), 0.0, false, 12)
		SkillVfxPlayer.spawn_timed(ex.vfx_parent, skill.vfx_sheet_id, center, Color.WHITE, 0.56 if not overcharged else 0.72, maxf(0.45, skill.active_sec + 0.25), 0.0, true, 13)
	)
	ex.schedule_impact(delay, func():
		if not ex.can_apply_impact(): return
		BoxVfx.spawn_ring(ex.vfx_parent, center, radius, skill.accent_color, 0.28)
		if overcharged:
			BoxVfx.spawn_text(ex.vfx_parent, center + Vector2(0, -20), "OVERCHARGE!", Color(1.0, 0.78, 0.2), 9)
			EventBus.reaction_triggered.emit(&"overcharge", center)
		var hits: int = 0
		for e in SkillExecutorHelpers.alive_enemies(ex.get_tree()):
			if e.global_position.distance_to(center) <= radius:
				e.take_damage(dmg, true, false); e.status.apply_burn(3.0, 8.0); hits += 1
		ex.trigger_impact_hitstop(skill, is_awk, res); EventBus.skill_impact_applied.emit(skill.id, center, hits)
	)

static func _arc(ex: SkillExecutor, skill: SkillData, mult: float, is_awk: bool, res: StringName) -> void:
	var pool: Array[EnemyBase] = SkillExecutorHelpers.alive_enemies(ex.get_tree())
	if pool.is_empty(): return
	var first: EnemyBase = SkillExecutorHelpers.pick_arc_first(pool)
	var overloaded: bool = first.status.is_burning()
	var jumps: int = 7 if overloaded else 5; var dmg: float = skill.base_power * mult * (1.25 if overloaded else 1.0)
	var base_delay: float = maxf(0.08, skill.windup_sec + skill.impact_delay_sec)
	ex.spawn_telegraph(first.global_position, 18.0, skill.accent_color, base_delay)
	var hit_list: Array[EnemyBase] = []
	var state := {"cur": first, "prev_pos": ex.player.global_position, "count": 0, "done": false}
	for i in range(jumps):
		ex.schedule_impact(base_delay + float(i) * 0.05, func():
			if bool(state["done"]) or not ex.can_apply_impact(): return
			var cur := state["cur"] as EnemyBase
			if cur == null or not is_instance_valid(cur) or cur.is_dead:
				cur = SkillExecutorHelpers.nearest_unhit(state["prev_pos"] as Vector2, SkillExecutorHelpers.alive_enemies(ex.get_tree()), hit_list)
			var is_last: bool = (i == jumps - 1) or cur == null
			if cur != null and is_instance_valid(cur) and not cur.is_dead:
				hit_list.append(cur); var prev_p: Vector2 = state["prev_pos"] as Vector2
				BoxVfx.spawn_bolt(ex.vfx_parent, prev_p, cur.global_position, skill.accent_color, 0.24)
				if i == 0:
					SkillVfxPlayer.spawn(ex.vfx_parent, skill.vfx_sheet_id, cur.global_position, Color(0.65, 0.9, 1.0), 0.45, (cur.global_position - prev_p).angle(), true, 1.8)
					if overloaded:
						BoxVfx.spawn_text(ex.vfx_parent, cur.global_position + Vector2(0, -22), "OVERLOAD!", Color(0.5, 0.78, 1.0), 9)
						EventBus.reaction_triggered.emit(&"overload", cur.global_position)
				cur.take_damage(dmg * maxf(0.6, 1.0 - float(i) * 0.1), true, false); cur.status.apply_stun(0.45)
				if overloaded: cur.interrupt_action()
				state["count"] = int(state["count"]) + 1; state["prev_pos"] = cur.global_position
				var nxt := SkillExecutorHelpers.nearest_unhit(cur.global_position, SkillExecutorHelpers.alive_enemies(ex.get_tree()), hit_list)
				state["cur"] = nxt; if nxt == null: is_last = true
			if is_last:
				state["done"] = true; state["cur"] = null; hit_list.clear()
				ex.trigger_impact_hitstop(skill, is_awk, res)
				EventBus.skill_impact_applied.emit(skill.id, state["prev_pos"] as Vector2, int(state["count"]))
		)

static func _rune_shatter(ex: SkillExecutor, skill: SkillData, mult: float, is_awk: bool, res: StringName) -> void:
	var target_pos: Vector2 = ex.find_target_pos(skill)
	var dir: Vector2 = (target_pos - ex.player.global_position).normalized()
	if dir.length() < 0.1: dir = ex.player.get_last_facing()
	var delay: float = maxf(0.08, skill.windup_sec + skill.impact_delay_sec)
	BoxVfx.spawn_bolt(ex.vfx_parent, ex.player.global_position, ex.player.global_position + dir * 36.0, Color(0.45, 0.96, 0.9, 0.55), delay)
	ex.schedule_impact(delay, func():
		if not ex.can_apply_impact(): return
		var origin: Vector2 = ex.player.global_position
		var end_pos: Vector2 = SkillExecutorHelpers.raycast_beam_end(ex.controller, origin, origin + dir * skill.aoe_radius, ex.vfx_parent, skill.accent_color)
		BoxVfx.spawn_bolt(ex.vfx_parent, origin, end_pos, Color(0.45, 0.96, 0.9), 0.26)
		BoxVfx.spawn_bolt(ex.vfx_parent, origin, end_pos, Color(1.0, 0.85, 0.35), 0.2)
		SkillVfxPlayer.spawn(ex.vfx_parent, skill.vfx_sheet_id, origin.lerp(end_pos, 0.45), Color(0.6, 0.98, 0.95), 0.58, dir.angle(), true, 1.7)
		var hits: int = 0
		for e in SkillExecutorHelpers.alive_enemies(ex.get_tree()):
			if SkillExecutorHelpers.dist_point_to_segment(e.global_position, origin, end_pos) <= e.get_hit_radius() + 16.0:
				var had_shield: bool = e.has_active_shield()
				e.break_shield(); e.status.apply_exposed(4.0); e.take_damage(skill.base_power * mult, true, false); hits += 1
				if had_shield:
					SkillVfxPlayer.spawn(ex.vfx_parent, "impacts__crit-hit", e.global_position, Color(1.0, 0.88, 0.38), 0.42, 0.0, true, 1.6)
					BoxVfx.spawn_text(ex.vfx_parent, e.global_position + Vector2(0, -18), "PHÁ ẤN!", Color(1.0, 0.88, 0.38), 8)
		ex.trigger_impact_hitstop(skill, is_awk, res); EventBus.skill_impact_applied.emit(skill.id, end_pos, hits)
	)

static func _cataclysm(ex: SkillExecutor, skill: SkillData, mult: float, is_awk: bool, res: StringName) -> void:
	var center: Vector2 = ex.find_target_pos(skill)
	var delay: float = maxf(0.08, skill.windup_sec + skill.impact_delay_sec)
	ex.spawn_telegraph(center, skill.aoe_radius, skill.accent_color, delay)
	ex.schedule_impact(delay, func():
		if not ex.can_apply_impact(): return
		BoxVfx.spawn_ring(ex.vfx_parent, center, skill.aoe_radius, skill.accent_color, 0.34)
		SkillVfxPlayer.spawn_timed(ex.vfx_parent, skill.vfx_sheet_id, center, Color(0.55, 0.96, 1.0), 0.72, 0.55, 0.0, true, 12)
		SkillVfxPlayer.spawn_timed(ex.vfx_parent, "fire__meteor", center, Color(0.65, 0.92, 1.0), 0.64, 0.55, 0.0, true, 13)
		var hits: int = 0
		for e in SkillExecutorHelpers.alive_enemies(ex.get_tree()):
			if e.global_position.distance_to(center) <= skill.aoe_radius:
				e.status.apply_burn(3.5, 10.0); e.status.apply_exposed(4.5); e.take_damage(skill.base_power * mult, true, false); hits += 1
		ex.trigger_impact_hitstop(skill, is_awk, res); EventBus.skill_impact_applied.emit(skill.id, center, hits)
	)
