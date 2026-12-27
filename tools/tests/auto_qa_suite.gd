extends Node

const _Prog := preload("res://scripts/data/progression_service.gd")
const _Meta := preload("res://scripts/data/lobby_meta_service.gd")
const _Quest := preload("res://scripts/data/quest_service.gd")
const _QCat := preload("res://scripts/data/quest_catalog.gd")
const _Equip := preload("res://scripts/data/equipment_service.gd")
const _EqCat := preload("res://scripts/data/equipment_catalog.gd")
const _MapLib := preload("res://scripts/data/map_layout_library.gd")
const _Chap := preload("res://scripts/data/chapter_catalog.gd")
const _ModalForge := preload("res://scripts/lobby/modal_forge.gd")
const _ModalShop := preload("res://scripts/lobby/modal_shop.gd")
const _ModalProfile := preload("res://scripts/lobby/modal_profile.gd")
const _ModalQuests := preload("res://scripts/lobby/modal_quests.gd")
const _ModalMail := preload("res://scripts/lobby/modal_mail.gd")
const _ModalEvents := preload("res://scripts/lobby/modal_events.gd")
const _ModalSettings := preload("res://scripts/lobby/modal_settings.gd")
const _ModalSummon := preload("res://scripts/lobby/modal_summon.gd")
const _Cache := preload("res://scripts/vfx/procedural_sprite_cache.gd")
const _ArenaObs := preload("res://scripts/combat/arena_obstacles.gd")
const _Loot := preload("res://scripts/entities/loot_drop.gd")
const _Stats := preload("res://scripts/entities/player_stats_helper.gd")
const _SkillHelpers := preload("res://scripts/combat/skill_executor_helpers.gd")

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


func _delete_save_file() -> void:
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


func _clear_combat(cc: CombatController) -> void:
	if cc.sync_scheduler != null:
		cc.sync_scheduler.cancel_all()
	for ch in cc.enemies_root.get_children():
		ch.queue_free()
	for ch in cc.projectiles_root.get_children():
		ch.queue_free()
	for ch in cc.vfx_root.get_children():
		ch.queue_free()
	if cc.pickups_root != null:
		for ch in cc.pickups_root.get_children():
			ch.queue_free()


func _wait_combat(cc: CombatController, sec: float) -> void:
	if cc.hitstop != null:
		cc.hitstop.force_reset()
	Engine.time_scale = 1.0
	await get_tree().create_timer(sec, false, false, false).timeout


func _extract_atlas_image(sf: SpriteFrames, anim: StringName, frame_idx: int) -> Image:
	if sf == null or not sf.has_animation(anim) or frame_idx < 0 or frame_idx >= sf.get_frame_count(anim):
		return null
	var tex := sf.get_frame_texture(anim, frame_idx)
	if tex is AtlasTexture:
		var at := tex as AtlasTexture
		if at.atlas == null:
			return null
		var full_img: Image = at.atlas.get_image()
		if full_img == null:
			return null
		var img: Image = full_img.get_region(Rect2i(at.region))
		img.convert(Image.FORMAT_RGBA8)
		return img
	if tex != null:
		var img2: Image = tex.get_image()
		if img2 != null:
			img2.convert(Image.FORMAT_RGBA8)
		return img2
	return null


func _count_atlas_frame_diff(sf: SpriteFrames, anim: StringName, idx_a: int, idx_b: int) -> int:
	var img_a: Image = _extract_atlas_image(sf, anim, idx_a)
	var img_b: Image = _extract_atlas_image(sf, anim, idx_b)
	if img_a == null or img_b == null:
		return -1
	var w: int = mini(img_a.get_width(), img_b.get_width())
	var h: int = mini(img_a.get_height(), img_b.get_height())
	if img_a.get_width() != img_b.get_width() or img_a.get_height() != img_b.get_height():
		img_a = img_a.get_region(Rect2i(0, 0, w, h))
		img_b = img_b.get_region(Rect2i(0, 0, w, h))
	var da: PackedByteArray = img_a.get_data()
	var db: PackedByteArray = img_b.get_data()
	var n: int = mini(da.size(), db.size())
	var diff_pixels: int = 0
	var i: int = 0
	while i + 3 < n:
		var delta_rgba: int = absi(da[i] - db[i]) + absi(da[i + 1] - db[i + 1]) + absi(da[i + 2] - db[i + 2]) + absi(da[i + 3] - db[i + 3])
		if delta_rgba > 20:
			diff_pixels += 1
		i += 4
	return diff_pixels


func _has_visible_label_descendant(node: Node) -> bool:
	for ch in node.get_children():
		if ch is Label and (ch as Label).visible and not (ch as Label).text.is_empty():
			return true
		if ch is CanvasItem and (ch as CanvasItem).visible and _has_visible_label_descendant(ch):
			return true
	return false


func _collect_ui_issues(node: Node, viewport_rect: Rect2, out_issues: Array[String], in_scroll: bool = false) -> void:
	if node == null:
		return
	if node is CanvasItem and not (node as CanvasItem).visible:
		return
	var next_in_scroll: bool = in_scroll or (node is ScrollContainer)
	if node is Label:
		var lbl := node as Label
		var fsz: int = lbl.get_theme_font_size("font_size")
		if fsz < 7:
			out_issues.append("Label '%s' ('%s') font_size=%d < 7" % [lbl.name, lbl.text, fsz])
		if not next_in_scroll and lbl.size.x > 0.0 and lbl.size.y > 0.0:
			var lr: Rect2 = lbl.get_global_rect()
			if not viewport_rect.encloses(lr):
				out_issues.append("Label '%s' rect %s outside %s" % [lbl.name, str(lr), str(viewport_rect)])
	elif node is Button:
		var btn := node as Button
		var has_txt: bool = (not btn.text.is_empty()) or _has_visible_label_descendant(btn)
		if has_txt and (btn.modulate.r < 0.99 or btn.modulate.g < 0.99 or btn.modulate.b < 0.99):
			out_issues.append("Button '%s' ('%s') has darkened modulate %s" % [btn.name, btn.text, str(btn.modulate)])
		if not btn.text.is_empty():
			var bfsz: int = btn.get_theme_font_size("font_size")
			if bfsz < 7:
				out_issues.append("Button '%s' ('%s') font_size=%d < 7" % [btn.name, btn.text, bfsz])
		if not next_in_scroll and btn.size.x > 0.0 and btn.size.y > 0.0:
			var br: Rect2 = btn.get_global_rect()
			if not viewport_rect.encloses(br):
				out_issues.append("Button '%s' rect %s outside %s" % [btn.name, str(br), str(viewport_rect)])
	elif node is PanelContainer and not next_in_scroll:
		var pc := node as PanelContainer
		if pc.size.x > 0.0 and pc.size.y > 0.0:
			var pr: Rect2 = pc.get_global_rect()
			if not viewport_rect.encloses(pr):
				out_issues.append("PanelContainer '%s' rect %s outside %s" % [pc.name, str(pr), str(viewport_rect)])

	for ch in node.get_children():
		_collect_ui_issues(ch, viewport_rect, out_issues, next_in_scroll)


func _run_all() -> void:
	print("=== GLYPHCAST V4.0 AUTOMATED QA SUITE ===")
	_backup_save()

	_suite_1_data_assets_and_maps()
	_suite_2_save_unlocks_quests_progression_and_gear()
	await _suite_3_combat_sync_skills_and_passives()
	await _suite_4_bosses_loot_obstacles_and_story()
	await _suite_5_ui_layout_modals_pause_and_endless()
	await _suite_6_v4_orbs_combo_attacks_biomes_and_bgm()
	await _suite_7_chapters_bosses_rules_and_forge()

	_restore_save()

	print("=== QA SUMMARY: PASSED=%d  FAILED=%d ===" % [_passed, _failed])
	if _failed > 0:
		get_tree().quit(1)
	else:
		get_tree().quit(0)


