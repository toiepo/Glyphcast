class_name PlayerAttackHelper
extends RefCounted

const _Stats := preload("res://scripts/entities/player_stats_helper.gd")


static func is_melee_hero(hero_id: StringName) -> bool:
	return hero_id == &"iron_paladin" or hero_id == &"sword_master" or hero_id == &"frost_stalker"


static func get_auto_range(hero_id: StringName) -> float:
	match hero_id:
		&"iron_paladin": return 54.0
		&"sword_master": return 62.0
		&"frost_stalker": return 48.0
		&"sylvan_ranger": return 195.0
		_: return 165.0


static func find_nearest_enemy(origin: Vector2, tree: SceneTree, max_range: float) -> EnemyBase:
	var best: EnemyBase = null; var best_dist: float = max_range
	for e in SkillExecutorHelpers.alive_enemies(tree):
		var d: float = origin.distance_to(e.global_position)
		if d <= best_dist: best_dist = d; best = e
	return best


static func fire_auto_attack(player: PlayerEntity, target: EnemyBase, combo_idx: int) -> void:
	if player == null or player.projectiles_parent == null: return
	var hero: HeroData = GameState.get_selected_hero()
	var dmg: float = _Stats.compute_auto_dmg(hero)
	var base_dir: Vector2 = (target.global_position - player.global_position).normalized() if (target != null and is_instance_valid(target) and not target.is_dead) else player.get_last_facing()
	var extra_chance: float = float(GameState.perk_mods.get("double_shot_chance", 0.0))
	var extra_shot: bool = (extra_chance > 0.0 and randf() < extra_chance)
	var obs: Node2D = SkillExecutorHelpers.get_obstacles(player.controller, player.get_tree())
	var hit_cb := Callable(player, "_on_auto_hit")

	match hero.id:
		&"iron_paladin":
			_perform_melee_cleave(player, base_dir, {"reach": 56.0, "half_ang": deg_to_rad(65.0), "lunge": 8.0, "dmg": dmg * 1.25, "kb": 55.0, "chill": 0.0, "col": Color(1.0, 0.84, 0.3), "hit_cb": hit_cb, "hits": 2 if extra_shot else 1, "x_slash": false})
		&"frost_stalker":
			_perform_melee_cleave(player, base_dir, {"reach": 50.0, "half_ang": deg_to_rad(55.0), "lunge": 10.0, "dmg": dmg * 0.72, "kb": 14.0, "chill": 0.38, "col": Color(0.54, 0.92, 1.0), "hit_cb": hit_cb, "hits": 3 if extra_shot else 2, "x_slash": true})
		&"sword_master":
			var sig_lv: int = _Stats.get_sig_level(&"sword_master")
			_perform_melee_cleave(player, base_dir, {"reach": 64.0, "half_ang": deg_to_rad(60.0), "lunge": 11.0, "dmg": dmg * 1.15, "kb": 24.0, "chill": 0.0, "col": Color(1.0, 0.44, 0.28), "hit_cb": hit_cb, "hits": 2 if extra_shot else 1, "x_slash": false})
			if combo_idx % 3 == 0:
				var w := SwordQiWave.new()
				w.global_position = player.global_position + base_dir * 8.0; w.dir = base_dir
				w.dmg = dmg * (1.35 + float(sig_lv) * 0.12); w.width_px = 16.0 + float(sig_lv) * 3.5
				w.bleed_dps = 6.0 + float(sig_lv) * 1.5; w.vfx_parent = player.vfx_parent; w.arena_obstacles = obs; w.on_hit_cb = hit_cb
				player.projectiles_parent.add_child(w)
				if player.vfx_parent != null: BoxVfx.spawn_text(player.vfx_parent, player.global_position + Vector2(0, -18), "KIẾM KHÍ!", Color(1.0, 0.72, 0.32), 7)
		&"sylvan_ranger":
			if player.vfx_parent != null and player.vfx_parent.get_child_count() < 24:
				BoxVfx.spawn_ring(player.vfx_parent, player.global_position + base_dir * 9.0, 8.0, hero.body_color, 0.12)
			var sig_lv: int = _Stats.get_sig_level(&"sylvan_ranger")
			var spd: float = 275.0 + float(sig_lv) * 15.0; var pdps: float = 3.0 + float(sig_lv) * 1.5
			var rng_bonus: float = 0.18 + float(sig_lv) * 0.05; var shots: int = 2 if extra_shot else 1
			for i in range(shots):
				SkillExecutorHelpers.spawn_gale_arrow(player.projectiles_parent, player.vfx_parent, obs, player.global_position, base_dir.rotated(0.0 if shots == 1 else (-0.1 if i == 0 else 0.1)), spd, dmg, 1, false, pdps, rng_bonus, hit_cb)
		_:
			if player.vfx_parent != null and player.vfx_parent.get_child_count() < 24:
				BoxVfx.spawn_ring(player.vfx_parent, player.global_position + base_dir * 9.0, 9.0, hero.body_color, 0.14)
			var shots: int = 2 if extra_shot else 1
			for i in range(shots):
				var p := Projectile.new()
				p.setup(player.global_position, base_dir.rotated(0.0 if shots == 1 else (-0.12 if i == 0 else 0.12)), 225.0, dmg, false, hero.body_color, player)
				p.homing_strength = 4.6; p.on_player_hit_callback = hit_cb
				player.projectiles_parent.add_child(p)


