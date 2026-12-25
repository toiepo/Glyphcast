extends Node

var _passed: int = 0
var _failed: int = 0
var _save_backup_exists: bool = false
var _save_backup_raw: String = ""


func _ready() -> void:
	call_deferred("_run_all")


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		printerr("  [FAIL] " + msg)


func _backup_save() -> void:
	if FileAccess.file_exists(SaveManager.SAVE_PATH):
		_save_backup_exists = true
		_save_backup_raw = FileAccess.get_file_as_string(SaveManager.SAVE_PATH)
	else:
		_save_backup_exists = false


func _restore_save() -> void:
	if _save_backup_exists:
		var f := FileAccess.open(SaveManager.SAVE_PATH, FileAccess.WRITE)
		if f != null:
			f.store_string(_save_backup_raw)
			f.close()
	else:
		var dir := DirAccess.open("user://")
		if dir != null and dir.file_exists("save_v1.json"):
			dir.remove("save_v1.json")
	SaveManager.load_save()
	GameState.gold = int(SaveManager.data["gold"])


func _spawn_enemy(cc: CombatController, res_path: String, pos: Vector2, hp_mult: float = 5.0) -> EnemyBase:
	var ed := load(res_path) as EnemyData
	var e := EnemyBase.new()
	cc.enemies_root.add_child(e)
	e.arena_bounds = cc.arena_renderer.arena_bounds
	e.setup(ed, hp_mult, pos, cc.projectiles_root, cc.vfx_root)
	return e


func _clear_enemies(cc: CombatController) -> void:
	for ch in cc.enemies_root.get_children():
		ch.queue_free()
	for ch in cc.projectiles_root.get_children():
		ch.queue_free()


func _run_all() -> void:
	print("=== GLYPHCAST V2.0 AUTOMATED QA SUITE ===")
	_backup_save()

	_suite_1_data_and_assets()
	_suite_2_save_and_migration()
	await _suite_3_live_combat_skills_and_passives()
	await _suite_4_bosses_and_story()
	await _suite_5_menu_perks_pause_gameover_endless()
	await _suite_6_v3_polish_systems()

	_restore_save()

	print("=== QA SUMMARY: PASSED=%d  FAILED=%d ===" % [_passed, _failed])
	if _failed > 0:
		get_tree().quit(1)
	else:
		get_tree().quit(0)


# --- SUITE 1: Data, Assets & pixelfx Integrity ---
func _suite_1_data_and_assets() -> void:
	print("\n[Suite 1] Data, Assets & pixelfx Integrity")
	_assert(GameState.hero_order.size() == 3, "Expected 3 heroes")
	_assert(GameState.all_skills.size() == 12, "Expected 12 unique skills, got %d" % GameState.all_skills.size())

	var seen: Dictionary = {}
	for hid in GameState.hero_order:
		var h: HeroData = GameState.all_heroes.get(hid)
		_assert(h != null, "Hero exists: %s" % String(hid))
		if h == null:
			continue
		var spr_p := "res://assets/sprites/player_%s.png" % String(hid)
		_assert(ResourceLoader.exists(spr_p), "Hero sprite exists: %s" % spr_p)
		_assert(h.default_loadout.size() == 4, "Hero %s has 4 default skills" % String(hid))
		for s in h.default_loadout:
			var sn := StringName(s)
			_assert(not seen.has(sn), "Skill %s is unique (no overlap)" % s)
			seen[sn] = String(hid)
			_assert(not (hid == &"runebreaker" and sn == &"titan_breaker"), "Runebreaker has NO titan_breaker")
			_assert(GameState.all_skills.has(sn), "Skill resource loaded: %s" % s)
			_assert(ResourceLoader.exists("res://assets/sprites/skill_%s.png" % s), "Skill icon exists: %s" % s)
	_assert(seen.size() == 12, "Total distinct equipped skills == 12")

	var vfx_ids := [
		"scifi__force-field", "arcane__mana-burst", "fire__meteor", "lightning__chain-lightning",
		"arcane__arcane-beam", "holy__divine-shield", "melee__hammer-smash", "holy__holy-pillar",
		"holy__heal", "ice__frost-nova", "ice__ice-lance", "arcane__blink-out",
		"ice__blizzard-vortex", "melee__dagger-flurry", "impacts__crit-hit",
	]
	for vid in vfx_ids:
		var entry: Dictionary = SkillVfxPlayer._get_or_load_sheet(vid)
		_assert(not entry.is_empty(), "pixelfx sheet loaded: %s" % vid)
		if not entry.is_empty():
			var sf := entry["frames"] as SpriteFrames
			_assert(sf != null and sf.get_frame_count(&"fx") > 0, "pixelfx sheet has frames: %s" % vid)

	for st_idx in range(1, 11):
		var st: StageData = StageLibrary.get_stage(st_idx)
		_assert(st != null and st.wave_queues.size() >= 3, "Stage %d valid with >=3 waves" % st_idx)
	print("  Suite 1 done (running total PASS=%d FAIL=%d)" % [_passed, _failed])