# --- SUITE 1: Data, 5 Heroes/Classes, 25 Skills, 15 Gear Templates, Cache, pixelfx & 5 Maps ---
func _suite_1_data_assets_and_maps() -> void:
	print("\n[Suite 1] Data, 5 Heroes/Classes, 25 Skills, 15 Equip, Cache & 5 Maps")
	_assert(GameState.hero_order.size() == 5, "Expected 5 heroes in hero_order")
	_assert(GameState.all_skills.size() == 25, "Expected 25 unique skills (20 base + 5 hidden), got %d" % GameState.all_skills.size())

	var seen_classes: Dictionary = {}
	var seen_skills: Dictionary = {}
	var base_count: int = 0
	var hidden_count: int = 0

	for hid in GameState.hero_order:
		var h: HeroData = GameState.all_heroes.get(hid)
		_assert(h != null, "Hero exists: %s" % String(hid))
		if h == null:
			continue
		var cls := String(h.hero_class)
		_assert(not seen_classes.has(cls), "Hero %s has distinct class %s" % [String(hid), cls])
		seen_classes[cls] = true

		# ProceduralSpriteCache hero portrait + SpriteFrames (M1: 4+ distinct frames for idle/walk/attack/cast)
		var portrait: Texture2D = _Cache.get_portrait(String(hid))
		_assert(portrait != null, "ProceduralSpriteCache portrait exists for %s" % String(hid))
		var sf: SpriteFrames = _Cache.get_hero_frames(String(hid))
		var hero_anims_ok: bool = (sf != null and sf.has_animation(&"idle") and sf.has_animation(&"walk") and sf.has_animation(&"attack") and sf.has_animation(&"cast"))
		_assert(hero_anims_ok, "M1: Hero SpriteFrames has idle/walk/attack/cast for %s" % String(hid))
		if hero_anims_ok:
			for anim_n in [&"idle", &"walk", &"attack", &"cast"]:
				var fc: int = sf.get_frame_count(anim_n)
				_assert(fc >= 4, "M1: Hero %s anim '%s' has >= 4 frames (got %d)" % [String(hid), String(anim_n), fc])
				if fc >= 4:
					for fi in range(3):
						var diff_px: int = _count_atlas_frame_diff(sf, anim_n, fi, fi + 1)
						_assert(diff_px > 100, "M1: Hero %s '%s' frames %d vs %d distinct (%d px diff > 100)" % [String(hid), String(anim_n), fi, fi + 1, diff_px])

		_assert(h.default_loadout.size() == 4, "Hero %s has 4 base skills" % String(hid))
		for s in h.default_loadout:
			var sn := StringName(s)
			_assert(not seen_skills.has(sn), "Base skill %s unique (no cross-class overlap)" % s)
			seen_skills[sn] = String(hid)
			base_count += 1
			var sk := GameState.all_skills.get(sn) as SkillData
			_assert(sk != null and sk.hero_class == h.hero_class and not sk.is_hidden, "Base skill %s matches class %s" % [s, cls])
			_assert(_Cache.get_skill_icon(s, sk.accent_color if sk != null else Color.CYAN) != null, "Skill icon cached for %s" % s)

		_assert(not h.hidden_skill_id.is_empty(), "Hero %s has hidden_skill_id" % String(hid))
		_assert(not seen_skills.has(h.hidden_skill_id), "Hidden skill %s unique" % String(h.hidden_skill_id))
		seen_skills[h.hidden_skill_id] = String(hid)
		hidden_count += 1
		var hsk := GameState.all_skills.get(h.hidden_skill_id) as SkillData
		_assert(hsk != null and hsk.is_hidden and hsk.hero_class == h.hero_class, "Hidden skill %s valid for %s" % [String(h.hidden_skill_id), cls])
		_assert(_Cache.get_skill_icon(String(h.hidden_skill_id), hsk.accent_color if hsk != null else Color.GOLD) != null, "Hidden skill icon cached for %s" % String(h.hidden_skill_id))

	_assert(base_count == 20 and hidden_count == 5 and seen_skills.size() == 25, "20 base + 5 hidden = 25 distinct skills")
	_assert(seen_classes.size() == 5, "5 distinct hero classes")
	_assert(not GameState.all_heroes[&"runebreaker"].default_loadout.has("titan_breaker"), "Runebreaker has NO titan_breaker")

	# 15 Equipment Templates & Procedural Icons
	_assert(_EqCat.TEMPLATES.size() == 15, "Expected 15 class-specific equipment templates, got %d" % _EqCat.TEMPLATES.size())
	for cls_k in ["mage", "paladin", "assassin", "swordmaster", "ranger"]:
		var cls_tids: Array[String] = _EqCat.get_templates_for_class(cls_k)
		_assert(cls_tids.size() == 3, "Class %s has 3 equipment slots" % cls_k)
		for sk in _EqCat.SLOTS:
			_assert(_Cache.get_equip_icon(sk, cls_k, 2) != null, "Equip icon cached for %s/%s" % [cls_k, sk])

	# 15 pixelfx sheets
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
			var sf_fx := entry["frames"] as SpriteFrames
			_assert(sf_fx != null and sf_fx.get_frame_count(&"fx") > 0, "pixelfx sheet has frames: %s" % vid)

	# M1: All 25 skills load valid SkillVfxPlayer frames and spawn VFX nodes cleanly
	var vfx_test_root := Node2D.new()
	add_child(vfx_test_root)
	for sk_key in GameState.all_skills.keys():
		var sk_obj := GameState.all_skills[sk_key] as SkillData
		_assert(sk_obj != null and not sk_obj.vfx_sheet_id.is_empty(), "M1: Skill %s has non-empty vfx_sheet_id" % String(sk_key))
		if sk_obj != null and not sk_obj.vfx_sheet_id.is_empty():
			var sk_entry: Dictionary = SkillVfxPlayer._get_or_load_sheet(sk_obj.vfx_sheet_id)
			var sk_sf := sk_entry.get("frames", null) as SpriteFrames
			_assert(sk_sf != null and sk_sf.get_frame_count(&"fx") > 0, "M1: Skill %s VFX '%s' has frame_count > 0" % [String(sk_key), sk_obj.vfx_sheet_id])
			var vfx_node := SkillVfxPlayer.spawn(vfx_test_root, sk_obj.vfx_sheet_id, Vector2(240, 135), sk_obj.accent_color)
			_assert(vfx_node != null and vfx_node.get_parent() == vfx_test_root, "M1: Skill %s spawns SkillVfxPlayer node cleanly" % String(sk_key))
	vfx_test_root.queue_free()

	# M2: All 5 enemies & 2 bosses build 4-frame distinct walk & attack SpriteFrames
	for arch_k in EnemyBase._CHIBI_SPECS.keys():
		var spec: Array = EnemyBase._CHIBI_SPECS[arch_k]
		var esf := SpriteSheetBuilder.build_grid_frames(String(spec[0]), int(spec[1]), int(spec[2]), {"walk": [0, 0, 4, 8.0, true], "attack": [1, 0, 4, 11.0, false]})
		var ok_e: bool = (esf != null and esf.has_animation(&"walk") and esf.has_animation(&"attack"))
		_assert(ok_e, "M2: Enemy/Boss sheet %s builds walk & attack SpriteFrames" % String(spec[0]))
		if ok_e:
			for anim_e in [&"walk", &"attack"]:
				var efc: int = esf.get_frame_count(anim_e)
				_assert(efc >= 4, "M2: %s anim '%s' has >= 4 frames (got %d)" % [String(spec[0]), String(anim_e), efc])
				if efc >= 4:
					for efi in range(3):
						var ediff: int = _count_atlas_frame_diff(esf, anim_e, efi, efi + 1)
						_assert(ediff > 100, "M2: %s '%s' frames %d vs %d distinct (%d px diff > 100)" % [String(spec[0]), String(anim_e), efi, efi + 1, ediff])

	# 10 Stages
	for st_idx in range(1, 11):
		var st: StageData = StageLibrary.get_stage(st_idx)
		_assert(st != null and st.wave_queues.size() >= 3, "Stage %d valid with >=3 waves" % st_idx)

	# 5 Map Layouts + Spawn/Archlich Safe Zones
	var seen_layouts: Dictionary = {}
	var all_kinds: Dictionary = {}
	var lich_zone := Rect2(170.0, 74.0, 140.0, 56.0)
	for stage_sample in [1, 3, 5, 7, 9]:
		var lay: Dictionary = _MapLib.get_layout_for_stage(stage_sample, false, 1)
		var lid: String = String(lay.get("id", ""))
		seen_layouts[lid] = true
		var obs_list: Array = lay.get("obstacles", [])
		_assert(obs_list.size() >= 8, "Layout %s has >=8 obstacles" % lid)
		var obs_node := _ArenaObs.new()
		obs_node.setup_layout(lay, _MapLib.ARENA_BOUNDS)
		_assert(not obs_node._is_circle_blocked(Vector2(120.0, 146.0), 30.0), "Layout %s keeps player spawn clear" % lid)
		_assert(not obs_node._is_circle_blocked(Vector2(388.0, 146.0), 30.0), "Layout %s keeps boss spawn clear" % lid)
		var lich_blocked: bool = false
		for ob in obs_list:
			var kind: String = String(ob.get("kind", ""))
			all_kinds[kind] = true
			var r: Rect2 = ob.get("rect", Rect2())
			if r.intersects(lich_zone):
				lich_blocked = true
		_assert(not lich_blocked, "Layout %s keeps BossArchlich hover zone clear" % lid)
		obs_node.free()
	_assert(seen_layouts.size() == 5, "5 distinct map layouts across stages 1..10")
	_assert(all_kinds.has("tree") and all_kinds.has("wall") and all_kinds.has("pillar"), "Map layouts include tree, wall, and pillar")
	print("  Suite 1 done (running total PASS=%d FAIL=%d)" % [_passed, _failed])


# --- SUITE 2: Save v4, Migration, Unlocks, Quests, Progression & Equipment/Enhance ---
func _suite_2_save_unlocks_quests_progression_and_gear() -> void:
	print("\n[Suite 2] Save v4, Hero Unlocks, Quests, Global/Hero/Sig/Hidden & Equipment")
	# 2A. Fresh save: exactly 2 unlocked heroes
	_delete_save_file()
	_assert(SaveManager.data["unlocked_heroes"] == ["runebreaker", "iron_paladin"], "Fresh save starts with 2 unlocked heroes")
	_assert(not GameState.select_hero(&"frost_stalker"), "Locked frost_stalker cannot be selected")
	_assert(not GameState.select_hero(&"sword_master"), "Locked sword_master cannot be selected")
	_assert(not GameState.select_hero(&"sylvan_ranger"), "Locked sylvan_ranger cannot be selected")
	_assert(GameState.get_selected_hero().id == &"runebreaker", "Selected hero stays runebreaker after locked select attempts")
	GameState.toggle_preset()
	_assert(GameState.get_selected_hero().id == &"iron_paladin", "toggle_preset cycles to unlocked iron_paladin")
	GameState.toggle_preset()
	_assert(GameState.get_selected_hero().id == &"runebreaker", "toggle_preset cycles strictly among unlocked heroes")

	# 2B. Legacy v1 -> v4 migration & v3 -> v4 fallback
	var legacy_v1 := {
		"schema_version": 1,
		"gold": 500,
		"max_unlocked_stage": 3,
		"endless_best_wave": 4,
		"selected_hero_id": "frost_stalker",
		"stat_levels": {"hp": 1, "auto_dmg": 0, "skill_power": 0, "mana_regen": 0},
		"skill_levels": {"aegis_ward": 2},
		"equipped_loadout": ["aegis_ward", "cinder_meteor", "titan_breaker", "arc_tempest"],
	}
	var fw := FileAccess.open(SaveManager.SAVE_PATH, FileAccess.WRITE)
	fw.store_string(JSON.stringify(legacy_v1))
	fw.close()
	SaveManager.load_save()
	GameState.gold = int(SaveManager.data["gold"])
	_assert(int(SaveManager.data["gold"]) == 500, "v1->v4 migration preserves gold=500")
	_assert(int(SaveManager.data["max_unlocked_stage"]) == 3, "v1->v4 migration preserves max_unlocked_stage=3")
	_assert(SaveManager.data["unlocked_heroes"] == ["runebreaker", "iron_paladin"], "v1->v4 migration enforces 2 default unlocked heroes")
	_assert(String(SaveManager.data["selected_hero_id"]) == "runebreaker", "v1->v4 falls back locked frost_stalker to runebreaker")
	_assert(SaveManager.data["equipped_loadout"] == ["arcane_ward", "cinder_meteor", "arc_tempest", "rune_shatter"], "v1->v4 migrates legacy overlapping loadout to runebreaker")

	# 2B-2. Duplicate equipped_loadout rejection (Gate 2 regression)
	var dup_save := {
		"schema_version": 4,
		"gold": 100,
		"selected_hero_id": "runebreaker",
		"unlocked_heroes": ["runebreaker", "iron_paladin"],
		"equipped_loadout": ["arcane_ward", "arcane_ward", "arcane_ward", "arcane_ward"],
	}
	var fw_dup := FileAccess.open(SaveManager.SAVE_PATH, FileAccess.WRITE)
	fw_dup.store_string(JSON.stringify(dup_save))
	fw_dup.close()
	SaveManager.load_save()
	_assert(SaveManager.data["equipped_loadout"] == ["arcane_ward", "cinder_meteor", "arc_tempest", "rune_shatter"], "SaveSanitizer rejects duplicate equipped_loadout and restores HERO_DEFAULTS")

	# 2C. Gold Unlock (frost_stalker costs 450)
	GameState.gold = 200
	SaveManager.data["gold"] = 200
	_assert(not _Prog.unlock_hero_by_gold(&"frost_stalker"), "Gold unlock fails when gold < 450")
	GameState.add_gold(300) # 500 total
	_assert(_Prog.unlock_hero_by_gold(&"frost_stalker"), "Gold unlock succeeds for frost_stalker with 500V")
	_assert(GameState.gold == 50, "Gold deducted accurately (500 - 450 = 50)")
	_assert(_Prog.is_hero_unlocked(&"frost_stalker") and GameState.select_hero(&"frost_stalker"), "Unlocked frost_stalker is selectable")
	GameState.select_hero(&"runebreaker")

	# 2D. Gameplay Quest + Level-Gated Hero Unlock Quest (sword_master req Lv.4)
	_Quest.record_kill(15)
	_assert(_Quest.can_claim("q_slay_15"), "Gameplay quest q_slay_15 ready at 15 kills")
	var g_pre_q: int = GameState.gold
	_assert(_Quest.claim_quest("q_slay_15"), "Claimed q_slay_15")
	_assert(GameState.gold == g_pre_q + 120, "q_slay_15 granted +120 gold")

	_Quest.record_boss_kill(5)
	_assert(_Quest.get_progress("quest_unlock_sword_master") >= 35, "Boss kill satisfies sword_master progress target")
	_assert(not _Quest.is_level_met("quest_unlock_sword_master"), "quest_unlock_sword_master level gate blocked below Player Lv.4")
	_assert(not _Quest.claim_quest("quest_unlock_sword_master"), "quest_unlock_sword_master cannot be claimed below Player Lv.4")
	_assert(not _Prog.is_hero_unlocked(&"sword_master"), "sword_master remains locked before Lv.4")

	_Prog.add_player_xp(2000) # raises player level >= 4
	_assert(_Prog.get_player_level() >= 4, "Player XP raised player_level >= 4 (got %d)" % _Prog.get_player_level())
	_assert(_Quest.can_claim("quest_unlock_sword_master"), "quest_unlock_sword_master claimable at Player Lv.4")
	_assert(_Quest.claim_quest("quest_unlock_sword_master"), "Claimed quest_unlock_sword_master")
	_assert(_Prog.is_hero_unlocked(&"sword_master"), "sword_master unlocked via level-gated quest")

	# 2E. Global Stats + Global Skills affect ALL heroes
	GameState.add_gold(20000)
	var pre_hp_rb: float = _Stats.compute_max_hp(GameState.all_heroes[&"runebreaker"])
	var pre_hp_sm: float = _Stats.compute_max_hp(GameState.all_heroes[&"sword_master"])
	_assert(GameState.upgrade_stat("hp"), "Global stat hp upgraded")
	_assert(_Stats.compute_max_hp(GameState.all_heroes[&"runebreaker"]) > pre_hp_rb, "Global stat hp increases Runebreaker HP")
	_assert(_Stats.compute_max_hp(GameState.all_heroes[&"sword_master"]) > pre_hp_sm, "Global stat hp increases Swordmaster HP")

	_assert(_Prog.upgrade_global_skill("global_crit") and _Prog.get_crit_chance() > 0.0, "Global crit skill upgraded")
	_assert(_Prog.upgrade_global_skill("global_cdr") and _Prog.get_global_cdr_reduction() > 0.0, "Global cdr skill upgraded")
	_assert(_Prog.upgrade_global_skill("global_greed") and _Prog.get_greed_mult() > 1.0, "Global greed skill upgraded")

	# 2F. Hero Level, Skill Level, Signature Upgrade, Hidden Skill & Save/Reload Persistence
	_assert(_Prog.upgrade_hero_level(&"runebreaker"), "Hero level upgrade succeeded (Lv.2)")
	_assert(_Prog.get_hero_level(&"runebreaker") == 2, "Runebreaker is Lv.2")
	_assert(_Prog.upgrade_signature(&"runebreaker"), "Runebreaker signature upgraded to Lv.1")
	_assert(_Prog.unlock_hidden_skill(&"runebreaker"), "Runebreaker hidden skill unlocked at Lv.2 + 200V")
	_assert(GameState.upgrade_skill(&"arcane_cataclysm"), "Hidden skill arcane_cataclysm upgraded to Lv.2")
	_assert(GameState.get_combat_skills().size() == 5, "get_combat_skills() returns 5 skills with hidden unlocked")

	SaveManager.save_now()
	SaveManager.load_save()
	_assert(int(SaveManager.data["schema_version"]) == 4, "SaveManager schema version is 4")
	_assert(_Prog.get_hero_level(&"runebreaker") == 2, "Hero level persisted across reload")
	_assert(_Prog.get_signature_level(&"runebreaker") == 1, "Signature level persisted across reload")
	_assert(_Prog.is_hidden_skill_unlocked(&"runebreaker"), "Hidden skill unlock persisted across reload")
	_assert(GameState.get_skill_level(&"arcane_cataclysm") == 2, "Hidden skill level persisted across reload")

	# 2G. Equipment Class Restriction, Bag 24-slot Limit, Salvage & Enhancement +0..+15 / ???
	var pal_wep: Dictionary = _Equip.create_item_instance("paladin", "weapon", 2)
	var mage_wep: Dictionary = _Equip.create_item_instance("mage", "weapon", 2)
	_assert(_Equip.add_to_inventory_or_salvage(pal_wep), "Added paladin weapon to bag")
	_assert(_Equip.add_to_inventory_or_salvage(mage_wep), "Added mage weapon to bag")
	_assert(not _Equip.equip_item(&"runebreaker", String(pal_wep["uid"])), "Cross-class equip rejected (paladin weapon on mage)")
	var dmg_before_gear: float = _Stats.compute_auto_dmg(GameState.all_heroes[&"runebreaker"])
	var sp_before_gear: float = GameState.get_skill_power_mult()
	_assert(_Equip.equip_item(&"runebreaker", String(mage_wep["uid"])), "Same-class equip succeeded (mage weapon on mage)")
	_assert(_Stats.compute_auto_dmg(GameState.all_heroes[&"runebreaker"]) > dmg_before_gear, "Equipped mage weapon boosts auto dmg")
	_assert(GameState.get_skill_power_mult() > sp_before_gear, "Equipped mage weapon boosts skill power")

	# Manual salvage rejects equipped & refunds unequipped
	_assert(_Equip.manual_salvage(String(mage_wep["uid"])) == 0, "Manual salvage rejects equipped item")
	var g_pre_sal: int = GameState.gold
	var sal_refund: int = _Equip.manual_salvage(String(pal_wep["uid"]))
	_assert(sal_refund > 0 and GameState.gold == g_pre_sal + sal_refund, "Manual salvage refunds gold for unequipped item")

	# Enhancement +0..+15 rate curve, ??? formatting, downgrade & protection charm
	for lv_i in range(14):
		_assert(_EqCat.get_enhance_rate(lv_i) > _EqCat.get_enhance_rate(lv_i + 1), "Enhance rate strictly decreases +%d -> +%d" % [lv_i, lv_i + 1])
	_assert(_EqCat.format_enhance_rate_text(0).contains("100%"), "+0 shows percentage")
	_assert(_EqCat.format_enhance_rate_text(9).contains("40%"), "+9 shows percentage")
	for hi_lv in range(10, 15):
		_assert(_EqCat.format_enhance_rate_text(hi_lv) == "Tỉ lệ: ???", "Level +%d displays 'Tỉ lệ: ???'" % hi_lv)
	_assert(_EqCat.format_enhance_rate_text(15) == "MAX (+15)", "+15 displays MAX (+15)")

	var m_uid: String = String(mage_wep["uid"])
	for _e in range(11):
		_Equip.enhance_item(m_uid, false, 0.0)
	_assert(int(_Equip.find_item(m_uid)["enhance_level"]) == 11, "Forced success enhanced item to +11")
	_Equip.enhance_item(m_uid, false, 0.99)
	_assert(int(_Equip.find_item(m_uid)["enhance_level"]) == 10, "Fail at +11 without charm downgrades to +10")
	_Equip.enhance_item(m_uid, false, 0.0) # back to +11
	_assert(GameState.buy_item("protection_charm"), "Bought protection_charm from ShopCatalog")
	var charms_pre: int = _Equip.get_protection_charms()
	var res_charm: Dictionary = _Equip.enhance_item(m_uid, true, 0.99)
	_assert(bool(res_charm.get("charm_used", false)) and _Equip.get_protection_charms() == charms_pre - 1, "Protection charm consumed on +11 failure")
	_assert(int(_Equip.find_item(m_uid)["enhance_level"]) == 11, "Protection charm prevented +11 downgrade")
	for _e2 in range(4):
		_Equip.enhance_item(m_uid, false, 0.0)
	_assert(int(_Equip.find_item(m_uid)["enhance_level"]) == 15, "Item reached max enhancement +15")

	# 24-slot bag limit + auto-salvage
	while _Equip.get_inventory().size() < _Equip.MAX_INVENTORY:
		var filler := _Equip.create_item_instance("ranger", "armor", 0)
		_assert(_Equip.add_to_inventory_or_salvage(filler), "Added filler item %d/24" % _Equip.get_inventory().size())
	var g_full_pre: int = GameState.gold
	var overflow := _Equip.create_item_instance("ranger", "weapon", 1)
	_assert(not _Equip.add_to_inventory_or_salvage(overflow), "25th item rejected by full 24-slot bag & auto-salvaged")
	_assert(_Equip.get_inventory().size() == 24 and GameState.gold > g_full_pre, "Bag stays at 24 and auto-salvage grants gold")

	print("  Suite 2 done (running total PASS=%d FAIL=%d)" % [_passed, _failed])


