extends Node

const _Prog := preload("res://scripts/data/progression_service.gd")
const _Quest := preload("res://scripts/data/quest_service.gd")
const _Equip := preload("res://scripts/data/equipment_service.gd")

const MAX_GLYPH_CHARGES: int = 3
const OVERCHARGE_DURATION: float = 3.5

const HERO_PATHS := [
	"res://resources/heroes/runebreaker.tres", "res://resources/heroes/iron_paladin.tres",
	"res://resources/heroes/frost_stalker.tres", "res://resources/heroes/sword_master.tres", "res://resources/heroes/sylvan_ranger.tres",
]

const SKILL_PATHS := [
	"res://resources/skills/arcane_ward.tres", "res://resources/skills/cinder_meteor.tres", "res://resources/skills/arc_tempest.tres", "res://resources/skills/rune_shatter.tres", "res://resources/skills/arcane_cataclysm.tres",
	"res://resources/skills/aegis_bash.tres", "res://resources/skills/titan_breaker.tres", "res://resources/skills/consecrated_slam.tres", "res://resources/skills/oath_of_valor.tres", "res://resources/skills/divine_judgment.tres",
	"res://resources/skills/frost_nova.tres", "res://resources/skills/glacial_shuriken.tres", "res://resources/skills/shadow_blink.tres", "res://resources/skills/blizzard_flurry.tres", "res://resources/skills/absolute_zero.tres",
	"res://resources/skills/crescent_parry.tres", "res://resources/skills/tempest_iaido.tres", "res://resources/skills/whirlwind_blade.tres", "res://resources/skills/heaven_cleave.tres", "res://resources/skills/phantom_nine_slashes.tres",
	"res://resources/skills/thorn_snare.tres", "res://resources/skills/piercing_gale_arrow.tres", "res://resources/skills/emerald_arrow_rain.tres", "res://resources/skills/spirit_wind_step.tres", "res://resources/skills/verdant_skyfall.tres",
]

var all_skills: Dictionary = {}
var all_heroes: Dictionary = {}
var hero_order: Array[StringName] = [&"runebreaker", &"iron_paladin", &"frost_stalker", &"sword_master", &"sylvan_ranger"]
var selected_stage_idx: int = 1
var start_in_endless: bool = false
var start_in_training: bool = false
var training_hero_id: StringName = &""
var training_zero_cd: bool = true
var gold: int = 0
var glyph_charges: int = 0
var overcharge_timer: float = 0.0
var kill_combo: int = 0
var combo_timer: float = 0.0
var perk_mods: Dictionary = {}

func _ready() -> void:
	for p in SKILL_PATHS:
		var sk := load(p) as SkillData
		if sk != null: all_skills[sk.id] = sk
	for p in HERO_PATHS:
		var hr := load(p) as HeroData
		if hr != null: all_heroes[hr.id] = hr
	gold = int(SaveManager.data["gold"])
	reset_run()

func _process(delta: float) -> void:
	if overcharge_timer > 0.0:
		overcharge_timer = maxf(0.0, overcharge_timer - delta)
		if overcharge_timer == 0.0: EventBus.overcharge_changed.emit(false)
	if combo_timer > 0.0:
		combo_timer = maxf(0.0, combo_timer - delta)
		if combo_timer == 0.0: kill_combo = 0

func register_kill() -> int:
	kill_combo += 1; combo_timer = 3.8; _Quest.record_combo(kill_combo); return kill_combo

func get_selected_hero() -> HeroData:
	if start_in_training and not training_hero_id.is_empty() and all_heroes.has(training_hero_id):
		return all_heroes[training_hero_id] as HeroData
	var hid := StringName(SaveManager.data.get("selected_hero_id", "runebreaker"))
	return all_heroes[hid] as HeroData if (all_heroes.has(hid) and _Prog.is_hero_unlocked(hid)) else all_heroes[&"runebreaker"] as HeroData

func set_training_hero(hero_id: StringName) -> bool:
	if not all_heroes.has(hero_id): return false
	training_hero_id = hero_id
	EventBus.loadout_preset_changed.emit((all_heroes[hero_id] as HeroData).display_name)
	return true

func select_hero(hero_id: StringName) -> bool:
	if not all_heroes.has(hero_id) or not _Prog.is_hero_unlocked(hero_id): return false
	SaveManager.data["selected_hero_id"] = String(hero_id)
	var hero := all_heroes[hero_id] as HeroData
	if hero.default_loadout.size() == 4:
		var eq: Array = []
		for sid in hero.default_loadout: eq.append(String(sid))
		SaveManager.data["equipped_loadout"] = eq
	SaveManager.save_now()
	EventBus.loadout_preset_changed.emit(hero.display_name)
	return true

