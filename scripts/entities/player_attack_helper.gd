class_name PlayerAttackHelper
extends RefCounted

const _Stats := preload("res://scripts/entities/player_stats_helper.gd")


static func get_auto_range(hero_id: StringName) -> float:
	if hero_id == &"sylvan_ranger": return 190.0
	if hero_id == &"sword_master": return 135.0
	return 165.0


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
	var extra_shot: bool = (float(GameState.perk_mods.get("double_shot_chance", 0.0)) > 0.0 and randf() < float(GameState.perk_mods.get("double_shot_chance", 0.0)))
	var obs: Node2D = SkillExecutorHelpers.get_obstacles(player.controller, player.get_tree())
	var hit_cb := Callable(player, "_on_auto_hit")
	if player.vfx_parent != null and player.vfx_parent.get_child_count() < 24:
		BoxVfx.spawn_ring(player.vfx_parent, player.global_position + base_dir * 9.0, 9.0, hero.body_color, 0.14)

	match hero.id:
		&"frost_stalker":
			var count: int = 3 if extra_shot else 2
			for i in range(count):
				var p := Projectile.new()
				p.setup(player.global_position, base_dir.rotated((float(i) - float(count - 1) * 0.5) * 0.1), 255.0, dmg * 0.62, false, Color(0.54, 0.92, 1.0), player)
				p.chill_sec = 0.28; p.on_player_hit_callback = hit_cb
				player.projectiles_parent.add_child(p)
		&"iron_paladin":
			var shots: int = 2 if extra_shot else 1
			for i in range(shots):
				var p := Projectile.new()
				p.setup(player.global_position + base_dir * 6.0, base_dir.rotated(0.0 if shots == 1 else (-0.18 if i == 0 else 0.18)), 185.0, dmg * 1.05, false, Color(1.0, 0.84, 0.3), player)
				p.pierce_count = 2; p.wave_visual = true; p.lifetime = 0.42; p.on_player_hit_callback = hit_cb
				player.projectiles_parent.add_child(p)
		&"sword_master":
			var sig_lv: int = _Stats.get_sig_level(&"sword_master")
			if combo_idx % 3 == 0:
				var w := SwordQiWave.new()
				w.global_position = player.global_position + base_dir * 6.0; w.dir = base_dir
				w.dmg = dmg * (1.5 + float(sig_lv) * 0.12); w.width_px = 16.0 + float(sig_lv) * 4.0
				w.bleed_dps = 6.0 + float(sig_lv) * 1.5; w.vfx_parent = player.vfx_parent; w.arena_obstacles = obs; w.on_hit_cb = hit_cb
				player.projectiles_parent.add_child(w)
				if player.vfx_parent != null: BoxVfx.spawn_text(player.vfx_parent, player.global_position + Vector2(0, -18), "KIẾM KHÍ!", Color(1.0, 0.72, 0.32), 7)
			else:
				var shots: int = 2 if extra_shot else 1
				for i in range(shots):
					var p := Projectile.new()
					p.setup(player.global_position + base_dir * 6.0, base_dir.rotated(0.0 if shots == 1 else (-0.16 if i == 0 else 0.16)), 210.0, dmg, false, hero.body_color, player)
					p.pierce_count = 2; p.wave_visual = true; p.lifetime = 0.42; p.on_player_hit_callback = hit_cb
					player.projectiles_parent.add_child(p)
		&"sylvan_ranger":
			var sig_lv: int = _Stats.get_sig_level(&"sylvan_ranger")
			var spd: float = 275.0 + float(sig_lv) * 15.0; var pdps: float = 3.0 + float(sig_lv) * 1.5
			var rng_bonus: float = 0.18 + float(sig_lv) * 0.05; var shots: int = 2 if extra_shot else 1
			for i in range(shots):
				SkillExecutorHelpers.spawn_gale_arrow(player.projectiles_parent, player.vfx_parent, obs, player.global_position, base_dir.rotated(0.0 if shots == 1 else (-0.1 if i == 0 else 0.1)), spd, dmg, 1, false, pdps, rng_bonus, hit_cb)
		_:
			var shots: int = 2 if extra_shot else 1
			for i in range(shots):
				var p := Projectile.new()
				p.setup(player.global_position, base_dir.rotated(0.0 if shots == 1 else (-0.12 if i == 0 else 0.12)), 225.0, dmg, false, hero.body_color, player)
				p.homing_strength = 4.6; p.on_player_hit_callback = hit_cb
				player.projectiles_parent.add_child(p)


class SwordQiWave extends Node2D:
	var dir := Vector2.RIGHT; var speed := 225.0; var dmg := 18.0; var width_px := 16.0; var bleed_dps := 6.0
	var vfx_parent: Node2D = null; var arena_obstacles: Node2D = null; var on_hit_cb := Callable()
	var _life := 0.54; var _hit_ids := {}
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
