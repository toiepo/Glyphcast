extends SceneTree

func _initialize() -> void:
	print("=== GLYPHCAST V2.0 SMOKE TEST ===")
	var failures: int = 0

	# 1. Verify all 3 heroes & 12 unique skills (zero overlap, no hammer on Runebreaker)
	var seen_ids: Dictionary = {}
	var game_state := root.get_node_or_null("GameState")
	if game_state == null:
		printerr("FAIL: GameState autoload missing")
		quit(1)
		return

	if game_state.all_skills.size() != 12:
		printerr("FAIL: Expected 12 skills loaded, got %d" % game_state.all_skills.size())
		failures += 1

	for hid in game_state.hero_order:
		var hero: HeroData = game_state.all_heroes.get(hid)
		if hero == null:
			printerr("FAIL: Missing hero %s" % String(hid))
			failures += 1
			continue
		if hero.default_loadout.size() != 4:
			printerr("FAIL: Hero %s loadout size != 4" % String(hid))
			failures += 1
		for sid_s in hero.default_loadout:
			var sn := StringName(sid_s)
			if hid == &"runebreaker" and sn == &"titan_breaker":
				printerr("FAIL: Runebreaker MUST NOT have titan_breaker!")
				failures += 1
			if seen_ids.has(sn):
				printerr("FAIL: Overlapping skill %s across %s and %s" % [String(sn), seen_ids[sn], String(hid)])
				failures += 1
			seen_ids[sn] = String(hid)
			if not game_state.all_skills.has(sn):
				printerr("FAIL: Skill %s missing in GameState.all_skills" % String(sn))
				failures += 1
			var icon_path := "res://assets/sprites/skill_%s.png" % String(sn)
			if not ResourceLoader.exists(icon_path):
				printerr("FAIL: Missing icon %s" % icon_path)
				failures += 1
	print("CHECK 1: Unique skills=%d (expected 12)" % seen_ids.size())

	# 2. Verify all 15 pixelfx sheets load cleanly via SkillVfxPlayer
	var vfx_ids := [
		"scifi__force-field", "arcane__mana-burst", "fire__meteor", "lightning__chain-lightning",
		"arcane__arcane-beam", "holy__divine-shield", "melee__hammer-smash", "holy__holy-pillar",
		"holy__heal", "ice__frost-nova", "ice__ice-lance", "arcane__blink-out",
		"ice__blizzard-vortex", "melee__dagger-flurry", "impacts__crit-hit",
	]
	var loaded_vfx: int = 0
	for vid in vfx_ids:
		var entry: Dictionary = SkillVfxPlayer._get_or_load_sheet(vid)
		if entry.is_empty():
			printerr("FAIL: pixelfx sheet failed to load: %s" % vid)
			failures += 1
		else:
			loaded_vfx += 1
	print("CHECK 2: pixelfx sheets loaded=%d/%d" % [loaded_vfx, vfx_ids.size()])

	# 3. Load main_menu.tscn and combat_scene.tscn and execute all 12 skills on live enemies
	var menu_scene := load("res://scenes/main/main_menu.tscn") as PackedScene
	if menu_scene == null:
		printerr("FAIL: main_menu.tscn failed to load")
		failures += 1
	else:
		var menu_inst := menu_scene.instantiate()
		root.add_child(menu_inst)
		await process_frame
		menu_inst.queue_free()
		await process_frame
		print("CHECK 3: main_menu.tscn instantiated cleanly")

	var combat_scene := load("res://scenes/main/combat_scene.tscn") as PackedScene
	if combat_scene == null:
		printerr("FAIL: combat_scene.tscn failed to load")
		quit(1)
		return

	var combat_inst := combat_scene.instantiate()
	root.add_child(combat_inst)
	await process_frame
	await process_frame

	var cc := combat_inst.get_node_or_null("CombatController") as CombatController
	if cc == null:
		printerr("FAIL: CombatController missing")
		quit(1)
		return

	# Close story pause banner if Stage 1 opened one
	cc.story_banner.close_now()
	await process_frame

	# Spawn 3 test enemies
	var goblin_data := load("res://resources/enemies/goblin_swarmer.tres") as EnemyData
	for i in range(3):
		var e := EnemyBase.new()
		cc.enemies_root.add_child(e)
		e.arena_bounds = cc.arena_renderer.arena_bounds
		e.setup(goblin_data, 5.0, Vector2(220.0 + i * 24.0, 130.0), cc.projectiles_root, cc.vfx_root)
	await process_frame

	# Test executing all 12 skills across all 3 heroes
	var exec_count: int = 0
	for hid in game_state.hero_order:
		game_state.select_hero(hid)
		cc.player.reset_player(Vector2(180.0, 135.0))
		for sid_s in game_state.get_selected_hero().default_loadout:
			var sk := game_state.all_skills.get(StringName(sid_s)) as SkillData
			cc.skill_executor.execute_skill(sk, &"normal")
			exec_count += 1
			await process_frame
	print("CHECK 4: Executed %d/12 skills live" % exec_count)

	# Test Pause toggle
	cc.toggle_pause()
	if not paused or cc.state != CombatController.State.PAUSED:
		printerr("FAIL: Pause toggle did not pause")
		failures += 1
	cc.toggle_pause()
	if paused or cc.state != CombatController.State.NORMAL:
		printerr("FAIL: Pause toggle did not resume")
		failures += 1
	print("CHECK 5: Pause/Resume OK")

	# Test hero-specific StoryData
	var p_s5: Dictionary = StoryData.get_wave_intro(5, 1, false, &"iron_paladin")
	var f_p2: Dictionary = StoryData.get_archlich_phase_line(2, &"frost_stalker")
	if not String(p_s5.get("text", "")).contains("Con trai"):
		printerr("FAIL: Iron Paladin Stage 5 story mismatch")
		failures += 1
	if not String(f_p2.get("text", "")).contains("phương Bắc"):
		printerr("FAIL: Frost Stalker Archlich P2 story mismatch")
		failures += 1
	print("CHECK 6: Hero-specific StoryData OK")

	combat_inst.queue_free()
	await process_frame

	if failures > 0:
		printerr("=== SMOKE TEST FAILED: %d errors ===" % failures)
		quit(1)
	else:
		print("=== SMOKE TEST PASSED (0 errors) ===")
		quit(0)
