class_name SkillExecutor
extends Node

var player: PlayerEntity = null
var vfx_parent: Node2D = null
var hitstop: HitstopController = null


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
		SkillData.TargetMode.NEAREST_FROZEN_OR_SHIELD:
			return SkillExecutorHelpers.find_priority_breaker(player.global_position, enemies)
		SkillData.TargetMode.BACKLINE_OR_BURN:
			return SkillExecutorHelpers.pick_arc_first(enemies).global_position
		SkillData.TargetMode.LINE_PIERCE:
			return SkillExecutorHelpers.find_priority_breaker(player.global_position, enemies)
		SkillData.TargetMode.DASH_DIR:
			return player.global_position + player.get_last_facing() * 92.0
		_:
			return player.global_position


func execute_skill(skill: SkillData, result: StringName) -> void:
	if player == null:
		return
	player.play_attack_anim()
	var mult: float = (
		GameState.get_skill_power_mult()
		* float(GameState.perk_mods.get("skill_dmg_mult", 1.0))
		* (1.0 + float(GameState.get_skill_level(skill.id) - 1) * 0.15)
	)
	var is_awakened: bool = false
	if GameState.consume_awakened():
		is_awakened = true
		mult *= 1.35
		BoxVfx.spawn_text(vfx_parent, player.global_position + Vector2(0, -28), "AWAKENED!", Color(1.0, 0.92, 0.35), 9)
		# Runebreaker passive: Tro Tàn Dư Âm (+15 MP khi kích hoạt AWAKENED)
		if GameState.get_selected_hero().id == &"runebreaker":
			player.add_mana(15.0)
			BoxVfx.spawn_text(vfx_parent, player.global_position + Vector2(0, -38), "+15 MP", Color(0.42, 0.96, 0.9), 8)
	else:
		GameState.add_glyph_charge(1)

	match skill.id:
		# Runebreaker (4 pure magic skills — NO hammer)
		&"arcane_ward":
			_exec_arcane_ward(skill)
		&"cinder_meteor":
			_exec_cinder(skill, mult)
		&"arc_tempest":
			_exec_arc(skill, mult)
		&"rune_shatter":
			_exec_rune_shatter(skill, mult)
		# Iron Paladin (4 knight & holy skills)
		&"aegis_bash":
			_exec_aegis_bash(skill, mult)
		&"titan_breaker":
			_exec_breaker(skill, mult)
		&"consecrated_slam":
			_exec_consecrated_slam(skill, mult)
		&"oath_of_valor":
			_exec_oath_of_valor(skill)
		# Frost Stalker (4 frost assassin skills)
		&"frost_nova":
			_exec_frost(skill, mult)
		&"glacial_shuriken":
			_exec_glacial_shuriken(skill, mult)
		&"shadow_blink":
			_exec_shadow_blink(skill, mult)
		&"blizzard_flurry":
			_exec_blizzard_flurry(skill, mult)

	var freeze_sec: float = skill.hitstop_sec * (1.35 if is_awakened else (1.15 if result == &"perfect" else 1.0))
	var shake: float = skill.shake_px * (1.35 if is_awakened else (1.15 if result == &"perfect" else 1.0))
	if hitstop != null:
		hitstop.trigger(freeze_sec, shake, true)


# --- RUNEBREAKER ---
func _exec_arcane_ward(skill: SkillData) -> void:
	player.activate_parry_window(skill.active_sec, skill.aoe_radius, 25.0)
	GameState.trigger_overcharge()
	BoxVfx.spawn_ring(vfx_parent, player.global_position, skill.aoe_radius, skill.accent_color, 0.3)
	SkillVfxPlayer.spawn(vfx_parent, skill.vfx_sheet_id, player.global_position, Color(0.42, 0.96, 0.92), 0.42, 0.0, true, 1.8)


func _exec_cinder(skill: SkillData, mult: float) -> void:
	var overcharged: bool = GameState.consume_overcharge()
	var radius: float = skill.aoe_radius * float(GameState.perk_mods.get("cinder_radius_mult", 1.0)) * (1.3 if overcharged else 1.0)
	var dmg: float = skill.base_power * mult * (1.2 if overcharged else 1.0)
	var center: Vector2 = find_target_pos(skill)
	BoxVfx.spawn_ring(vfx_parent, center, radius, skill.accent_color, 0.32)
	SkillVfxPlayer.spawn(vfx_parent, skill.vfx_sheet_id, center, Color.WHITE, 0.55 if not overcharged else 0.72, 0.0, true, 2.0)
	if overcharged:
		BoxVfx.spawn_text(vfx_parent, center + Vector2(0, -20), "OVERCHARGE!", Color(1.0, 0.78, 0.2), 9)
		EventBus.reaction_triggered.emit(&"overcharge", center)
	for e in SkillExecutorHelpers.alive_enemies(get_tree()):
		if e.global_position.distance_to(center) <= radius:
			e.take_damage(dmg, true, false)
			e.status.apply_burn(3.0, 8.0)