# --- SUITE 2: SaveManager, v1->v2 Migration & Meta-Progression ---
func _suite_2_save_and_migration() -> void:
	print("\n[Suite 2] SaveManager, v1->v2 Migration & Meta-Progression")
	# Simulate legacy v1 save with old overlapping loadout
	var legacy := {
		"schema_version": 1,
		"gold": 500,
		"max_unlocked_stage": 3,
		"endless_best_wave": 4,
		"selected_hero_id": "runebreaker",
		"stat_levels": {"hp": 1, "auto_dmg": 0, "skill_power": 0, "mana_regen": 0},
		"skill_levels": {"aegis_ward": 2},
		"equipped_loadout": ["aegis_ward", "cinder_meteor", "titan_breaker", "arc_tempest"],
	}
	var fw := FileAccess.open(SaveManager.SAVE_PATH, FileAccess.WRITE)
	fw.store_string(JSON.stringify(legacy))
	fw.close()

	SaveManager.load_save()
	GameState.gold = int(SaveManager.data["gold"])
	_assert(int(SaveManager.data["gold"]) == 500, "Loaded legacy gold=500")
	_assert(int(SaveManager.data["max_unlocked_stage"]) == 3, "Loaded legacy max_unlocked_stage=3")
	var migrated_eq: Array = SaveManager.data["equipped_loadout"]
	_assert(migrated_eq == ["arcane_ward", "cinder_meteor", "arc_tempest", "rune_shatter"], "Legacy loadout auto-migrated to v2.0 Runebreaker")

	# Upgrades & round-trip save
	var cost_hp: int = GameState.get_stat_upgrade_cost("hp")
	_assert(GameState.upgrade_stat("hp"), "Stat upgrade hp succeeded")
	_assert(GameState.get_stat_level("hp") == 2, "Stat hp level == 2")
	_assert(GameState.gold == 500 - cost_hp, "Gold deducted accurately for stat upgrade")

	var cost_sk: int = GameState.get_skill_upgrade_cost(&"arcane_ward")
	_assert(GameState.upgrade_skill(&"arcane_ward"), "Skill upgrade arcane_ward succeeded")
	_assert(GameState.get_skill_level(&"arcane_ward") == 2, "Skill arcane_ward level == 2")
	_assert(GameState.gold == 500 - cost_hp - cost_sk, "Gold deducted accurately for skill upgrade")

	GameState.record_stage_clear(3, 120)
	_assert(int(SaveManager.data["max_unlocked_stage"]) == 4, "Clearing stage 3 unlocks stage 4")
	GameState.record_endless_wave(9)
	_assert(int(SaveManager.data["endless_best_wave"]) == 9, "Endless best wave updated to 9")

	var m0: bool = GameState.is_sfx_muted()
	var m1: bool = GameState.toggle_sfx_muted()
	_assert(m1 == (not m0), "SFX mute toggled")
	SaveManager.load_save()
	_assert(bool(SaveManager.data["sfx_muted"]) == m1, "SFX mute persisted across reload")
	_assert(int(SaveManager.data["schema_version"]) == 3, "Schema version is 3 after save_now")
	GameState.toggle_sfx_muted()
	print("  Suite 2 done (running total PASS=%d FAIL=%d)" % [_passed, _failed])