func get_stat_level(stat_key: String) -> int: return int(SaveManager.data["stat_levels"].get(stat_key, 0))
func get_stat_upgrade_cost(stat_key: String) -> int:
	var base := {"hp": 40, "auto_dmg": 45, "skill_power": 55, "mana_regen": 50}
	return int(round(float(base.get(stat_key, 50)) * pow(1.35, float(get_stat_level(stat_key)))))
func upgrade_stat(stat_key: String) -> bool:
	var lv: int = get_stat_level(stat_key)
	var cost: int = get_stat_upgrade_cost(stat_key)
	if lv >= 15 or gold < cost: return false
	SaveManager.data["stat_levels"][stat_key] = lv + 1; add_gold(-cost); SaveManager.save_now(); return true

func get_skill_power_mult() -> float:
	var hid: StringName = get_selected_hero().id
	var hero_m: float = float(_Prog.get_hero_stat_mults(hid)["skill_power_mult"])
	var gear_s: float = float(_Equip.get_hero_gear_bonuses(hid)["skill"])
	return (1.0 + float(get_stat_level("skill_power")) * 0.08 + (0.15 if has_item("ring_cinder") else 0.0) + gear_s) * hero_m

func has_item(item_id: String) -> bool: return (SaveManager.data.get("owned_items", []) as Array).has(item_id)
func get_revive_potions() -> int: return clampi(int(SaveManager.data.get("revive_potions", 0)), 0, ShopCatalog.MAX_REVIVE_POTIONS)

func buy_item(item_id: String) -> bool:
	var spec: Dictionary = ShopCatalog.get_item(item_id)
	if spec.is_empty() or gold < int(spec["cost"]): return false
	if item_id == "protection_charm":
		var c: int = _Equip.get_protection_charms()
		if c >= ShopCatalog.MAX_PROTECTION_CHARMS: return false
		SaveManager.data["protection_charms"] = c + 1
	elif bool(spec.get("consumable", false)):
		var cur: int = get_revive_potions()
		if cur >= ShopCatalog.MAX_REVIVE_POTIONS: return false
		SaveManager.data["revive_potions"] = cur + 1
	else:
		if has_item(item_id): return false
		var items: Array = SaveManager.data.get("owned_items", [])
		items.append(item_id); SaveManager.data["owned_items"] = items
	add_gold(-int(spec["cost"])); SaveManager.save_now(); return true

func consume_revive_potion() -> bool:
	var cur: int = get_revive_potions()
	if cur <= 0: return false
	SaveManager.data["revive_potions"] = cur - 1; SaveManager.save_now(); return true

func get_skill_level(skill_id: StringName) -> int: return int(SaveManager.data["skill_levels"].get(String(skill_id), 1))
func get_skill_upgrade_cost(skill_id: StringName) -> int:
	var costs := [120, 280, 560, 1000]
	var lv: int = get_skill_level(skill_id)
	return 0 if lv >= 5 else int(costs[clampi(lv - 1, 0, costs.size() - 1)])
func upgrade_skill(skill_id: StringName) -> bool:
	var lv: int = get_skill_level(skill_id)
	var cost: int = get_skill_upgrade_cost(skill_id)
	if lv >= 5 or gold < cost: return false
	SaveManager.data["skill_levels"][String(skill_id)] = lv + 1; add_gold(-cost); SaveManager.save_now(); return true

func get_equipped_skills() -> Array[SkillData]:
	var result: Array[SkillData] = []
	for sid_v in SaveManager.data["equipped_loadout"]:
		var sid := StringName(String(sid_v))
		if all_skills.has(sid): result.append(all_skills[sid] as SkillData)
	if result.size() < 4:
		result.clear()
		for sid_s in get_selected_hero().default_loadout:
			if all_skills.has(StringName(sid_s)): result.append(all_skills[StringName(sid_s)] as SkillData)
	return result

func get_combat_skills() -> Array[SkillData]:
	if start_in_training:
		var hero := get_selected_hero()
		var out: Array[SkillData] = []
		if hero != null:
			for sid_s in hero.default_loadout:
				if all_skills.has(StringName(sid_s)): out.append(all_skills[StringName(sid_s)] as SkillData)
			if not hero.hidden_skill_id.is_empty() and all_skills.has(hero.hidden_skill_id):
				out.append(all_skills[hero.hidden_skill_id] as SkillData)
		return out
	return _Prog.get_combat_skills(get_selected_hero().id)