func _exec_arc(skill: SkillData, mult: float) -> void:
	var pool: Array[EnemyBase] = SkillExecutorHelpers.alive_enemies(get_tree())
	if pool.is_empty():
		return
	var first: EnemyBase = SkillExecutorHelpers.pick_arc_first(pool)
	var overloaded: bool = first.status.is_burning()
	var jumps: int = 7 if overloaded else 5
	var dmg: float = skill.base_power * mult * (1.25 if overloaded else 1.0)
	if overloaded:
		BoxVfx.spawn_text(vfx_parent, first.global_position + Vector2(0, -22), "OVERLOAD!", Color(0.5, 0.78, 1.0), 9)
		EventBus.reaction_triggered.emit(&"overload", first.global_position)
	var hit_list: Array[EnemyBase] = []
	var prev_pos: Vector2 = player.global_position
	var cur: EnemyBase = first
	for i in range(jumps):
		if cur == null or not is_instance_valid(cur) or cur.is_dead:
			break
		hit_list.append(cur)
		BoxVfx.spawn_bolt(vfx_parent, prev_pos, cur.global_position, skill.accent_color, 0.24)
		if i == 0:
			SkillVfxPlayer.spawn(vfx_parent, skill.vfx_sheet_id, cur.global_position, Color(0.65, 0.9, 1.0), 0.45, (cur.global_position - prev_pos).angle(), true, 1.8)
		var falloff: float = maxf(0.6, 1.0 - float(i) * 0.1)
		cur.take_damage(dmg * falloff, true, false)
		cur.status.apply_stun(0.45)
		if overloaded:
			cur.interrupt_action()
		prev_pos = cur.global_position
		cur = SkillExecutorHelpers.nearest_unhit(prev_pos, pool, hit_list)


func _exec_rune_shatter(skill: SkillData, mult: float) -> void:
	var target_pos: Vector2 = find_target_pos(skill)
	var dir: Vector2 = (target_pos - player.global_position).normalized()
	if dir.length() < 0.1:
		dir = player.get_last_facing()
	var end_pos: Vector2 = player.global_position + dir * skill.aoe_radius
	var dmg: float = skill.base_power * mult
	BoxVfx.spawn_bolt(vfx_parent, player.global_position, end_pos, Color(0.45, 0.96, 0.9), 0.26)
	BoxVfx.spawn_bolt(vfx_parent, player.global_position, end_pos, Color(1.0, 0.85, 0.35), 0.2)
	SkillVfxPlayer.spawn(vfx_parent, skill.vfx_sheet_id, player.global_position + dir * 72.0, Color(0.6, 0.98, 0.95), 0.58, dir.angle(), true, 1.7)
	for e in SkillExecutorHelpers.alive_enemies(get_tree()):
		var e_rad: float = e.data.box_size.x * 0.5 if e.data != null else 10.0
		if SkillExecutorHelpers.dist_point_to_segment(e.global_position, player.global_position, end_pos) <= e_rad + 16.0:
			var had_shield: bool = e.has_active_shield()
			e.break_shield()
			e.status.apply_exposed(4.0)
			e.take_damage(dmg, true, false)
			if had_shield:
				SkillVfxPlayer.spawn(vfx_parent, "impacts__crit-hit", e.global_position, Color(1.0, 0.88, 0.38), 0.42, 0.0, true, 1.6)
				BoxVfx.spawn_text(vfx_parent, e.global_position + Vector2(0, -18), "PHÁ ẤN!", Color(1.0, 0.88, 0.38), 8)