# --- SUITE 3: Live Combat (All 3 Heroes, 12 Skills, 3 Passives, Synergies) ---
func _suite_3_live_combat_skills_and_passives() -> void:
	print("\n[Suite 3] Live Combat Simulation (12 Skills, 3 Passives, Synergies)")
	var combat_scene := load("res://scenes/main/combat_scene.tscn") as PackedScene
	var combat_inst := combat_scene.instantiate()
	get_tree().root.add_child(combat_inst)
	await get_tree().process_frame
	await get_tree().process_frame

	var cc := combat_inst.get_node_or_null("CombatController") as CombatController
	cc.story_banner.close_now()
	cc.wave_spawner.set_process(false)
	await get_tree().process_frame

	# --- 3A: RUNEBREAKER ---
	_clear_enemies(cc)
	GameState.select_hero(&"runebreaker")
	cc.player.reset_player(Vector2(180, 135))
	var rb_gob := _spawn_enemy(cc, "res://resources/enemies/goblin_swarmer.tres", Vector2(215, 135), 10.0)
	var rb_sh := _spawn_enemy(cc, "res://resources/enemies/ironbound_shielder.tres", Vector2(240, 135), 5.0)
	await get_tree().process_frame

	# Arcane Ward -> parry + overcharge + +25 MP on parry
	cc.player.spend_mana(50.0)
	var mp_before_parry: float = cc.player.mana
	cc.skill_executor.execute_skill(GameState.all_skills[&"arcane_ward"], &"normal")
	_assert(cc.player.is_parrying(), "arcane_ward enables parry window")
	_assert(GameState.is_overcharge_active(), "arcane_ward activates OVERCHARGE")
	cc.player.on_successful_parry(rb_gob, 25.0)
	_assert(cc.player.mana >= mp_before_parry + 24.0, "arcane_ward parry restores +25 MP")

	# Cinder Meteor -> consumes overcharge + applies Burn
	var hp_before_cinder: float = rb_gob.hp
	cc.skill_executor.execute_skill(GameState.all_skills[&"cinder_meteor"], &"normal")
	_assert(not GameState.is_overcharge_active(), "cinder_meteor consumes OVERCHARGE")
	_assert(rb_gob.hp < hp_before_cinder, "cinder_meteor damages enemy")
	_assert(rb_gob.status.is_burning(), "cinder_meteor applies Burn")

	# Arc Tempest -> hits burning enemy (OVERLOAD)
	var hp_before_arc: float = rb_gob.hp
	cc.skill_executor.execute_skill(GameState.all_skills[&"arc_tempest"], &"normal")
	_assert(rb_gob.hp < hp_before_arc, "arc_tempest damages enemy")

	# Rune Shatter -> breaks shielder shield + Exposed
	_assert(rb_sh.has_active_shield(), "shielder starts with active shield")
	cc.skill_executor.execute_skill(GameState.all_skills[&"rune_shatter"], &"normal")
	_assert(not rb_sh.has_active_shield(), "rune_shatter breaks ironbound_shielder shield")
	_assert(rb_sh.status.is_exposed(), "rune_shatter applies Exposed")

	# Runebreaker passive: AWAKENED -> +15 MP
	cc.player.spend_mana(50.0)
	var mp_before_awk: float = cc.player.mana
	GameState.glyph_charges = GameState.MAX_GLYPH_CHARGES
	cc.skill_executor.execute_skill(GameState.all_skills[&"cinder_meteor"], &"normal")
	_assert(cc.player.mana >= mp_before_awk + 14.0, "Runebreaker passive grants +15 MP on AWAKENED")

	# --- 3B: IRON PALADIN ---
	_clear_enemies(cc)
	GameState.select_hero(&"iron_paladin")
	cc.player.reset_player(Vector2(180, 135))
	var ip_gob := _spawn_enemy(cc, "res://resources/enemies/goblin_swarmer.tres", Vector2(210, 135), 10.0)
	var ip_sh := _spawn_enemy(cc, "res://resources/enemies/ironbound_shielder.tres", Vector2(225, 135), 5.0)
	await get_tree().process_frame

	# Passive Ý Chí Cận Vệ (-12% dmg with enemy within 56px)
	var hp0: float = cc.player.hp
	cc.player.take_damage(100.0, ip_gob)
	var dmg_taken_passive: float = hp0 - cc.player.hp
	_assert(absf(dmg_taken_passive - 88.0) < 1.0, "Iron Paladin passive reduces melee dmg by 12%% (got %.1f)" % dmg_taken_passive)

	# Aegis Bash -> stun + parry
	cc.player.reset_player(Vector2(180, 135))
	cc.skill_executor.execute_skill(GameState.all_skills[&"aegis_bash"], &"normal")
	_assert(cc.player.is_parrying(), "aegis_bash activates parry")
	_assert(ip_gob.status.is_stunned(), "aegis_bash stuns nearby enemy")

	# Titan Breaker -> breaks shield + Exposed
	cc.skill_executor.execute_skill(GameState.all_skills[&"titan_breaker"], &"normal")
	_assert(not ip_sh.has_active_shield(), "titan_breaker breaks shield")
	_assert(ip_sh.status.is_exposed(), "titan_breaker applies Exposed")

	# Consecrated Slam -> AOE + Burn
	var hp_pre_slam: float = ip_gob.hp
	cc.skill_executor.execute_skill(GameState.all_skills[&"consecrated_slam"], &"normal")
	_assert(ip_gob.hp < hp_pre_slam, "consecrated_slam damages nearby enemy")
	_assert(ip_gob.status.is_burning(), "consecrated_slam applies Holy Burn")

	# Oath of Valor -> heal 25% + 35% DR (combined with 12% passive = 100 * 0.88 * 0.65 = 57.2)
	cc.player.hp = cc.player.max_hp * 0.5
	var hp_pre_oath: float = cc.player.hp
	cc.skill_executor.execute_skill(GameState.all_skills[&"oath_of_valor"], &"normal")
	_assert(cc.player.hp > hp_pre_oath + cc.player.max_hp * 0.2, "oath_of_valor heals 25% Max HP")
	var hp_pre_dr: float = cc.player.hp
	cc.player._invuln_timer = 0.0
	cc.player.take_damage(100.0, ip_gob)
	var dmg_with_oath: float = hp_pre_dr - cc.player.hp
	_assert(dmg_with_oath < 60.0, "oath_of_valor reduces incoming damage by 35%%+ (got %.1f)" % dmg_with_oath)

	# --- 3C: FROST STALKER ---
	_clear_enemies(cc)
	GameState.select_hero(&"frost_stalker")
	cc.player.reset_player(Vector2(180, 135))
	var fs_gob := _spawn_enemy(cc, "res://resources/enemies/goblin_swarmer.tres", Vector2(215, 135), 10.0)
	await get_tree().process_frame

	# Frost Nova -> Frozen + Bước Lạnh haste
	cc.skill_executor.execute_skill(GameState.all_skills[&"frost_nova"], &"normal")
	_assert(fs_gob.status.is_frozen(), "frost_nova freezes nearby enemy")
	_assert(cc.player._haste_timer > 0.0, "Frost Stalker passive haste triggered after frost_nova")

	# Glacial Shuriken -> spawns 3 piercing shurikens & SHATTERs frozen enemy
	cc.hitstop.force_reset()
	var proj_before: int = cc.projectiles_root.get_child_count()
	var fs_gob_hp_pre: float = fs_gob.hp
	var was_frozen_pre: bool = fs_gob.status.is_frozen()
	cc.skill_executor.execute_skill(GameState.all_skills[&"glacial_shuriken"], &"normal")
	_assert(cc.projectiles_root.get_child_count() >= proj_before + 3, "glacial_shuriken spawns 3 piercing shurikens")
	await get_tree().create_timer(0.45, true, false, true).timeout
	_assert(fs_gob.hp < fs_gob_hp_pre, "glacial_shuriken hits enemy in flight (hp %.1f -> %.1f)" % [fs_gob_hp_pre, fs_gob.hp])
	if was_frozen_pre:
		_assert(not fs_gob.status.is_frozen(), "glacial_shuriken SHATTER consumes Frozen status")

	# Shadow Blink -> dashes within bounds, i-frames, ice decoy explodes
	cc.hitstop.force_reset()
	var start_pos: Vector2 = cc.player.global_position
	var blink_gob := _spawn_enemy(cc, "res://resources/enemies/goblin_swarmer.tres", start_pos + Vector2(18, 0), 10.0)
	cc.skill_executor.execute_skill(GameState.all_skills[&"shadow_blink"], &"normal")
	_assert(cc.player.global_position.distance_to(start_pos) > 20.0, "shadow_blink dashes player")
	_assert(cc.player._invuln_timer > 0.2, "shadow_blink grants dash i-frames")
	var hp_pre_decoy_dmg: float = cc.player.hp
	cc.player.take_damage(50.0, blink_gob)
	_assert(cc.player.hp == hp_pre_decoy_dmg, "shadow_blink i-frames block damage")
	# Wait for decoy fuse (~0.55s) in real time ignoring time_scale
	var blink_gob_hp: float = blink_gob.hp
	await get_tree().create_timer(0.75, true, false, true).timeout
	_assert(blink_gob.hp < blink_gob_hp, "shadow_blink ice decoy exploded and damaged enemy")

	# Blizzard Flurry -> AOE + heals based on Frozen targets
	cc.player.reset_player(Vector2(200, 135))
	cc.player.hp = cc.player.max_hp * 0.5
	var fz1 := _spawn_enemy(cc, "res://resources/enemies/goblin_swarmer.tres", Vector2(215, 135), 20.0)
	var fz2 := _spawn_enemy(cc, "res://resources/enemies/goblin_swarmer.tres", Vector2(185, 135), 20.0)
	fz1.status.apply_frozen(3.0)
	fz2.status.apply_frozen(3.0)
	var hp_pre_blizz: float = cc.player.hp
	cc.skill_executor.execute_skill(GameState.all_skills[&"blizzard_flurry"], &"normal")
	_assert(cc.player.hp > hp_pre_blizz, "blizzard_flurry heals player for Frozen targets")

	combat_inst.queue_free()
	await get_tree().process_frame
	print("  Suite 3 done (running total PASS=%d FAIL=%d)" % [_passed, _failed])