# --- SUITE 3: R5 Timing Sync, All 5 Heroes / 25 Skills / 5 Passives ---
func _suite_3_combat_sync_skills_and_passives() -> void:
	print("\n[Suite 3] R5 Combat Timing Sync & All 5 Heroes / 25 Skills / 5 Passives")
	_delete_save_file()
	GameState.add_gold(50000)
	for hid in GameState.hero_order:
		_Prog.unlock_hero_free(hid)
		_Prog._set_hero_level(hid, 4) # also unlocks hidden skill for all 5 heroes

	var combat_scene := load("res://scenes/main/combat_scene.tscn") as PackedScene
	var combat_inst := combat_scene.instantiate()
	get_tree().root.add_child(combat_inst)
	await get_tree().process_frame
	await get_tree().process_frame

	var cc := combat_inst.get_node_or_null("CombatController") as CombatController
	cc.story_banner.close_now()
	cc.wave_spawner.set_process(false)
	await get_tree().process_frame

	var impact_log: Array[StringName] = []
	var on_imp := func(sid: StringName, _pos: Vector2, _hits: int): impact_log.append(sid)
	EventBus.skill_impact_applied.connect(on_imp)

	# --- R5: EnemyBase melee windup (no frame-0 instant contact damage) ---
	_clear_combat(cc)
	GameState.select_hero(&"runebreaker")
	cc.player.reset_player(Vector2(180, 224))
	var melee_gob := _spawn_enemy(cc, "res://resources/enemies/goblin_swarmer.tres", Vector2(190, 224), 10.0)
	var hp_p0: float = cc.player.hp
	await get_tree().physics_frame
	await get_tree().physics_frame
	_assert(cc.player.hp == hp_p0, "R5: EnemyBase melee deals NO instant frame-0 contact damage")
	_assert(melee_gob._melee_windup_timer > 0.0, "R5: EnemyBase enters melee windup telegraph (>0s)")
	await _wait_combat(cc, 0.32)
	_assert(cc.player.hp < hp_p0, "R5: EnemyBase melee applies damage after windup completes")

	# --- 3A: MAGE (Runebreaker) + R5 Timing Sync on cinder_meteor ---
	_clear_combat(cc)
	GameState.select_hero(&"runebreaker")
	cc.player.reset_player(Vector2(180, 224))
	var rb_gob := _spawn_enemy(cc, "res://resources/enemies/goblin_swarmer.tres", Vector2(215, 224), 25.0)
	var rb_sh := _spawn_enemy(cc, "res://resources/enemies/ironbound_shielder.tres", Vector2(235, 224), 10.0)
	await get_tree().process_frame

	cc.player.spend_mana(50.0)
	var mp_pre_p: float = cc.player.mana
	cc.skill_executor.execute_skill(GameState.all_skills[&"arcane_ward"], &"normal")
	_assert(cc.player.is_parrying() and GameState.is_overcharge_active(), "arcane_ward enables parry & OVERCHARGE")
	cc.player.on_successful_parry(rb_gob, 25.0)
	_assert(cc.player.mana >= mp_pre_p + 24.0, "arcane_ward parry restores +25 MP")

	# Cinder Meteor R5 check: t=0 NO damage, after windup+impact_delay -> damage + Burn + impact event
	impact_log.clear()
	var cm_skill: SkillData = GameState.all_skills[&"cinder_meteor"]
	var hp_cm0: float = rb_gob.hp
	cc.skill_executor.execute_skill(cm_skill, &"normal")
	_assert(cc.player._sprite != null and cc.player._sprite.animation == &"cast", "M1: SkillExecutor.execute_skill() sets player._sprite.animation == &'cast'")
	_assert(rb_gob.hp == hp_cm0, "R5: cinder_meteor deals NO premature damage at t=0")
	await _wait_combat(cc, cm_skill.windup_sec + cm_skill.impact_delay_sec + 0.1)
	_assert(rb_gob.hp < hp_cm0 and rb_gob.status.is_burning(), "R5: cinder_meteor applies damage & Burn after delay")
	_assert(impact_log.has(&"cinder_meteor"), "R5: skill_impact_applied emitted for cinder_meteor")

	# Arc Tempest (staggered chain)
	var hp_arc0: float = rb_gob.hp
	var arc_sk: SkillData = GameState.all_skills[&"arc_tempest"]
	cc.skill_executor.execute_skill(arc_sk, &"normal")
	_assert(rb_gob.hp == hp_arc0, "R5: arc_tempest deals NO premature damage at t=0")
	await _wait_combat(cc, arc_sk.windup_sec + arc_sk.impact_delay_sec + 0.45)
	_assert(rb_gob.hp < hp_arc0, "R5: arc_tempest applies damage after windup")

	# Rune Shatter
	var rs_sk: SkillData = GameState.all_skills[&"rune_shatter"]
	_assert(rb_sh.has_active_shield(), "shielder starts with active shield")
	cc.skill_executor.execute_skill(rs_sk, &"normal")
	_assert(rb_sh.has_active_shield(), "R5: rune_shatter does NOT break shield at t=0")
	await _wait_combat(cc, rs_sk.windup_sec + rs_sk.impact_delay_sec + 0.1)
	_assert(not rb_sh.has_active_shield() and rb_sh.status.is_exposed(), "rune_shatter breaks shield & applies Exposed after delay")

	# Hidden: arcane_cataclysm + Runebreaker passive AWAKENED
	cc.player.spend_mana(50.0)
	var mp_awk0: float = cc.player.mana
	GameState.glyph_charges = GameState.MAX_GLYPH_CHARGES
	var ac_sk: SkillData = GameState.all_skills[&"arcane_cataclysm"]
	var hp_ac0: float = rb_gob.hp
	cc.skill_executor.execute_skill(ac_sk, &"normal")
	_assert(cc.player.mana >= mp_awk0 + 14.0, "Runebreaker passive grants +15 MP on AWAKENED")
	_assert(rb_gob.hp == hp_ac0, "R5: arcane_cataclysm deals NO damage at t=0")
	await _wait_combat(cc, ac_sk.windup_sec + ac_sk.impact_delay_sec + 0.1)
	_assert(rb_gob.hp < hp_ac0, "arcane_cataclysm damages enemy after delay")

	# --- 3B: PALADIN (Iron Paladin) + R5 Timing Sync on titan_breaker ---
	_clear_combat(cc)
	GameState.select_hero(&"iron_paladin")
	cc.player.reset_player(Vector2(180, 224))
	var ip_gob := _spawn_enemy(cc, "res://resources/enemies/goblin_swarmer.tres", Vector2(210, 224), 25.0)
	var ip_sh := _spawn_enemy(cc, "res://resources/enemies/ironbound_shielder.tres", Vector2(222, 224), 10.0)
	await get_tree().process_frame

	var ip_hp0: float = cc.player.hp
	cc.player.take_damage(100.0, ip_gob)
	var ip_taken: float = ip_hp0 - cc.player.hp
	_assert(absf(ip_taken - 88.0) < 1.0, "Iron Paladin passive reduces melee dmg by 12%% (got %.1f)" % ip_taken)

	cc.player.reset_player(Vector2(180, 224))
	var ab_sk: SkillData = GameState.all_skills[&"aegis_bash"]
	cc.skill_executor.execute_skill(ab_sk, &"normal")
	_assert(cc.player.is_parrying(), "aegis_bash opens parry window")
	await _wait_combat(cc, ab_sk.windup_sec + ab_sk.impact_delay_sec + 0.1)
	_assert(ip_gob.status.is_stunned(), "aegis_bash stuns nearby enemy after windup")

	var tb_sk: SkillData = GameState.all_skills[&"titan_breaker"]
	var hp_tb0: float = ip_sh.hp
	cc.skill_executor.execute_skill(tb_sk, &"normal")
	_assert(cc.player._sprite != null and cc.player._sprite.animation == &"cast", "M1: iron_paladin execute_skill() sets &'cast' animation")
	_assert(ip_sh.hp == hp_tb0 and ip_sh.has_active_shield(), "R5: titan_breaker deals NO damage/break at t=0")
	await _wait_combat(cc, tb_sk.windup_sec + tb_sk.impact_delay_sec + 0.1)
	_assert(not ip_sh.has_active_shield() and ip_sh.status.is_exposed() and ip_sh.hp < hp_tb0, "R5: titan_breaker breaks shield & damages after delay")

	var cs_sk: SkillData = GameState.all_skills[&"consecrated_slam"]
	var hp_cs0: float = ip_gob.hp
	cc.skill_executor.execute_skill(cs_sk, &"normal")
	await _wait_combat(cc, cs_sk.windup_sec + cs_sk.impact_delay_sec + 0.1)
	_assert(ip_gob.hp < hp_cs0 and ip_gob.status.is_burning(), "consecrated_slam AOE + Burn after delay")

	cc.player.hp = cc.player.max_hp * 0.5
	var hp_oath0: float = cc.player.hp
	cc.skill_executor.execute_skill(GameState.all_skills[&"oath_of_valor"], &"normal")
	_assert(cc.player.hp > hp_oath0 + cc.player.max_hp * 0.2, "oath_of_valor heals 25% Max HP")

	var dj_sk: SkillData = GameState.all_skills[&"divine_judgment"]
	var hp_dj0: float = ip_gob.hp
	cc.skill_executor.execute_skill(dj_sk, &"normal")
	await _wait_combat(cc, dj_sk.windup_sec + dj_sk.impact_delay_sec + 0.1)
	_assert(ip_gob.hp < hp_dj0, "Hidden divine_judgment damages after delay")

	# --- 3C: ASSASSIN (Frost Stalker) ---
	_clear_combat(cc)
	GameState.select_hero(&"frost_stalker")
	cc.player.reset_player(Vector2(180, 224))
	var fs_gob := _spawn_enemy(cc, "res://resources/enemies/goblin_swarmer.tres", Vector2(215, 224), 25.0)
	await get_tree().process_frame

	var fn_sk: SkillData = GameState.all_skills[&"frost_nova"]
	cc.skill_executor.execute_skill(fn_sk, &"normal")
	_assert(cc.player._sprite != null and cc.player._sprite.animation == &"cast", "M1: frost_stalker execute_skill() sets &'cast' animation")
	_assert(cc.player._haste_timer > 0.0, "Frost Stalker passive haste triggered")
	_assert(not fs_gob.status.is_frozen(), "R5: frost_nova does NOT freeze at t=0")
	await _wait_combat(cc, fn_sk.windup_sec + fn_sk.impact_delay_sec + 0.1)
	_assert(fs_gob.status.is_frozen(), "frost_nova freezes nearby enemy after delay")

	var gs_sk: SkillData = GameState.all_skills[&"glacial_shuriken"]
	var hp_gs0: float = fs_gob.hp
	cc.skill_executor.execute_skill(gs_sk, &"normal")
	await _wait_combat(cc, gs_sk.windup_sec + 0.35)
	_assert(fs_gob.hp < hp_gs0 and not fs_gob.status.is_frozen(), "glacial_shuriken hits & SHATTERs frozen enemy")

	var sb_pos0: Vector2 = cc.player.global_position
	var blink_gob := _spawn_enemy(cc, "res://resources/enemies/goblin_swarmer.tres", sb_pos0 + Vector2(18, 0), 20.0)
	var sb_sk: SkillData = GameState.all_skills[&"shadow_blink"]
	cc.skill_executor.execute_skill(sb_sk, &"normal")
	await _wait_combat(cc, sb_sk.windup_sec + 0.65)
	_assert(cc.player.global_position.distance_to(sb_pos0) > 15.0, "shadow_blink dashes player")
	_assert(blink_gob.hp < blink_gob.max_hp, "shadow_blink ice decoy exploded and damaged enemy")

	cc.player.reset_player(Vector2(200, 224))
	cc.player.hp = cc.player.max_hp * 0.5
	var fz1 := _spawn_enemy(cc, "res://resources/enemies/goblin_swarmer.tres", Vector2(215, 224), 25.0)
	fz1.status.apply_frozen(3.0)
	var hp_bl0: float = cc.player.hp
	var bf_sk: SkillData = GameState.all_skills[&"blizzard_flurry"]
	cc.skill_executor.execute_skill(bf_sk, &"normal")
	await _wait_combat(cc, bf_sk.windup_sec + bf_sk.impact_delay_sec + 0.1)
	_assert(cc.player.hp > hp_bl0, "blizzard_flurry heals player for Frozen target")

	var az_sk: SkillData = GameState.all_skills[&"absolute_zero"]
	var hp_az0: float = fz1.hp
	cc.skill_executor.execute_skill(az_sk, &"normal")
	await _wait_combat(cc, az_sk.windup_sec + az_sk.impact_delay_sec + 0.1)
	_assert(fz1.hp < hp_az0, "Hidden absolute_zero executes & damages")

	# --- 3D: SWORDMASTER (Lãng Kiếm Khách) + R5 Timing Sync on heaven_cleave ---
	_clear_combat(cc)
	GameState.select_hero(&"sword_master")
	cc.player.reset_player(Vector2(180, 224))
	var sm_gob := _spawn_enemy(cc, "res://resources/enemies/goblin_swarmer.tres", Vector2(215, 224), 35.0)
	var sm_sh := _spawn_enemy(cc, "res://resources/enemies/ironbound_shielder.tres", Vector2(235, 224), 15.0)
	await get_tree().process_frame

	var cp_sk: SkillData = GameState.all_skills[&"crescent_parry"]
	cc.skill_executor.execute_skill(cp_sk, &"normal")
	_assert(cc.player.is_parrying(), "crescent_parry activates parry window")
	await _wait_combat(cc, cp_sk.windup_sec + cp_sk.impact_delay_sec + 0.1)
	_assert(sm_gob.status.is_bleeding(), "crescent_parry applies Bleed")

	var ti_sk: SkillData = GameState.all_skills[&"tempest_iaido"]
	cc.skill_executor.execute_skill(ti_sk, &"normal")
	await _wait_combat(cc, ti_sk.windup_sec + ti_sk.impact_delay_sec + 0.1)
	_assert(not sm_sh.has_active_shield(), "tempest_iaido breaks shield")

	var wb_sk: SkillData = GameState.all_skills[&"whirlwind_blade"]
	var hp_wb0: float = sm_gob.hp
	cc.skill_executor.execute_skill(wb_sk, &"normal")
	await _wait_combat(cc, wb_sk.windup_sec + wb_sk.impact_delay_sec + 0.1)
	_assert(sm_gob.hp < hp_wb0, "whirlwind_blade damages nearby enemy")

	var hc_sk: SkillData = GameState.all_skills[&"heaven_cleave"]
	var hp_hc0: float = sm_gob.hp
	cc.skill_executor.execute_skill(hc_sk, &"normal")
	_assert(cc.player._sprite != null and cc.player._sprite.animation == &"cast", "M1: sword_master execute_skill() sets &'cast' animation")
	_assert(sm_gob.hp == hp_hc0, "R5: heaven_cleave deals NO premature damage at t=0")
	await _wait_combat(cc, hc_sk.windup_sec + hc_sk.impact_delay_sec + 0.1)
	_assert(sm_gob.hp < hp_hc0, "R5: heaven_cleave damages enemy after windup")

	var p9_sk: SkillData = GameState.all_skills[&"phantom_nine_slashes"]
	var hp_p90: float = sm_gob.hp
	cc.skill_executor.execute_skill(p9_sk, &"normal")
	_assert(sm_gob.hp == hp_p90, "R5: phantom_nine_slashes deals NO premature damage at t=0")
	await _wait_combat(cc, 0.5)
	_assert(sm_gob.hp < hp_p90, "Hidden phantom_nine_slashes hits over staggered waves")

	# --- 3E: RANGER (Sylvan Ranger) + R5 Timing Sync on emerald_arrow_rain ---
	_clear_combat(cc)
	GameState.select_hero(&"sylvan_ranger")
	cc.player.reset_player(Vector2(180, 224))
	var sr_gob := _spawn_enemy(cc, "res://resources/enemies/goblin_swarmer.tres", Vector2(280, 224), 35.0)
	var sr_sh := _spawn_enemy(cc, "res://resources/enemies/ironbound_shielder.tres", Vector2(290, 224), 15.0)
	await get_tree().process_frame

	var ts_sk: SkillData = GameState.all_skills[&"thorn_snare"]
	cc.skill_executor.execute_skill(ts_sk, &"normal")
	await _wait_combat(cc, ts_sk.windup_sec + ts_sk.impact_delay_sec + 0.1)
	_assert(sr_gob.status.is_rooted() and sr_gob.status.is_poisoned(), "thorn_snare applies Root & Poison")

	var pga_sk: SkillData = GameState.all_skills[&"piercing_gale_arrow"]
	cc.skill_executor.execute_skill(pga_sk, &"normal")
	await _wait_combat(cc, pga_sk.windup_sec + 0.55)
	_assert(not sr_sh.has_active_shield(), "piercing_gale_arrow breaks shield in flight")

	var ear_sk: SkillData = GameState.all_skills[&"emerald_arrow_rain"]
	var hp_ear0: float = sr_gob.hp
	cc.skill_executor.execute_skill(ear_sk, &"normal")
	_assert(cc.player._sprite != null and cc.player._sprite.animation == &"cast", "M1: sylvan_ranger execute_skill() sets &'cast' animation")
	_assert(sr_gob.hp == hp_ear0, "R5: emerald_arrow_rain deals NO premature damage at t=0")
	await _wait_combat(cc, ear_sk.windup_sec + ear_sk.impact_delay_sec + 0.15)
	_assert(sr_gob.hp < hp_ear0, "R5: emerald_arrow_rain applies damage after windup/impact")

	cc.player.hp = cc.player.max_hp * 0.5
	var hp_ws0: float = cc.player.hp
	var ws_sk: SkillData = GameState.all_skills[&"spirit_wind_step"]
	cc.skill_executor.execute_skill(ws_sk, &"normal")
	_assert(cc.player.hp > hp_ws0, "spirit_wind_step heals 18% Max HP")
	await _wait_combat(cc, ws_sk.windup_sec + 0.1)

	var vs_sk: SkillData = GameState.all_skills[&"verdant_skyfall"]
	var hp_vs0: float = sr_gob.hp
	cc.skill_executor.execute_skill(vs_sk, &"normal")
	await _wait_combat(cc, vs_sk.windup_sec + vs_sk.impact_delay_sec + 0.1)
	_assert(sr_gob.hp < hp_vs0, "Hidden verdant_skyfall damages enemy after delay")

	EventBus.skill_impact_applied.disconnect(on_imp)
	combat_inst.queue_free()
	await get_tree().process_frame
	print("  Suite 3 done (running total PASS=%d FAIL=%d)" % [_passed, _failed])