# --- IRON PALADIN ---
func _exec_aegis_bash(skill: SkillData, mult: float) -> void:
	var dir: Vector2 = player.get_last_facing()
	var enemies := SkillExecutorHelpers.alive_enemies(get_tree())
	if not enemies.is_empty():
		var nearest: EnemyBase = enemies[0]
		for e in enemies:
			if e.global_position.distance_to(player.global_position) < nearest.global_position.distance_to(player.global_position):
				nearest = e
		dir = (nearest.global_position - player.global_position).normalized()
	player.global_position += dir * 28.0
	player.global_position.x = clampf(player.global_position.x, player.arena_bounds.position.x + 8.0, player.arena_bounds.end.x - 8.0)
	player.global_position.y = clampf(player.global_position.y, player.arena_bounds.position.y + 8.0, player.arena_bounds.end.y - 8.0)
	player.activate_parry_window(0.7, 36.0, 20.0)
	BoxVfx.spawn_ring(vfx_parent, player.global_position, skill.aoe_radius * 0.72, skill.accent_color, 0.25)
	SkillVfxPlayer.spawn(vfx_parent, skill.vfx_sheet_id, player.global_position, Color(0.55, 0.78, 1.0), 0.55, 0.0, true, 1.8)
	for e in enemies:
		var d: float = e.global_position.distance_to(player.global_position)
		if d <= skill.aoe_radius:
			e.take_damage(skill.base_power * mult, true, false)
			e.status.apply_stun(1.8)
			var push_dir: Vector2 = (e.global_position - player.global_position).normalized() if d > 0.1 else dir
			e.apply_knockback(push_dir * 140.0)


func _exec_breaker(skill: SkillData, mult: float) -> void:
	var center: Vector2 = find_target_pos(skill)
	var dmg: float = skill.base_power * mult
	BoxVfx.spawn_ring(vfx_parent, center, skill.aoe_radius, skill.accent_color, 0.26)
	SkillVfxPlayer.spawn(vfx_parent, skill.vfx_sheet_id, center, Color(1.0, 0.85, 0.45), 0.55, 0.0, true, 1.6)
	var shatter_mult: float = float(GameState.perk_mods.get("shatter_mult", 1.0))
	for e in SkillExecutorHelpers.alive_enemies(get_tree()):
		if e.global_position.distance_to(center) <= skill.aoe_radius:
			var was_frozen: bool = e.status.is_frozen()
			e.break_shield()
			e.status.apply_exposed(4.5)
			e.take_damage(dmg, true, false)
			if was_frozen and not e.is_dead:
				e.status.frozen_time = 0.0
				var pct: float = 0.04 if (e.data != null and e.data.is_boss) else 0.15
				_spawn_shatter_burst(e.global_position, e.max_hp * pct * shatter_mult)


func _exec_consecrated_slam(skill: SkillData, mult: float) -> void:
	var pos: Vector2 = player.global_position
	BoxVfx.spawn_ring(vfx_parent, pos, skill.aoe_radius, Color(1.0, 0.84, 0.28), 0.34)
	SkillVfxPlayer.spawn(vfx_parent, skill.vfx_sheet_id, pos, Color(1.0, 0.9, 0.42), 0.56, 0.0, true, 1.9)
	for e in SkillExecutorHelpers.alive_enemies(get_tree()):
		var dist: float = e.global_position.distance_to(pos)
		if dist <= skill.aoe_radius:
			e.take_damage(skill.base_power * mult, true, false)
			e.status.apply_burn(3.0, 6.0)
			var push_dir: Vector2 = (e.global_position - pos).normalized() if dist > 0.1 else Vector2.UP
			e.apply_knockback(push_dir * 165.0)


func _exec_oath_of_valor(skill: SkillData) -> void:
	player.heal(player.max_hp * 0.25)
	player.activate_oath_buff(4.0, 0.35)
	BoxVfx.spawn_ring(vfx_parent, player.global_position, skill.aoe_radius, Color(1.0, 0.94, 0.55), 0.34)
	BoxVfx.spawn_text(vfx_parent, player.global_position + Vector2(0, -24), "BẤT KHUẤT!", Color(1.0, 0.92, 0.42), 9)
	SkillVfxPlayer.spawn(vfx_parent, skill.vfx_sheet_id, player.global_position, Color(1.0, 0.94, 0.55), 0.65, 0.0, true, 1.5)


# --- FROST STALKER ---
func _exec_frost(skill: SkillData, mult: float) -> void:
	var pos: Vector2 = player.global_position
	var radius: float = skill.aoe_radius * float(GameState.perk_mods.get("frost_radius_mult", 1.0))
	BoxVfx.spawn_ring(vfx_parent, pos, radius, skill.accent_color, 0.32)
	SkillVfxPlayer.spawn(vfx_parent, skill.vfx_sheet_id, pos, Color(0.68, 0.92, 1.0), 0.54, 0.0, true, 1.9)
	player.trigger_frost_haste(3.0)
	for e in SkillExecutorHelpers.alive_enemies(get_tree()):
		var dist: float = e.global_position.distance_to(pos)
		if dist <= radius:
			e.take_damage(skill.base_power * mult, true, false)
			e.status.apply_frozen(2.2)
			var push_dir: Vector2 = (e.global_position - pos).normalized() if dist > 0.1 else Vector2.UP
			e.apply_knockback(push_dir * 160.0)