# --- SUITE 4: Bosses & Hero-Specific StoryData ---
func _suite_4_bosses_and_story() -> void:
	print("\n[Suite 4] Bosses (Warden & Archlich) & Hero-Specific Story")
	var combat_scene := load("res://scenes/main/combat_scene.tscn") as PackedScene
	var combat_inst := combat_scene.instantiate()
	get_tree().root.add_child(combat_inst)
	await get_tree().process_frame
	var cc := combat_inst.get_node_or_null("CombatController") as CombatController
	cc.story_banner.close_now()
	cc.wave_spawner.set_process(false)
	await get_tree().process_frame

	# Iron Warden Enrage (<50% HP) + BossIntroPopup
	var wd := load("res://resources/enemies/iron_warden.tres") as EnemyData
	var warden := BossWarden.new()
	cc.enemies_root.add_child(warden)
	warden.arena_bounds = cc.arena_renderer.arena_bounds
	warden.setup(wd, 1.0, Vector2(300, 135), cc.projectiles_root, cc.vfx_root)
	_assert(cc.boss_intro != null and cc.boss_intro.visible, "BossIntroPopup opens for Iron Warden")
	_assert(cc.boss_intro._portrait_tex != null, "BossIntroPopup loads Iron Warden 3/4 portrait")
	cc.boss_intro.close_now()
	_assert(not cc.boss_intro.visible and not get_tree().paused, "BossIntroPopup closes cleanly and resumes")
	warden.hp = warden.max_hp * 0.45
	warden._tick_ai(0.05, cc.player, 1.0)
	_assert(warden._enraged, "BossWarden enters enraged state below 50% HP")
	warden.queue_free()

	# Archlich Malakor P2 Ice Shield (<65%) -> break_shield() -> P3 Tempest (<32%) + BossIntroPopup
	var ld := load("res://resources/enemies/archlich_malakor.tres") as EnemyData
	var lich := BossArchlich.new()
	cc.enemies_root.add_child(lich)
	lich.arena_bounds = cc.arena_renderer.arena_bounds
	lich.setup(ld, 1.0, Vector2(320, 100), cc.projectiles_root, cc.vfx_root)
	_assert(cc.boss_intro != null and cc.boss_intro.visible, "BossIntroPopup opens for Archlich Malakor")
	_assert(cc.boss_intro._portrait_tex != null, "BossIntroPopup loads Archlich 3/4 portrait")
	cc.boss_intro.close_now()
	_assert(not cc.boss_intro.visible and not get_tree().paused, "BossIntroPopup closes cleanly for Archlich")
	lich.hp = lich.max_hp * 0.60
	lich._tick_ai(0.05, cc.player, 1.0)
	_assert(lich._ice_shield_hp > 0.0, "BossArchlich activates Phase 2 Ice Shield")
	lich.break_shield()
	_assert(lich._ice_shield_hp == 0.0, "BossArchlich Ice Shield breaks cleanly")
	lich.hp = lich.max_hp * 0.25
	lich._tick_ai(0.05, cc.player, 1.0)
	_assert(lich._phase == BossArchlich.Phase.P3_TEMPEST, "BossArchlich enters Phase 3 Tempest")
	lich.queue_free()

	# StoryData per hero
	var s1_rb: String = StoryData.get_wave_intro(1, 1, false, &"runebreaker").get("text", "")
	var s1_ip: String = StoryData.get_wave_intro(1, 1, false, &"iron_paladin").get("text", "")
	var s1_fs: String = StoryData.get_wave_intro(1, 1, false, &"frost_stalker").get("text", "")
	_assert(s1_rb != s1_ip and s1_ip != s1_fs, "Stage 1 intros unique per hero")
	_assert(String(StoryData.get_wave_intro(5, 1, false, &"iron_paladin").get("text", "")).contains("Con trai"), "Stage 5 Iron Paladin line")
	_assert(String(StoryData.get_wave_intro(7, 1, false, &"runebreaker").get("text", "")).contains("Malakor"), "Stage 7 Runebreaker line")
	_assert(String(StoryData.get_archlich_phase_line(2, &"frost_stalker").get("text", "")).contains("phương Bắc"), "Archlich P2 Frost Stalker line")
	_assert(not String(StoryData.get_archlich_phase_line(2, &"runebreaker").get("text", "")).contains("Búa Phá Giáp"), "Archlich P2 Runebreaker line has NO hammer")
	_assert(String(StoryData.get_victory_line(5, &"iron_paladin").get("text", "")).contains("Con trai"), "Stage 5 Victory Iron Paladin line")

	combat_inst.queue_free()
	await get_tree().process_frame
	print("  Suite 4 done (running total PASS=%d FAIL=%d)" % [_passed, _failed])