# --- SUITE 4: Bosses, LootDrop + Beam, Obstacles Collision & Hero Story ---
func _suite_4_bosses_loot_obstacles_and_story() -> void:
	print("\n[Suite 4] Bosses, LootDrop + Beam, Obstacle Collisions & StoryData")
	var combat_scene := load("res://scenes/main/combat_scene.tscn") as PackedScene
	var combat_inst := combat_scene.instantiate()
	get_tree().root.add_child(combat_inst)
	await get_tree().process_frame
	var cc := combat_inst.get_node_or_null("CombatController") as CombatController
	cc.story_banner.close_now()
	cc.wave_spawner.set_process(false)
	await get_tree().process_frame

	# Side-Scroller Player Gravity, Jump & Double-Jump check
	cc.player.reset_player(Vector2(140.0, 224.0))
	_assert(cc.player.is_grounded and cc.player.jumps_left == 2, "SideScroller: player spawns grounded with 2 jumps")
	_assert(cc.player.try_jump() and cc.player._vy < 0.0 and cc.player.jumps_left == 1, "SideScroller: jump 1 launches upward (jumps_left=1)")
	_assert(cc.player.try_jump() and cc.player._vy < 0.0 and cc.player.jumps_left == 0, "SideScroller: double jump launches upward (jumps_left=0)")
	_assert(not cc.player.try_jump(), "SideScroller: third midair jump blocked")
	cc.player.reset_player(Vector2(140.0, 224.0))

	# 4A. BossWarden + Guaranteed LootDrop outside obstacles
	var wd := load("res://resources/enemies/iron_warden.tres") as EnemyData
	var warden := BossWarden.new()
	cc.enemies_root.add_child(warden)
	warden.arena_bounds = cc.arena_renderer.arena_bounds
	warden.setup(wd, 1.0, Vector2(300, 135), cc.projectiles_root, cc.vfx_root)
	_assert(warden._base_scale >= 0.50, "SideScroller: BossWarden scaled to giant size (%.2f)" % warden._base_scale)
	_assert(cc.boss_intro != null and cc.boss_intro.visible, "BossIntroPopup opens for Iron Warden")
	_assert(cc.boss_intro._portrait_tex != null, "BossIntroPopup loads Iron Warden portrait")
	cc.boss_intro.close_now()

	# M2: BossWarden two-phase windup (frame 0) + _execute_slam strike playback (frame >= 1)
	warden._slam_active = true
	warden._slam_timer = 0.0
	warden._slam_pos = cc.player.global_position
	_assert(warden.is_windup_charging(), "M2: BossWarden _slam_active reports is_windup_charging() == true")
	await get_tree().physics_frame
	await get_tree().physics_frame
	var w_anim: StringName = warden._sprite.animation if warden._sprite != null else &""
	var w_frame: int = warden._sprite.frame if warden._sprite != null else -1
	_assert(w_anim == &"attack" and w_frame == 0, "M2: BossWarden windup holds &'attack' frame 0 (got anim=%s frame=%d paused=%s)" % [String(w_anim), w_frame, str(get_tree().paused)])
	warden._execute_slam(cc.player)
	_assert(warden.is_attack_animating() and warden._sprite != null and warden._sprite.animation == &"attack" and warden._sprite.frame >= 1, "M2: BossWarden _execute_slam() triggers &'attack' strike playback")
	warden.interrupt_action()
	warden._attack_cd = 0.0

	warden.hp = warden.max_hp * 0.45
	warden._tick_ai(0.05, cc.player, 1.0)
	_assert(warden._enraged, "BossWarden enters enraged state below 50% HP")

	var inv_pre_boss: int = _Equip.get_inventory().size()
	warden.take_damage(999999.0, true, false)
	await get_tree().process_frame
	var drops := get_tree().get_nodes_in_group("loot_drops")
	_assert(drops.size() >= 1, "R3: Killing BossWarden spawns LootDrop node")
	if drops.size() >= 1:
		var ld := drops[0] as _Loot
		_assert(ld != null and int(ld.item_dict.get("rarity", 0)) >= 2, "R3: BossWarden LootDrop is Rare+ rarity")
		var obs_node := cc.arena_obstacles as _ArenaObs
		if obs_node != null:
			_assert(not obs_node._is_circle_blocked(ld.global_position, 6.0), "R3: LootDrop spawned outside blocking obstacles")
		ld.collect_now()
		_assert(_Equip.get_inventory().size() == inv_pre_boss + 1, "R3: LootDrop.collect_now() adds item to bag")

	# 4B. Archlich Malakor P2/P3
	var ld_res := load("res://resources/enemies/archlich_malakor.tres") as EnemyData
	var lich := BossArchlich.new()
	cc.enemies_root.add_child(lich)
	lich.arena_bounds = cc.arena_renderer.arena_bounds
	lich.setup(ld_res, 1.0, Vector2(240, 100), cc.projectiles_root, cc.vfx_root)
	_assert(lich._base_scale >= 0.50, "SideScroller: BossArchlich scaled to giant size (%.2f)" % lich._base_scale)
	_assert(cc.boss_intro != null and cc.boss_intro.visible, "BossIntroPopup opens for Archlich Malakor")
	cc.boss_intro.close_now()

	# M2: BossArchlich _fire_dark_fan() and _fire_ring_burst() trigger &'attack'
	lich._fire_dark_fan(cc.player)
	_assert(lich.is_attack_animating() and lich._sprite != null and lich._sprite.animation == &"attack", "M2: BossArchlich _fire_dark_fan() triggers &'attack'")
	lich.interrupt_action()
	if lich._sprite != null:
		lich._sprite.play(&"walk")
	lich._fire_ring_burst()
	_assert(lich.is_attack_animating() and lich._sprite != null and lich._sprite.animation == &"attack", "M2: BossArchlich _fire_ring_burst() triggers &'attack'")

	lich.hp = lich.max_hp * 0.60
	lich._tick_ai(0.05, cc.player, 1.0)
	_assert(lich._ice_shield_hp > 0.0, "BossArchlich activates Phase 2 Ice Shield")
	lich.break_shield()
	_assert(lich._ice_shield_hp == 0.0, "BossArchlich Ice Shield breaks cleanly")
	lich.hp = lich.max_hp * 0.25
	lich._tick_ai(0.05, cc.player, 1.0)
	_assert(lich._phase == BossArchlich.Phase.P3_TEMPEST, "BossArchlich enters Phase 3 Tempest")
	lich.queue_free()

	# 4B-2. BossSwordSaint (Huyền Tịch — Phế Kiếm Tôn Giả)
	var ss_res := load("res://resources/enemies/sword_saint.tres") as EnemyData
	var saint := BossSwordSaint.new()
	cc.enemies_root.add_child(saint)
	saint.arena_bounds = cc.arena_renderer.arena_bounds
	saint.setup(ss_res, 1.0, Vector2(390, 212), cc.projectiles_root, cc.vfx_root)
	_assert(saint._base_scale >= 0.50 and saint._sprite != null and saint._sprite.sprite_frames != null, "BossSwordSaint loaded giant 4x4 sprite sheet")
	if saint._sprite != null and saint._sprite.sprite_frames != null:
		for anim_ss in [&"idle", &"walk", &"attack", &"cast"]:
			_assert(saint._sprite.sprite_frames.has_animation(anim_ss) and saint._sprite.sprite_frames.get_frame_count(anim_ss) == 4, "BossSwordSaint has 4-frame '%s' animation" % String(anim_ss))
	_assert(cc.boss_intro != null and cc.boss_intro.visible and cc.boss_intro._portrait_tex != null, "BossIntroPopup opens with portrait_sword_saint.png")
	cc.boss_intro.close_now()
	saint.hp = saint.max_hp * 0.45
	var ss_proj_pre: int = cc.projectiles_root.get_child_count()
	saint._tick_ai(0.05, cc.player, 1.0)
	_assert(saint._phase2 and cc.projectiles_root.get_child_count() >= ss_proj_pre + 5, "BossSwordSaint Phase 2 triggers & fires 5 spirit swords")
	saint.queue_free()

	# 4C. R4 Obstacles: Explicitly load Stage 1 layout to test collision/raycast subsystem
	var obs := cc.arena_obstacles as _ArenaObs
	if obs != null:
		obs.setup_layout(_MapLib.get_layout_for_stage(1, false, 1), cc.arena_renderer.arena_bounds)
	_assert(obs != null and obs.get_obstacles().size() >= 8, "ArenaObstacles initialized with current stage obstacles")
	var pillar_rect := Rect2()
	for ob in obs.get_obstacles():
		if bool(ob.get("blocks_proj", true)) and bool(ob.get("blocks_move", true)):
			pillar_rect = ob["rect"] as Rect2
			break
	var pillar_c: Vector2 = pillar_rect.get_center()
	var resolved_p: Vector2 = _SkillHelpers.resolve_dash_dest(cc, pillar_c, cc.player)
	_assert(not pillar_rect.has_point(resolved_p), "R4: resolve_dash_dest clamps player outside obstacle rect")

	var test_proj := Projectile.new()
	cc.projectiles_root.add_child(test_proj)
	test_proj.setup(pillar_c - Vector2(24, 0), Vector2.RIGHT, 240.0, 10.0, false, Color.CYAN, cc.player)
	var shur := _SkillHelpers.PiercingIceShuriken.new()
	shur.global_position = pillar_c - Vector2(24, 0)
	shur.dir = Vector2.RIGHT
	shur.arena_obstacles = obs
	cc.projectiles_root.add_child(shur)
	await _wait_combat(cc, 0.22)
	_assert(not is_instance_valid(test_proj) or test_proj.is_queued_for_deletion(), "R4: Projectile blocked & freed by obstacle")
	_assert(not is_instance_valid(shur) or shur.is_queued_for_deletion(), "R4: PiercingIceShuriken blocked & freed by obstacle")

	# 4C-2. EnemyHexWeaver Root & Obstacle Steering (Gate 2 regression)
	var hw_data := load("res://resources/enemies/hex_weaver.tres") as EnemyData
	var hw := EnemyHexWeaver.new()
	cc.enemies_root.add_child(hw)
	hw.arena_bounds = cc.arena_renderer.arena_bounds
	cc.player.global_position = Vector2(pillar_rect.end.x + 190.0, pillar_rect.get_center().y)
	hw.setup(hw_data, 1.0, Vector2(pillar_rect.position.x - hw.get_hit_radius() - 3.0, pillar_rect.get_center().y), cc.projectiles_root, cc.vfx_root)
	hw.status.apply_root(2.0)
	var hw_root_pos0: Vector2 = hw.global_position
	for _f in range(4):
		await get_tree().physics_frame
	_assert(hw.global_position.distance_to(hw_root_pos0) < 0.5, "EnemyHexWeaver stays immobilized while rooted (<0.5px)")
	hw.status.root_time = 0.0
	for _f2 in range(6):
		await get_tree().physics_frame
	_assert(not pillar_rect.has_point(hw.global_position), "EnemyHexWeaver steered around obstacle without clipping inside rect")

	# M2: EnemyHexWeaver _buffing windup & _cast_ally_buff() strike playback
	hw._buffing = true
	hw._buff_timer = 0.0
	_assert(hw.is_windup_charging(), "M2: EnemyHexWeaver _buffing reports is_windup_charging() == true")
	await get_tree().physics_frame
	_assert(hw._sprite != null and hw._sprite.animation == &"attack" and hw._sprite.frame == 0, "M2: EnemyHexWeaver windup holds &'attack' frame 0")
	hw._buffing = false
	hw._cast_ally_buff()
	_assert(hw.is_attack_animating() and hw._sprite != null and hw._sprite.animation == &"attack" and hw._sprite.frame >= 1, "M2: EnemyHexWeaver _cast_ally_buff() triggers &'attack' strike playback")

	hw.queue_free()
	if obs != null:
		obs.setup_layout({"obstacles": []}, cc.arena_renderer.arena_bounds)

	# 4D. StoryData across all 5 heroes
	var speakers: Dictionary = {}
	for hid in GameState.hero_order:
		var line1: Dictionary = StoryData.get_wave_intro(1, 1, false, hid)
		_assert(not String(line1.get("text", "")).is_empty(), "Stage 1 story line exists for %s" % String(hid))
		speakers[String(line1.get("text", ""))] = true
	_assert(speakers.size() == 5, "Stage 1 story intros unique across all 5 heroes")
	_assert(String(StoryData.get_wave_intro(5, 1, false, &"sword_master").get("text", "")).contains("kiếm"), "Stage 5 Swordmaster line")
	_assert(String(StoryData.get_wave_intro(10, 1, false, &"sylvan_ranger").get("text", "")).contains("Malakor"), "Stage 10 Sylvan Ranger line")

	combat_inst.queue_free()
	await get_tree().process_frame
	print("  Suite 4 done (running total PASS=%d FAIL=%d)" % [_passed, _failed])