static func _perform_melee_cleave(player: PlayerEntity, dir: Vector2, spec: Dictionary) -> void:
	var reach: float = float(spec["reach"])
	var half_ang: float = float(spec["half_ang"])
	var lunge_px: float = float(spec["lunge"])
	var dmg: float = float(spec["dmg"])
	var knockback: float = float(spec["kb"])
	var chill_sec: float = float(spec["chill"])
	var slash_col: Color = spec["col"] as Color
	var hit_cb: Callable = spec["hit_cb"] as Callable
	var hits: int = int(spec["hits"])
	var is_x_slash: bool = bool(spec["x_slash"])

	var n_dir: Vector2 = dir.normalized() if dir.length_squared() > 0.001 else Vector2.RIGHT
	var stepped: Vector2 = SkillExecutorHelpers.resolve_dash_dest(player.controller, player.global_position + n_dir * lunge_px, player)
	player.global_position = stepped
	if player.vfx_parent != null:
		var arc := MeleeSlashArc.new()
		arc.global_position = player.global_position + n_dir * 6.0
		arc.dir = n_dir; arc.radius = reach * 0.78; arc.half_angle = half_ang
		arc.color = slash_col; arc.x_slash = is_x_slash
		player.vfx_parent.add_child(arc)

	var hit_any := false
	for e in SkillExecutorHelpers.alive_enemies(player.get_tree()):
		var to_e: Vector2 = e.global_position - player.global_position
		var dist: float = to_e.length()
		if dist > reach + e.get_hit_radius(): continue
		if dist > e.get_hit_radius() + 12.0 and absf(n_dir.angle_to(to_e.normalized())) > half_ang: continue
		for h_i in range(hits):
			if e.is_dead: break
			e.take_damage(dmg if h_i == 0 else dmg * 0.65, false, true)
		if knockback > 0.0 and not e.is_dead: e.apply_knockback(n_dir * knockback)
		if chill_sec > 0.0 and not e.is_dead: e.status.apply_frozen(chill_sec)
		hit_any = true
	if hit_any and hit_cb.is_valid(): hit_cb.call()


class MeleeSlashArc extends Node2D:
	var dir := Vector2.RIGHT; var radius := 38.0; var half_angle := 1.05
	var color := Color(1.0, 0.84, 0.3); var x_slash := false
	var _life := 0.16; var _max_life := 0.16
	func _process(delta: float) -> void:
		_life -= delta
		if _life <= 0.0: queue_free(); return
		queue_redraw()
	func _draw() -> void:
		var a: float = clampf(_life / _max_life, 0.0, 1.0)
		var ang: float = dir.angle()
		draw_arc(Vector2.ZERO, radius, ang - half_angle, ang + half_angle, 16, Color(color.r, color.g, color.b, a * 0.92), 4.0 * a + 1.2)
		draw_arc(Vector2.ZERO, radius + 1.5, ang - half_angle * 0.72, ang + half_angle * 0.72, 12, Color(1.0, 0.98, 0.9, a * 0.95), 1.8 * a + 0.5)
		if x_slash:
			var r2: float = radius * 0.82
			draw_line(Vector2.from_angle(ang - 0.8) * r2 * 0.25, Vector2.from_angle(ang + 0.35) * r2, Color(1.0, 1.0, 1.0, a * 0.88), 2.2)
			draw_line(Vector2.from_angle(ang + 0.8) * r2 * 0.25, Vector2.from_angle(ang - 0.35) * r2, Color(color.r, color.g, color.b, a * 0.92), 2.6)


class SwordQiWave extends Node2D:
	var dir := Vector2.RIGHT; var speed := 235.0; var dmg := 18.0; var width_px := 16.0; var bleed_dps := 6.0
	var vfx_parent: Node2D = null; var arena_obstacles: Node2D = null; var on_hit_cb := Callable()
	var _life := 0.38; var _hit_ids := {}
	func _process(delta: float) -> void:
		if not SkillExecutorHelpers.is_combat_live(get_tree()): return
		_life -= delta; global_position += dir * speed * delta
		if _life <= 0.0 or SkillExecutorHelpers.check_obs_hit(arena_obstacles, get_tree(), global_position, vfx_parent, Color(1.0, 0.68, 0.3)):
			queue_free(); return
		for e in SkillExecutorHelpers.alive_enemies(get_tree()):
			var oid: int = e.get_instance_id()
			if _hit_ids.has(oid) or global_position.distance_to(e.global_position) > e.get_hit_radius() + width_px: continue
			_hit_ids[oid] = true; e.take_damage(dmg, false, true)
			if bleed_dps > 0.0 and not e.is_dead: e.status.apply_bleed(3.0, bleed_dps)
			if on_hit_cb.is_valid(): on_hit_cb.call()
	func _draw() -> void:
		var ang: float = dir.angle()
		draw_arc(Vector2.ZERO, width_px, ang - 0.9, ang + 0.9, 16, Color(0.98, 0.54, 0.24, 0.94), 3.4)
		draw_arc(Vector2.ZERO, width_px + 1.0, ang - 0.72, ang + 0.72, 14, Color(1.0, 0.95, 0.7, 0.96), 1.5)