func toggle_preset() -> void:
	if start_in_training:
		var idx_t: int = hero_order.find(get_selected_hero().id)
		set_training_hero(hero_order[(idx_t + 1) % hero_order.size()])
		return
	var unlocked: Array[StringName] = []
	for hid in hero_order:
		if _Prog.is_hero_unlocked(hid): unlocked.append(hid)
	if unlocked.is_empty(): return
	var idx: int = unlocked.find(StringName(SaveManager.data.get("selected_hero_id", "runebreaker")))
	select_hero(unlocked[(idx + 1) % unlocked.size()])

func get_preset_name() -> String: return get_selected_hero().display_name
func is_sfx_muted() -> bool: return bool(SaveManager.data.get("sfx_muted", false))
func toggle_sfx_muted() -> bool:
	SaveManager.data["sfx_muted"] = not is_sfx_muted(); SaveManager.save_now(); return bool(SaveManager.data["sfx_muted"])

func reset_run() -> void:
	glyph_charges = 2 if has_item("seal_start") else 0; overcharge_timer = 0.0; kill_combo = 0; combo_timer = 0.0
	perk_mods = {"auto_rate_mult": 1.0, "auto_dmg_mult": 1.0, "mana_regen_bonus": 0.0, "mana_on_hit_bonus": 0.0, "move_speed_mult": 1.0, "shatter_mult": 1.0, "overcharge_free_mana": 0.0, "parry_heal_pct": 0.0, "double_shot_chance": 0.0, "cinder_radius_mult": 1.0, "frost_radius_mult": 1.0, "skill_dmg_mult": 1.0, "siphon_on_kill": 3.0 if has_item("scythe_soul") else 0.0}
	EventBus.gold_changed.emit(gold); EventBus.glyph_charges_changed.emit(glyph_charges, MAX_GLYPH_CHARGES); EventBus.overcharge_changed.emit(false)

func add_gold(amount: int) -> void: gold = maxi(0, gold + amount); SaveManager.data["gold"] = gold; EventBus.gold_changed.emit(gold)
func record_stage_clear(stage_idx: int, bonus_gold: int) -> void:
	add_gold(bonus_gold); _Quest.record_stage_clear(stage_idx)
	SaveManager.data["max_unlocked_stage"] = 10 if stage_idx >= 10 else maxi(int(SaveManager.data["max_unlocked_stage"]), stage_idx + 1)
	SaveManager.save_now()
func record_endless_wave(wave_idx: int) -> void:
	SaveManager.data["endless_best_wave"] = maxi(int(SaveManager.data["endless_best_wave"]), wave_idx); SaveManager.save_now()
func add_glyph_charge(amount: int = 1) -> void:
	glyph_charges = clampi(glyph_charges + amount, 0, MAX_GLYPH_CHARGES); EventBus.glyph_charges_changed.emit(glyph_charges, MAX_GLYPH_CHARGES)
func consume_awakened() -> bool:
	if glyph_charges < MAX_GLYPH_CHARGES: return false
	glyph_charges = 0; EventBus.glyph_charges_changed.emit(0, MAX_GLYPH_CHARGES); return true
func lose_glyph_charge(amount: int = 1) -> void:
	if glyph_charges > 0: glyph_charges = clampi(glyph_charges - amount, 0, MAX_GLYPH_CHARGES); EventBus.glyph_charges_changed.emit(glyph_charges, MAX_GLYPH_CHARGES)
func trigger_overcharge() -> void:
	var was_active := overcharge_timer > 0.0; overcharge_timer = OVERCHARGE_DURATION
	if not was_active: EventBus.overcharge_changed.emit(true)
func is_overcharge_active() -> bool: return overcharge_timer > 0.0
func consume_overcharge() -> bool:
	if overcharge_timer <= 0.0: return false
	overcharge_timer = 0.0; EventBus.overcharge_changed.emit(false); return true
func apply_perk(perk: PerkData) -> void:
	var key: String = String(perk.stat_key)
	if perk_mods.has(key):
		perk_mods[key] = float(perk_mods[key]) * (1.0 + perk.value) if key.ends_with("_mult") else float(perk_mods[key]) + perk.value