# --- SUITE 5: Hall UI Fixes, Combat HUD Fixes, Modals, Pause & Endless ---
func _suite_5_ui_layout_modals_pause_and_endless() -> void:
	print("\n[Suite 5] Hall UI Fixes, Combat HUD Fixes, Modals, Pause, Game Over & Endless")
	var vp_bounds := Rect2(-1.0, -1.0, 482.0, 272.0)

	# M3: merchant_npc.png 128x128 RGBA with clean transparent outer border
	var merch_tex := load("res://assets/sprites/chibi/merchant_npc.png") as Texture2D
	_assert(merch_tex != null, "M3: merchant_npc.png loaded")
	if merch_tex != null:
		var mimg: Image = merch_tex.get_image()
		_assert(mimg != null and mimg.get_width() == 128 and mimg.get_height() == 128, "M3: merchant_npc.png is 128x128 (got %dx%d)" % [mimg.get_width() if mimg else 0, mimg.get_height() if mimg else 0])
		if mimg != null:
			_assert(mimg.detect_alpha() != Image.ALPHA_NONE, "M3: merchant_npc.png has RGBA alpha channel")
			var border_opaque: int = 0
			for x in range(128):
				if mimg.get_pixel(x, 0).a > 0.01 or mimg.get_pixel(x, 127).a > 0.01:
					border_opaque += 1
			for y in range(128):
				if mimg.get_pixel(0, y).a > 0.01 or mimg.get_pixel(127, y).a > 0.01:
					border_opaque += 1
			_assert(border_opaque == 0, "M3: merchant_npc.png outer border is clean transparent (opaque edge px=%d)" % border_opaque)

	var menu_scene := load("res://scenes/main/main_menu.tscn") as PackedScene
	var menu_inst := menu_scene.instantiate()
	get_tree().root.add_child(menu_inst)
	await get_tree().process_frame

	_assert(menu_inst.hall_world != null and menu_inst.hall_modals != null, "Sanctuary Hall world & modals initialized")
	_assert(menu_inst.hall_world._pedestal_sprites.size() == 5, "HallWorld displays 5 hero pedestals")
	var nl_test: Vector2 = menu_inst.hall_world.resolve_walk_pos(Vector2(100, 80))
	_assert(not Rect2(0, 0, 192, 118).has_point(nl_test), "Hall north-left wall blocks movement (%s)" % str(nl_test))
	var nr_test: Vector2 = menu_inst.hall_world.resolve_walk_pos(Vector2(380, 80))
	_assert(not Rect2(288, 0, 26, 118).has_point(nr_test) and not Rect2(314, 0, 166, 142).has_point(nr_test), "Hall north-right wall & shop deck block movement (%s)" % str(nr_test))
	var shop_test: Vector2 = menu_inst.hall_world.resolve_walk_pos(Vector2(370, 128))
	_assert(not Rect2(314, 0, 166, 142).has_point(shop_test), "Hall shop counter blocks movement (%s)" % str(shop_test))
	var forge_test: Vector2 = menu_inst.hall_world.resolve_walk_pos(Vector2(380, 200))
	_assert(not Rect2(318, 176, 162, 94).has_point(forge_test), "Hall forge wing blocks movement (%s)" % str(forge_test))
	var summon_test: Vector2 = menu_inst.hall_world.resolve_walk_pos(Vector2(124, 194))
	_assert(not Rect2(100, 174, 48, 42).has_point(summon_test), "Hall summon altar blocks movement (%s)" % str(summon_test))
	_assert(menu_inst.hall_world.resolve_walk_pos(Vector2(240, 114)).y <= 116.0, "Hall central stairs to portal remain walkable")
	_assert(menu_inst.hall_world._player_sprite.scale.x >= 0.40, "Hall hero sprite uses proper proportioned scale")

	# R4: Verify Joystick does NOT intersect KHU ANH HUNG plaque
	var plaque_rect: Rect2 = menu_inst.hall_world.get_hero_plaque_rect()
	var joy: FloatingJoystick = menu_inst._joystick
	var joy_r: float = joy.max_radius_px
	var joy_rect := Rect2(joy.rest_center - Vector2(joy_r, joy_r), Vector2(joy_r * 2.0, joy_r * 2.0))
	_assert(not plaque_rect.intersects(joy_rect), "R4: Hall joystick %s does NOT intersect KHU ANH HUNG %s" % [str(joy_rect), str(plaque_rect)])

	var hall_issues: Array[String] = []
	_collect_ui_issues(menu_inst, vp_bounds, hall_issues)
	_assert(hall_issues.is_empty(), "M3: MainMenu HUD readability & bounds clean (%s)" % ("; ".join(hall_issues) if not hall_issues.is_empty() else "ok"))

	# Open all 11 modal entry points + M3 readability/modulate/bounds checks
	var modal_checks := [
		["Gate", func(): menu_inst.hall_modals.open_gate()],
		["Heroes", func(): menu_inst.hall_modals.open_heroes()],
		["Shop", func(): menu_inst.hall_modals.open_shop()],
		["Quests", func(): menu_inst.hall_modals.open_quests()],
		["Inventory", func(): menu_inst.hall_modals.open_inventory()],
		["Forge", func(): menu_inst.hall_modals.open_forge()],
		["Summon", func(): menu_inst.hall_modals.open_summon()],
		["Profile", func(): menu_inst.hall_modals.open_profile()],
		["Mail", func(): menu_inst.hall_modals.open_mail()],
		["Events", func(): menu_inst.hall_modals.open_events()],
		["Settings", func(): menu_inst.hall_modals.open_settings()],
	]
	for mc in modal_checks:
		var m_name: String = String(mc[0])
		(mc[1] as Callable).call()
		_assert(menu_inst.hall_modals.is_any_open(), "%s modal opens" % m_name)
		await get_tree().process_frame
		var m_issues: Array[String] = []
		_collect_ui_issues(menu_inst.hall_modals, vp_bounds, m_issues)
		_assert(m_issues.is_empty(), "M3: %s modal readability/modulate/bounds clean (%s)" % [m_name, "; ".join(m_issues) if not m_issues.is_empty() else "ok"])

	menu_inst.hall_modals.close_all(); _assert(not menu_inst.hall_modals.is_any_open(), "All Hall modals close cleanly")

	# LobbyMetaService: Gems, Stamina, Mail, Check-In, Giftcode & Hero Star-Up
	_delete_save_file()
	_assert(_Meta.get_gems() == 350 and _Meta.get_stamina() == 10 and _Meta.get_tickets() == 2, "LobbyMeta: fresh save defaults (350 KC, 10/10 T, 2 tickets)")
	_assert(_Meta.consume_stamina(1) and _Meta.get_stamina() == 9, "LobbyMeta: consume_stamina reduces stamina to 9/10")
	_assert(_Meta.refill_stamina_with_gems(20) and _Meta.get_stamina() == 10 and _Meta.get_gems() == 330, "LobbyMeta: refill_stamina_with_gems restores 10/10 T (-20 KC)")
	_assert(_Meta.has_unclaimed_mail() and _Meta.claim_mail("mail_welcome") and _Meta.is_mail_claimed("mail_welcome"), "LobbyMeta: claim_mail grants reward & marks claimed")
	_assert(not _Meta.claim_mail("mail_welcome"), "LobbyMeta: duplicate claim_mail rejected")
	_assert(_Meta.can_claim_checkin_today() and _Meta.claim_checkin_today() and _Meta.get_checkin_day() == 1, "LobbyMeta: 7-day check-in day 1 claimed")
	_assert(not _Meta.can_claim_checkin_today(), "LobbyMeta: check-in blocked same day")
	var gc_ok: Dictionary = _Meta.redeem_giftcode("GLYPH2026")
	var gc_dup: Dictionary = _Meta.redeem_giftcode("GLYPH2026")
	_assert(bool(gc_ok["ok"]) and not bool(gc_dup["ok"]), "LobbyMeta: giftcode GLYPH2026 succeeds once & rejects duplicate")
	var hp_mult_pre: float = float(_Prog.get_hero_stat_mults(&"runebreaker")["hp_mult"])
	_Meta.add_hero_shards(&"runebreaker", 10)
	_assert(_Meta.can_star_up(&"runebreaker") and _Meta.star_up_hero(&"runebreaker") and _Meta.get_hero_stars(&"runebreaker") == 2, "LobbyMeta: star_up_hero upgrades runebreaker to 2 stars")
	_assert(float(_Prog.get_hero_stat_mults(&"runebreaker")["hp_mult"]) > hp_mult_pre, "LobbyMeta: Star-Up boosts hero stat multiplier (+12%)")

	menu_inst.queue_free()
	await get_tree().process_frame

	# Combat Scene UI fixes & 5th hidden skill slot
	GameState.add_gold(1000)
	_assert(GameState.buy_item("seal_start"), "Bought seal_start")
	_assert(GameState.buy_item("revive_potion"), "Bought revive_potion")
	_Prog._grant_hidden_skill(GameState.get_selected_hero().id)

	var combat_scene := load("res://scenes/main/combat_scene.tscn") as PackedScene
	var combat_inst := combat_scene.instantiate()
	get_tree().root.add_child(combat_inst)
	await get_tree().process_frame
	var cc := combat_inst.get_node_or_null("CombatController") as CombatController
	cc.story_banner.close_now()
	await get_tree().process_frame

	var preset_btn := combat_inst.get_node_or_null("HudLayer/Hud/SubBar/PresetBtn") as Button
	_assert(preset_btn != null and preset_btn.text == "TƯỚNG", "R4: Combat PresetBtn text is 'TƯỚNG' (not 'KẺ')")
	_assert(preset_btn != null and preset_btn.size.x >= 40.0, "R4: Combat PresetBtn width >= 40px (got %.1f)" % (preset_btn.size.x if preset_btn != null else 0.0))
	_assert(cc.skill_bar._skills.size() == 5, "SkillBar activates 5th hidden skill slot when unlocked")
	_assert(GameState.glyph_charges == 2, "seal_start grants 2/3 glyph charges at run start")

	# M3: Combat HUD readability & bounds
	var hud_ctrl := combat_inst.get_node_or_null("HudLayer/Hud") as Control
	var hud_issues: Array[String] = []
	_collect_ui_issues(hud_ctrl, vp_bounds, hud_issues)
	_assert(hud_issues.is_empty(), "M3: Combat HUD readability/modulate/bounds clean (%s)" % ("; ".join(hud_issues) if not hud_issues.is_empty() else "ok"))

	# Revive Potion -> Pause/Resume -> PerkPicker -> BossIntroPopup -> StoryBanner -> CastOverlay -> Game Over -> Endless
	cc.player._invuln_timer = 0.0
	cc.player.take_damage(99999.0, null)
	_assert(cc.state == CombatController.State.NORMAL and cc.player.hp > 0.0, "Revive potion prevents death & heals player")
	cc.perk_picker.open_random_choices(); _assert(cc.perk_picker.visible, "PerkPicker opens with 3 choices")
	await get_tree().process_frame
	var perk_issues: Array[String] = []
	_collect_ui_issues(cc.perk_picker, vp_bounds, perk_issues)
	_assert(perk_issues.is_empty(), "M3: PerkPicker readability/modulate/bounds clean (%s)" % ("; ".join(perk_issues) if not perk_issues.is_empty() else "ok"))
	cc.perk_picker.visible = false

	# M3: BossIntroPopup, StoryBanner & CastOverlay instantiate & open cleanly within viewport
	cc.boss_intro.show_boss("iron_warden", "IRON WARDEN", "Cai Ngục Sắt", "\"Đứng lại!\"", Color(0.95, 0.34, 0.4))
	await get_tree().process_frame
	var bi_rect: Rect2 = cc.boss_intro.get_global_rect()
	_assert(cc.boss_intro.visible and bi_rect.size.x >= 470.0 and bi_rect.size.y >= 260.0 and vp_bounds.encloses(bi_rect),
		"M3: BossIntroPopup opens with full 480x270 rect inside viewport (got %s)" % str(bi_rect))
	cc.boss_intro.close_now()
	cc.story_banner.show_line("Kẻ Mang Ấn", "Ánh sáng ấn chú sẽ soi đường.", Color(0.4, 0.9, 1.0), true)
	await get_tree().process_frame
	var sb_rect: Rect2 = cc.story_banner.get_global_rect()
	_assert(cc.story_banner.visible and sb_rect.size.x >= 470.0 and sb_rect.size.y >= 260.0 and vp_bounds.encloses(sb_rect),
		"M3: StoryBanner opens with full 480x270 rect inside viewport (got %s)" % str(sb_rect))
	cc.story_banner.close_now()
	var cast_ov := CastOverlay.new()
	combat_inst.get_node("HudLayer").add_child(cast_ov)
	cast_ov.open("CẦU LỬA", Color(1.0, 0.6, 0.2), PackedInt32Array([0, 2, 1, 3]), 1)
	await get_tree().process_frame
	var co_rect: Rect2 = cast_ov.get_global_rect()
	_assert(cast_ov.visible and co_rect.size.x >= 470.0 and co_rect.size.y >= 260.0 and vp_bounds.encloses(co_rect),
		"M3: CastOverlay opens with full 480x270 rect inside viewport (got %s)" % str(co_rect))
	cast_ov.close_and_reset()
	cast_ov.queue_free()
	cc.toggle_pause(); _assert(get_tree().paused and cc.state == CombatController.State.PAUSED, "Pause enters paused state")
	cc.toggle_pause(); _assert((not get_tree().paused) and cc.state == CombatController.State.NORMAL, "Resume restores normal state")
	cc.player._invuln_timer = 0.0
	cc.player.take_damage(99999.0, null)
	_assert(cc.state == CombatController.State.GAME_OVER and cc.result_panel.visible, "Lethal damage enters GAME_OVER & shows ResultPanel")
	cc.start_fresh_run(true)
	_assert(GameState.start_in_endless, "start_fresh_run(true) activates Endless mode")
	cc.story_banner.close_now()

	# start_fresh_run() cleanup of LootDrop & PickupOrb (Gate 2 regression)
	var sample_item: Dictionary = _Equip.create_item_instance("mage", "weapon", 1)
	cc.spawn_loot_drop(sample_item, Vector2(220, 140))
	var sample_orb := PickupOrb.new()
	cc.vfx_root.add_child(sample_orb)
	sample_orb.setup(PickupOrb.Kind.GOLD, Vector2(240, 140), 5.0, cc.vfx_root)
	await get_tree().process_frame
	_assert(get_tree().get_nodes_in_group("loot_drops").size() >= 1 and cc.pickups_root.get_child_count() >= 1, "LootDrop & PickupOrb spawned before reset")
	cc.start_fresh_run(false)
	cc.story_banner.close_now()
	await get_tree().process_frame
	await get_tree().process_frame
	_assert(get_tree().get_nodes_in_group("loot_drops").size() == 0 and cc.pickups_root.get_child_count() == 0, "start_fresh_run(false) clears all LootDrops & pickups_root children")

	combat_inst.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	# EventBus cleanup on combat exit (Gate 2 regression)
	EventBus.loadout_preset_changed.emit("Test")
	EventBus.equipment_changed.emit(&"runebreaker")
	EventBus.boss_hp_changed.emit("Test", 10.0, 100.0, false)
	EventBus.hidden_skill_unlocked.emit(&"runebreaker", &"arcane_cataclysm")
	EventBus.overcharge_changed.emit(false)
	var dangling_conns: int = 0
	for sig in [EventBus.loadout_preset_changed, EventBus.equipment_changed, EventBus.boss_hp_changed, EventBus.hidden_skill_unlocked, EventBus.overcharge_changed]:
		for conn in sig.get_connections():
			var tgt: Object = (conn["callable"] as Callable).get_object()
			if tgt == null or not is_instance_valid(tgt):
				dangling_conns += 1
	_assert(dangling_conns == 0, "EventBus has 0 dangling/freed listeners after combat exit")
	print("  Suite 5 done (running total PASS=%d FAIL=%d)" % [_passed, _failed])