# --- SUITE 5: Menu, PerkPicker, Pause/Resume, Game Over & Endless ---
func _suite_5_menu_perks_pause_gameover_endless() -> void:
	print("\n[Suite 5] Main Menu, PerkPicker, Pause/Resume, Game Over & Endless")
	var menu_scene := load("res://scenes/main/main_menu.tscn") as PackedScene
	var menu_inst := menu_scene.instantiate()
	get_tree().root.add_child(menu_inst)
	await get_tree().process_frame
	_assert(menu_inst.hall_world != null, "Sanctuary Hall world initialized")
	_assert(menu_inst.hall_modals != null, "Sanctuary Hall modals initialized")
	var hw_sf: SpriteFrames = menu_inst.hall_world._player_sprite.sprite_frames
	_assert(hw_sf != null and hw_sf.has_animation(&"idle") and hw_sf.has_animation(&"walk"), "Hall player sprite has idle & walk animations")
	menu_inst.hall_modals.open_gate()
	_assert(menu_inst.hall_modals.is_any_open(), "Gate modal opens")
	menu_inst.hall_modals.open_heroes()
	_assert(menu_inst.hall_modals.is_any_open(), "Heroes modal opens")
	var hp_panel := menu_inst.hall_modals._heroes_panel as PanelContainer
	_assert(hp_panel.position.x >= 0.0 and hp_panel.position.y >= 0.0 and (hp_panel.position.x + hp_panel.size.x) <= 480.0 and (hp_panel.position.y + hp_panel.size.y) <= 270.0, "Heroes modal stays inside 480x270 viewport")
	_assert(menu_inst.hall_modals.get_index() == menu_inst.get_child_count() - 1, "HallModals renders on top of HUD")
	menu_inst.hall_modals.open_shop()
	_assert(menu_inst.hall_modals.is_any_open(), "Shop modal opens")
	menu_inst.hall_modals.close_all()
	_assert(not menu_inst.hall_modals.is_any_open(), "All Hall modals close cleanly")
	menu_inst.queue_free()
	await get_tree().process_frame

	# Shop purchase, persistence & relic integration
	GameState.add_gold(1000)
	_assert(GameState.buy_item("ring_cinder"), "Bought ring_cinder")
	_assert(GameState.buy_item("seal_start"), "Bought seal_start")
	_assert(GameState.buy_item("revive_potion"), "Bought revive_potion")
	_assert(GameState.has_item("ring_cinder") and GameState.has_item("seal_start"), "Owned relics recorded")
	_assert(GameState.get_revive_potions() == 1, "Revive potion count == 1")
	SaveManager.load_save()
	_assert(int(SaveManager.data["schema_version"]) == 3, "Save schema bumped to v3")
	_assert(GameState.has_item("ring_cinder") and GameState.get_revive_potions() == 1, "Shop purchases persisted across reload")

	var combat_scene := load("res://scenes/main/combat_scene.tscn") as PackedScene
	var combat_inst := combat_scene.instantiate()
	get_tree().root.add_child(combat_inst)
	await get_tree().process_frame
	var cc := combat_inst.get_node_or_null("CombatController") as CombatController
	cc.story_banner.close_now()
	await get_tree().process_frame

	_assert(GameState.glyph_charges == 2, "seal_start grants 2/3 glyph charges at run start")
	var pl_sf: SpriteFrames = cc.player._sprite.sprite_frames
	_assert(pl_sf != null and pl_sf.has_animation(&"idle") and pl_sf.has_animation(&"walk") and pl_sf.has_animation(&"attack"), "Combat player sprite has idle, walk & attack animations")

	# Revive Potion saves player from lethal hit
	cc.player._invuln_timer = 0.0
	cc.player.take_damage(99999.0, null)
	_assert(cc.state == CombatController.State.NORMAL and cc.player.hp > 0.0, "Revive potion prevents death & heals player")
	_assert(GameState.get_revive_potions() == 0, "Revive potion consumed after saving player")

	# PerkPicker
	cc.perk_picker.open_random_choices()
	_assert(cc.perk_picker.visible, "PerkPicker opens with 3 choices")
	cc.perk_picker.visible = false

	# Pause / Resume
	cc.toggle_pause()
	_assert(get_tree().paused and cc.state == CombatController.State.PAUSED, "Pause enters paused state")
	cc.toggle_pause()
	_assert((not get_tree().paused) and cc.state == CombatController.State.NORMAL, "Resume restores normal state")

	# Game Over -> Fresh Run -> Endless
	cc.player._invuln_timer = 0.0
	cc.player.take_damage(99999.0, null)
	_assert(cc.state == CombatController.State.GAME_OVER, "Lethal damage enters GAME_OVER")
	_assert(cc.result_panel.visible, "ResultPanel visible on GAME_OVER")

	cc.start_fresh_run(false)
	_assert(cc.state == CombatController.State.NORMAL or cc.state == CombatController.State.STORY, "start_fresh_run(false) restarts cleanly")
	cc.story_banner.close_now()
	cc.start_fresh_run(true)
	_assert(GameState.start_in_endless, "start_fresh_run(true) activates Endless mode")
	cc.story_banner.close_now()

	combat_inst.queue_free()
	await get_tree().process_frame
	print("  Suite 5 done (running total PASS=%d FAIL=%d)" % [_passed, _failed])