func _exec_glacial_shuriken(skill: SkillData, mult: float) -> void:
	var target_pos: Vector2 = find_target_pos(skill)
	var base_dir: Vector2 = (target_pos - player.global_position).normalized()
	if base_dir.length() < 0.1:
		base_dir = player.get_last_facing()
	var dmg: float = skill.base_power * mult
	var shatter_mult: float = float(GameState.perk_mods.get("shatter_mult", 1.0))
	SkillVfxPlayer.spawn(vfx_parent, skill.vfx_sheet_id, player.global_position + base_dir * 18.0, Color(0.65, 0.94, 1.0), 0.4, base_dir.angle(), true, 1.8)
	var proj_parent: Node2D = player.projectiles_parent if player.projectiles_parent != null else vfx_parent
	for deg in [-15.0, 0.0, 15.0]:
		SkillExecutorHelpers.spawn_piercing_shuriken(proj_parent, vfx_parent, player.global_position, base_dir.rotated(deg_to_rad(deg)), dmg, shatter_mult)


func _exec_shadow_blink(skill: SkillData, mult: float) -> void:
	var origin: Vector2 = player.global_position
	var dir: Vector2 = player.get_last_facing()
	SkillVfxPlayer.spawn(vfx_parent, skill.vfx_sheet_id, origin, Color(0.68, 0.85, 1.0), 0.52, 0.0, true, 1.8)
	player.global_position = origin + dir * 92.0
	player.global_position.x = clampf(player.global_position.x, player.arena_bounds.position.x + 8.0, player.arena_bounds.end.x - 8.0)
	player.global_position.y = clampf(player.global_position.y, player.arena_bounds.position.y + 8.0, player.arena_bounds.end.y - 8.0)
	player.grant_dash_invuln(0.35)
	player.trigger_frost_haste(3.0)
	BoxVfx.spawn_bolt(vfx_parent, origin, player.global_position, Color(0.55, 0.78, 1.0), 0.2)
	SkillExecutorHelpers.spawn_ice_decoy(vfx_parent, origin, skill.aoe_radius, skill.base_power * mult, 1.2)


func _exec_blizzard_flurry(skill: SkillData, mult: float) -> void:
	var pos: Vector2 = player.global_position
	BoxVfx.spawn_ring(vfx_parent, pos, skill.aoe_radius, Color(0.62, 0.94, 1.0), 0.36)
	SkillVfxPlayer.spawn(vfx_parent, skill.vfx_sheet_id, pos, Color(0.72, 0.96, 1.0), 0.85, 0.0, true, 1.6)
	SkillVfxPlayer.spawn(vfx_parent, "melee__dagger-flurry", pos, Color(0.85, 0.98, 1.0), 0.65, 0.0, true, 1.6)
	var frozen_hits: int = 0
	for e in SkillExecutorHelpers.alive_enemies(get_tree()):
		if e.global_position.distance_to(pos) <= skill.aoe_radius:
			if e.status.is_frozen():
				frozen_hits += 1
			e.take_damage(skill.base_power * mult, true, false)
	if frozen_hits > 0:
		var heal_pct: float = minf(0.28, float(frozen_hits) * 0.04)
		player.heal(player.max_hp * heal_pct)
		BoxVfx.spawn_text(vfx_parent, pos + Vector2(0, -24), "HỒI %d%%!" % int(round(heal_pct * 100.0)), Color(0.45, 1.0, 0.72), 8)


func _spawn_shatter_burst(pos: Vector2, dmg: float) -> void:
	BoxVfx.spawn_ring(vfx_parent, pos, 44.0, Color(0.55, 0.92, 1.0), 0.3)
	BoxVfx.spawn_text(vfx_parent, pos + Vector2(0, -22), "SHATTER!", Color(0.55, 0.95, 1.0), 9)
	SkillVfxPlayer.spawn(vfx_parent, "impacts__crit-hit", pos, Color(0.65, 0.96, 1.0), 0.48, 0.0, true, 1.7)
	EventBus.reaction_triggered.emit(&"shatter", pos)
	for other in SkillExecutorHelpers.alive_enemies(get_tree()):
		if other.global_position.distance_to(pos) <= 44.0:
			other.break_shield()
			other.take_damage(dmg, true, false)