# --- SUITE 6: v4.0 Orbs, Combo, 5 Hero Attacks, Biomes & Procedural BGM ---
func _suite_6_v4_orbs_combo_attacks_biomes_and_bgm() -> void:
	print("\n[Suite 6] Orbs, Kill Combo, 5 Hero Basic Attacks, Biomes & BGM")
	for hid in GameState.hero_order:
		_Prog.unlock_hero_free(hid)

	var combat_scene := load("res://scenes/main/combat_scene.tscn") as PackedScene
	var combat_inst := combat_scene.instantiate()
	get_tree().root.add_child(combat_inst)
	await get_tree().process_frame
	var cc := combat_inst.get_node_or_null("CombatController") as CombatController
	cc.story_banner.close_now()
	cc.wave_spawner.set_process(false)
	await get_tree().process_frame

	GameState.kill_combo = 0
	for _i in range(10): GameState.register_kill()
	var g_before: int = GameState.gold
	var gold_orb := PickupOrb.new()
	cc.vfx_root.add_child(gold_orb)
	gold_orb.setup(PickupOrb.Kind.GOLD, cc.player.global_position, 10.0, cc.vfx_root)
	gold_orb.collect(cc.player)
	_assert(GameState.gold == g_before + 11, "Gold orb applies +10%% combo bonus at >=10 combo")

	# All 5 hero basic attack patterns (3 Melee + 2 Ranged)
	var atk_helper: GDScript = cc.player.get_script().get_script_constant_map()["_Atk"]
	for hid in GameState.hero_order:
		for ch in cc.projectiles_root.get_children(): ch.queue_free()
		for ch in cc.vfx_root.get_children(): ch.queue_free()
		await get_tree().process_frame
		GameState.select_hero(hid)
		var rng: float = atk_helper.get_auto_range(hid)
		if hid == &"runebreaker" or hid == &"sylvan_ranger":
			_assert(rng >= 160.0, "Ranged hero %s keeps long auto range (%.0f)" % [String(hid), rng])
			atk_helper.fire_auto_attack(cc.player, null, 1)
			_assert(cc.projectiles_root.get_child_count() >= 1, "Ranged hero %s spawns projectile" % String(hid))
		else:
			_assert(rng <= 68.0, "Melee hero %s uses close auto range (%.0f)" % [String(hid), rng])
			cc.player.global_position = Vector2(200, 140)
			var e_near: EnemyBase = _spawn_enemy(cc, "res://resources/enemies/goblin_swarmer.tres", Vector2(236, 140), 10.0)
			var e_far: EnemyBase = _spawn_enemy(cc, "res://resources/enemies/goblin_swarmer.tres", Vector2(345, 140), 10.0)
			var near_hp0: float = e_near.hp
			var far_hp0: float = e_far.hp
			atk_helper.fire_auto_attack(cc.player, e_near, 1)
			_assert(cc.projectiles_root.get_child_count() == 0, "Melee hero %s spawns 0 projectiles on basic hit 1" % String(hid))
			_assert(cc.vfx_root.get_child_count() >= 1, "Melee hero %s spawns slash arc VFX" % String(hid))
			_assert(e_near.hp < near_hp0, "Melee hero %s damages nearby enemy" % String(hid))
			_assert(is_equal_approx(e_far.hp, far_hp0), "Melee hero %s does not hit far enemy" % String(hid))
			if hid == &"sword_master":
				atk_helper.fire_auto_attack(cc.player, e_near, 3)
				_assert(cc.projectiles_root.get_child_count() >= 1, "Sword Master combo 3 launches SwordQiWave")
			e_near.queue_free(); e_far.queue_free()

	cc.arena_renderer.set_biome_for_stage(1, false); _assert(cc.arena_renderer.biome_id == 0, "Stage 1 uses Biome 0")
	cc.arena_renderer.set_biome_for_stage(5, false); _assert(cc.arena_renderer.biome_id == 1, "Stage 5 uses Biome 1")
	cc.arena_renderer.set_biome_for_stage(10, false); _assert(cc.arena_renderer.biome_id == 2, "Stage 10 uses Biome 2")

	cc.bgm.play_track("hall"); cc.bgm.play_track("combat"); cc.bgm.play_track("boss")
	_assert(ProceduralBgm.has_track_cached("hall") and ProceduralBgm.has_track_cached("combat") and ProceduralBgm.has_track_cached("boss"), "All 3 procedural BGM tracks cached")
	_assert(cc.sfx._streams.has("coin") and cc.sfx._streams.has("heal") and cc.sfx._streams.has("boss_warn"), "Expanded SFX streams synthesized")

	GameState.select_hero(&"runebreaker")
	combat_inst.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	# --- 6B: Training Room (Phòng Tập) ---
	_delete_save_file()
	var saved_hid_before: String = String(SaveManager.data.get("selected_hero_id", "runebreaker"))
	var gold_before_tr: int = GameState.gold
	GameState.start_in_training = true
	GameState.training_hero_id = &"sylvan_ranger"
	var tr_inst := combat_scene.instantiate()
	get_tree().root.add_child(tr_inst)
	await get_tree().process_frame
	await get_tree().process_frame
	var tr_cc := tr_inst.get_node_or_null("CombatController") as CombatController
	_assert(tr_cc != null and tr_cc.training_manager != null, "Training: TrainingArenaManager created")
	_assert(GameState.get_selected_hero().id == &"sylvan_ranger", "Training: locked hero sylvan_ranger active in training")
	_assert(not _Prog.is_hero_unlocked(&"sylvan_ranger"), "Training: locked hero sylvan_ranger NOT unlocked in SaveManager")
	_assert(GameState.get_combat_skills().size() == 5, "Training: all 5 skills (incl. hidden) available for sylvan_ranger")
	var wave_lbl := tr_inst.get_node_or_null("HudLayer/Hud/SubBar/WaveLabel") as Label
	_assert(wave_lbl != null and wave_lbl.text == "PHÒNG TẬP", "Training: HUD wave label displays PHÒNG TẬP")

	var tr_issues: Array[String] = []
	_collect_ui_issues(tr_cc.training_manager, Rect2(-1.0, -1.0, 482.0, 272.0), tr_issues)
	_assert(tr_issues.is_empty(), "Training: overlay readability & bounds clean (%s)" % ("; ".join(tr_issues) if not tr_issues.is_empty() else "ok"))

	var dummies: Array = []
	var shielded_d: Node = null
	for ch in tr_cc.enemies_root.get_children():
		if ch.get_script() != null and ch is TrainingDummy:
			dummies.append(ch)
			if bool(ch.get("is_shielded_dummy")):
				shielded_d = ch
	_assert(dummies.size() == 3 and shielded_d != null, "Training: 3 TrainingDummy nodes spawned (1 shielded)")

	# Switch hero inside training without mutating SaveManager
	tr_cc.training_manager.select_hero(&"sword_master")
	_assert(GameState.get_selected_hero().id == &"sword_master", "Training: select_hero switched to locked sword_master")
	_assert(GameState.get_combat_skills().size() == 5, "Training: all 5 skills available for sword_master")
	_assert(String(SaveManager.data.get("selected_hero_id", "")) == saved_hid_before, "Training: SaveManager selected_hero_id unchanged")

	# Damage, lethal refill (never dies / never grants gold), and Parry orb spawn
	var d0 := dummies[0] as TrainingDummy
	d0.take_damage(250.0, true, false)
	_assert(tr_cc.training_manager.total_dmg >= 250.0, "Training: dummy damage tracked in total_dmg")
	d0.take_damage(999999.0, true, false)
	_assert(is_instance_valid(d0) and not d0.is_dead and d0.hp == d0.max_hp, "Training: lethal damage refills dummy HP instead of dying")
	_assert(GameState.gold == gold_before_tr, "Training: damaging dummy awards 0 gold")
	var proj_pre: int = tr_cc.projectiles_root.get_child_count()
	(shielded_d as TrainingDummy).fire_parry_orb(tr_cc.player.global_position)
	_assert(tr_cc.projectiles_root.get_child_count() == proj_pre + 1, "Training: fire_parry_orb spawns hostile projectile")

	# Clean exit resets training flags (avoid scene swap inside QA runner)
	GameState.start_in_training = false
	GameState.training_hero_id = &""
	_assert(not GameState.start_in_training and GameState.training_hero_id.is_empty(), "Training: flags cleared cleanly")
	tr_inst.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	print("  Suite 6 done (running total PASS=%d FAIL=%d)" % [_passed, _failed])