# --- SUITE 6: v3.0 Orbs, Kill Combo, Hero Attacks, Biomes & 16-bit BGM ---
func _suite_6_v3_polish_systems() -> void:
	print("\n[Suite 6] v3.0 Orbs, Combo, Hero Attacks, Biomes & BGM")
	var combat_scene := load("res://scenes/main/combat_scene.tscn") as PackedScene
	var combat_inst := combat_scene.instantiate()
	get_tree().root.add_child(combat_inst)
	await get_tree().process_frame
	var cc := combat_inst.get_node_or_null("CombatController") as CombatController
	cc.story_banner.close_now()
	cc.wave_spawner.set_process(false)
	await get_tree().process_frame

	# 1. Kill Combo & +10% Gold Bonus
	GameState.kill_combo = 0
	for _i in range(10):
		GameState.register_kill()
	_assert(GameState.kill_combo == 10, "Kill combo increments to 10")
	var g_before: int = GameState.gold
	var gold_orb := PickupOrb.new()
	cc.vfx_root.add_child(gold_orb)
	gold_orb.setup(PickupOrb.Kind.GOLD, cc.player.global_position, 10.0, cc.vfx_root)
	gold_orb.collect(cc.player)
	_assert(GameState.gold == g_before + 11, "Gold orb applies +10%% combo bonus at >=10 combo (got %d)" % (GameState.gold - g_before))

	# 2. Heal Orb
	cc.player.hp = cc.player.max_hp * 0.5
	var hp_pre_orb: float = cc.player.hp
	var heal_orb := PickupOrb.new()
	cc.vfx_root.add_child(heal_orb)
	heal_orb.setup(PickupOrb.Kind.HEAL, cc.player.global_position, 0.2, cc.vfx_root)
	heal_orb.collect(cc.player)
	_assert(cc.player.hp > hp_pre_orb, "Heal orb restores player HP")

	# 3. Hero-Specific Basic Attacks
	for ch in cc.projectiles_root.get_children():
		ch.queue_free()
	await get_tree().process_frame
	GameState.select_hero(&"runebreaker")
	cc.player._fire_auto_projectile(null)
	_assert(cc.projectiles_root.get_child_count() >= 1, "Runebreaker fires homing bolt")
	var rb_p := cc.projectiles_root.get_child(0) as Projectile
	_assert(rb_p != null and rb_p.homing_strength > 0.0, "Runebreaker bolt has homing")

	for ch in cc.projectiles_root.get_children():
		ch.queue_free()
	await get_tree().process_frame
	GameState.select_hero(&"iron_paladin")
	cc.player._fire_auto_projectile(null)
	var ip_p := cc.projectiles_root.get_child(0) as Projectile
	_assert(ip_p != null and ip_p.wave_visual and ip_p.pierce_count == 2, "Iron Paladin fires piercing golden crescent wave")

	for ch in cc.projectiles_root.get_children():
		ch.queue_free()
	await get_tree().process_frame
	GameState.select_hero(&"frost_stalker")
	cc.player._fire_auto_projectile(null)
	_assert(cc.projectiles_root.get_child_count() >= 2, "Frost Stalker fires twin crystal darts")
	var fs_p := cc.projectiles_root.get_child(0) as Projectile
	_assert(fs_p != null and fs_p.chill_sec > 0.0, "Frost Stalker darts apply brief chill")

	# 4. 3 Dungeon Biomes
	cc.arena_renderer.set_biome_for_stage(1, false)
	_assert(cc.arena_renderer.biome_id == 0, "Stage 1 uses Biome 0 (Ngục Tro Tàn)")
	cc.arena_renderer.set_biome_for_stage(5, false)
	_assert(cc.arena_renderer.biome_id == 1, "Stage 5 uses Biome 1 (Cổng Sắt)")
	cc.arena_renderer.set_biome_for_stage(10, false)
	_assert(cc.arena_renderer.biome_id == 2, "Stage 10 uses Biome 2 (Ngai Ấn Cổ)")

	# 5. Procedural 16-bit BGM & Mute
	cc.bgm.play_track("hall")
	cc.bgm.play_track("combat")
	cc.bgm.play_track("boss")
	_assert(ProceduralBgm.has_track_cached("hall") and ProceduralBgm.has_track_cached("combat") and ProceduralBgm.has_track_cached("boss"), "All 3 procedural BGM tracks synthesized & cached")
	_assert(cc.sfx._streams.has("coin") and cc.sfx._streams.has("heal") and cc.sfx._streams.has("boss_warn"), "Expanded SFX streams synthesized")

	GameState.select_hero(&"runebreaker")
	combat_inst.queue_free()
	await get_tree().process_frame
	print("  Suite 6 done (running total PASS=%d FAIL=%d)" % [_passed, _failed])