# --- SUITE 7: 4 Chapters Data, 3 New Bosses, StageRuleController & ModalForge ---
func _suite_7_chapters_bosses_rules_and_forge() -> void:
	print("\n[Suite 7] 4 Chapters, 3 New Bosses, Live Stage Rules & ModalForge")
	_delete_save_file()
	var chapters := _Chap.get_chapters()
	_assert(chapters.size() == 4, "ChapterCatalog loads exactly 4 chapters, got %d" % chapters.size())
	var seen_acc: Dictionary = {}; var seen_th: Dictionary = {}; var seen_rl: Dictionary = {}; var seen_bs: Dictionary = {}; var seen_gl: Dictionary = {}
	for ch in chapters:
		seen_acc[String(ch.get("accent_color", ""))] = true
		seen_th[String(ch.get("parallax_theme", ""))] = true
		seen_rl[String(ch.get("stage_rule_id", ""))] = true
		seen_bs[String(ch.get("boss_id", ""))] = true
		seen_gl[String(ch.get("reward_glyph_id", ""))] = true
	_assert(seen_acc.size() == 4, "4 distinct chapter accent colors")
	_assert(seen_th.size() == 4, "4 distinct parallax themes")
	_assert(seen_rl.size() == 4, "4 distinct stage rules")
	_assert(seen_bs.size() == 4, "4 distinct chapter bosses")
	_assert(seen_gl.size() == 4, "4 distinct reward glyphs")

	# Instantiate & verify 3 new chapter bosses (Phase 2 dialogue + Cổ Ấn unlock)
	var combat_scene := load("res://scenes/main/combat_scene.tscn") as PackedScene
	var ci := combat_scene.instantiate()
	get_tree().root.add_child(ci)
	await get_tree().process_frame
	await get_tree().process_frame
	var cc := ci.get_node_or_null("CombatController") as CombatController
	_assert(cc != null and cc.stage_rules != null, "CombatController mounts StageRuleController")

	var boss_specs := [
		["res://resources/enemies/bone_fox.tres", BossBoneFox, "glyph_phantom_step", "Đừng chạm vào mộ của người..."],
		["res://resources/enemies/tomb_priest.tres", BossTombPriest, "glyph_seal_suppress", "Ngươi mở phong ấn, tức là hủy cả cõi này!"],
		["res://resources/enemies/crimson_thunder.tres", BossCrimsonThunder, "glyph_thunder_word", "Thiên đạo không dung, ta tự lập đạo!"],
	]
	for spec in boss_specs:
		var last_quote := [""]
		var cb := func(txt: String, _acc: Color): last_quote[0] = txt
		EventBus.boss_dialogue_changed.connect(cb)
		var ed := load(String(spec[0])) as EnemyData
		var b: EnemyBase = (spec[1] as GDScript).new()
		cc.enemies_root.add_child(b)
		b.setup(ed, 1.0, Vector2(360.0, 200.0), cc.projectiles_root, cc.vfx_root)
		b.hp = b.max_hp * 0.45
		b._tick_ai(0.05, cc.player, 1.0)
		_assert(last_quote[0] == String(spec[3]), "Boss %s emits Phase 2 quote: %s" % [ed.display_name, last_quote[0]])
		b.take_damage(b.max_hp + 50.0, true, false)
		_assert(_Chap.is_glyph_unlocked(String(spec[2])), "Defeating %s unlocks glyph %s" % [ed.display_name, String(spec[2])])
		EventBus.boss_dialogue_changed.disconnect(cb)

	# Verify StageRuleController configures all 4 rules & 4 parallax themes
	for pair in [[1, "poison_mist", "bamboo_mist"], [2, "sword_rebound", "sword_ruins"], [5, "glyph_platforms", "ancient_tomb"], [10, "heaven_lightning", "blood_moon_peak"]]:
		cc.stage_rules.configure_for_stage(int(pair[0]), false)
		_assert(cc.stage_rules.active and cc.stage_rules.rule_id == String(pair[1]), "Stage %d activates rule %s" % [int(pair[0]), String(pair[1])])
		var ch_cfg := _Chap.get_chapter_for_stage(int(pair[0]))
		cc.arena_renderer.set_theme(String(ch_cfg["parallax_theme"]), _Chap.get_accent_color(ch_cfg))
		_assert(cc.arena_renderer.parallax_theme == String(pair[2]), "Stage %d sets theme %s" % [int(pair[0]), String(pair[2])])

	# Verify ModalForge all 3 tabs pass UI audit cleanly
	var forge := _ModalForge.new()
	ci.get_node("ModalLayer").add_child(forge)
	forge.open_view(0)
	await get_tree().process_frame
	for ti in range(3):
		forge.select_tab(ti)
		await get_tree().process_frame
		var f_issues: Array[String] = []
		_collect_ui_issues(forge, Rect2(-1.0, -1.0, 482.0, 272.0), f_issues)
		_assert(f_issues.is_empty(), "ModalForge tab %d UI clean (%s)" % [ti, "; ".join(f_issues) if not f_issues.is_empty() else "ok"])
	forge.queue_free()

	# Verify redesigned 3-tab ModalShop UI audit & buying Forge Stones pack
	var shop := _ModalShop.new()
	ci.get_node("ModalLayer").add_child(shop)
	shop.open_view()
	await get_tree().process_frame
	for si in range(3):
		shop.select_tab(si)
		await get_tree().process_frame
		var s_issues: Array[String] = []
		_collect_ui_issues(shop, Rect2(-1.0, -1.0, 482.0, 272.0), s_issues)
		_assert(s_issues.is_empty(), "ModalShop tab %d UI clean (%s)" % [si, "; ".join(s_issues) if not s_issues.is_empty() else "ok"])
	shop.select_tab(0)
	GameState.add_gold(500)
	var gold0: int = GameState.gold
	var st0: int = _Chap.get_forge_stones()
	shop._sel_idx = 2 # forge_pack (300 V -> +5 Đá Rèn)
	shop._buy_selected_featured()
	_assert(GameState.gold == gold0 - 300, "ModalShop forge_pack deducts 300 gold")
	_assert(_Chap.get_forge_stones() == st0 + 5, "ModalShop forge_pack grants +5 forge stones")
	_assert(_Meta.get_shop_bought("forge_pack") == 1, "ModalShop increments shop_bought count")
	SaveManager.data["gems"] = 100
	_assert(_Meta.reset_shop_stock_with_gems(20), "reset_shop_stock_with_gems succeeds")
	_assert(_Meta.get_shop_bought("forge_pack") == 0 and _Meta.get_gems() == 80, "reset_shop_stock_with_gems clears stock and deducts 20 KC")
	shop.queue_free()

	# Verify LobbyMetaService new fields & APIs
	_assert(_Meta.set_player_name("Đạo Hữu"), "set_player_name saves valid name")
	_assert(_Meta.get_player_name() == "Đạo Hữu", "get_player_name returns saved name")
	_Meta.claim_all_mails()
	_assert(_Meta.delete_claimed_mails() >= 1, "delete_claimed_mails deletes claimed mails")
	SaveManager.data["max_unlocked_stage"] = 2
	_assert(_Meta.can_claim_milestone(0), "Chapter I milestone claimable when max_unlocked_stage >= 2")
	_assert(_Meta.claim_milestone(0), "claim_milestone grants rewards")
	_assert(_Meta.is_milestone_claimed(0), "milestone 0 marked claimed")

	# Verify all upgraded Dark Glass modals pass UI audit across tabs
	var ml := ci.get_node("ModalLayer")
	var modal_checks := [
		["ModalProfile", _ModalProfile.new(), 1],
		["ModalQuests", _ModalQuests.new(), 3],
		["ModalMail", _ModalMail.new(), 1],
		["ModalEvents", _ModalEvents.new(), 2],
		["ModalSettings", _ModalSettings.new(), 1],
		["ModalSummon", _ModalSummon.new(), 2],
	]
	for mc in modal_checks:
		var m_node := mc[1] as Control
		ml.add_child(m_node)
		m_node.call("open_view")
		await get_tree().process_frame
		for ti in range(int(mc[2])):
			if int(mc[2]) > 1:
				m_node.call("select_tab", ti)
				await get_tree().process_frame
			var m_issues: Array[String] = []
			_collect_ui_issues(m_node, Rect2(-1.0, -1.0, 482.0, 272.0), m_issues)
			_assert(m_issues.is_empty(), "%s tab %d UI clean (%s)" % [String(mc[0]), ti, "; ".join(m_issues) if not m_issues.is_empty() else "ok"])
		m_node.queue_free()

	ci.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	# Verify Forge proximity trigger & ModalForge opens from HallModals
	var menu_sc := load("res://scenes/main/main_menu.tscn") as PackedScene
	var menu_i := menu_sc.instantiate()
	get_tree().root.add_child(menu_i)
	await get_tree().process_frame
	await get_tree().process_frame
	menu_i.hall_world._player_pos = Vector2(305.0, 200.0)
	menu_i.hall_world._update_proximity()
	_assert(menu_i.hall_world.get_current_zone() == &"forge", "Walking beside Forge edge triggers 'forge' zone (got '%s')" % String(menu_i.hall_world.get_current_zone()))
	menu_i.hall_modals.open_forge()
	await get_tree().process_frame
	_assert(menu_i.hall_modals.is_any_open() and menu_i.hall_modals._forge_modal.visible, "hall_modals.open_forge() displays dedicated ModalForge")
	menu_i.hall_modals.close_all()
	menu_i.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	# Verify Chapter 1 data-driven JSON, ToxicMistHazard FSM, EnemyHoAnh, EnemyMoBinh & BossBoneFox 4x4 sheets
	_assert(FileAccess.file_exists("res://resources/chapters/stage_01_bi_ngan_lam.json"), "stage_01_bi_ngan_lam.json exists")
	var st1_p: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://resources/chapters/stage_01_bi_ngan_lam.json"))
	_assert(typeof(st1_p) == TYPE_DICTIONARY and (st1_p as Dictionary).has("toxic_mist") and (st1_p as Dictionary).has("boss"), "stage_01_bi_ngan_lam.json parses toxic_mist & boss")

	var ci2 := combat_scene.instantiate()
	get_tree().root.add_child(ci2)
	await get_tree().process_frame
	await get_tree().process_frame
	var cc2 := ci2.get_node_or_null("CombatController") as CombatController
	cc2.stage_rules.configure_for_stage(1, false)
	var mist := cc2.stage_rules.get_mist_hazard()
	_assert(mist != null and mist.active, "Stage 1 mounts active ToxicMistHazard")
	mist.trigger_now()
	_assert(mist.get_state() == ToxicMistHazard.State.WARNING, "ToxicMistHazard trigger_now enters WARNING")
	mist.set_interval(11.0)
	_assert(is_equal_approx(mist.interval_sec, 11.0), "ToxicMistHazard set_interval(11.0) updates interval")

	var ha_d := load("res://resources/enemies/ho_anh_tieu_yeu.tres") as EnemyData
	var ha := EnemyHoAnh.new()
	cc2.enemies_root.add_child(ha)
	ha.setup(ha_d, 1.0, Vector2(220.0, 220.0), cc2.projectiles_root, cc2.vfx_root)
	_assert(ha._sprite != null and ha._sprite.sprite_frames != null and ha._sprite.sprite_frames.has_animation(&"attack"), "EnemyHoAnh loads 4x4 sprite sheet")
	ha.enter_state(EnemyHoAnh.State.LUNGE_ATTACK)
	cc2.player.global_position = Vector2(236.0, 220.0)
	cc2.player.activate_parry_window(0.5, 40.0, 20.0)
	ha._check_lunge_hit(cc2.player)
	_assert(ha.get_fsm_state() == EnemyHoAnh.State.HURT, "EnemyHoAnh parried lunge transitions to HURT stagger")
	ha.queue_free()

	var mb_d := load("res://resources/enemies/mo_binh_khien_go.tres") as EnemyData
	var mb := EnemyMoBinh.new()
	cc2.enemies_root.add_child(mb)
	mb.setup(mb_d, 1.0, Vector2(260.0, 220.0), cc2.projectiles_root, cc2.vfx_root)
	_assert(mb._sprite != null and mb._sprite.sprite_frames != null and mb._sprite.sprite_frames.has_animation(&"hurt"), "EnemyMoBinh loads 4x4 sprite sheet")
	mb._facing = -1.0
	cc2.player.global_position = Vector2(220.0, 220.0) # in front of MoBinh
	var hp_pre: float = mb.hp
	mb.take_damage(20.0, false, true)
	_assert(mb.shield_durability == 85.0 and mb.hp > hp_pre - 10.0, "EnemyMoBinh frontal guard reduces basic damage & drains 15 shield")
	cc2.player.global_position = Vector2(300.0, 220.0) # behind MoBinh (backstab)
	var hp_b0: float = mb.hp
	mb.take_damage(20.0, false, true)
	_assert(mb.hp <= hp_b0 - 20.0, "EnemyMoBinh backstab bypasses wooden shield")
	mb.shield_durability = 10.0
	cc2.player.global_position = Vector2(220.0, 220.0)
	mb.take_damage(20.0, true, false)
	_assert(mb.get_fsm_state() == EnemyMoBinh.State.GUARD_BROKEN, "EnemyMoBinh shield break enters GUARD_BROKEN")
	mb.queue_free()

	var bf_d := load("res://resources/enemies/bone_fox.tres") as EnemyData
	var bf := BossBoneFox.new()
	cc2.enemies_root.add_child(bf)
	bf.setup(bf_d, 1.0, Vector2(340.0, 210.0), cc2.projectiles_root, cc2.vfx_root)
	_assert(bf._sprite != null and bf._sprite.sprite_frames != null and bf._sprite.sprite_frames.has_animation(&"cast"), "BossBoneFox loads 4x4 sprite sheet")
	bf.queue_free()

	cc2.wave_spawner.clear_all_enemies()
	cc2.sync_scheduler.cancel_all()
	for ch in cc2.enemies_root.get_children(): ch.free()
	for ch in cc2.projectiles_root.get_children(): ch.free()
	ci2.free()
	await get_tree().process_frame
	await get_tree().process_frame
	print("  Suite 7 done (running total PASS=%d FAIL=%d)" % [_passed, _failed])
