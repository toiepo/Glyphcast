extends Node

const MAX_GLYPH_CHARGES: int = 3
const OVERCHARGE_DURATION: float = 3.5

var all_skills: Dictionary = {}
var all_heroes: Dictionary = {}
var hero_order: Array[StringName] = [&"runebreaker", &"iron_paladin", &"frost_stalker"]

var selected_stage_idx: int = 1
var start_in_endless: bool = false

var gold: int = 0
var glyph_charges: int = 0
var overcharge_timer: float = 0.0
var kill_combo: int = 0
var combo_timer: float = 0.0
var perk_mods: Dictionary = {}


func _ready() -> void:
	_load_skills()
	_load_heroes()
	gold = int(SaveManager.data["gold"])
	reset_run()


func _process(delta: float) -> void:
	if overcharge_timer > 0.0:
		overcharge_timer = maxf(0.0, overcharge_timer - delta)
		if overcharge_timer == 0.0:
			EventBus.overcharge_changed.emit(false)
	if combo_timer > 0.0:
		combo_timer = maxf(0.0, combo_timer - delta)
		if combo_timer == 0.0:
			kill_combo = 0


func register_kill() -> int:
	kill_combo += 1
	combo_timer = 3.8
	return kill_combo


func _load_skills() -> void:
	for p in [
		"res://resources/skills/arcane_ward.tres",
		"res://resources/skills/cinder_meteor.tres",
		"res://resources/skills/arc_tempest.tres",
		"res://resources/skills/rune_shatter.tres",
		"res://resources/skills/aegis_bash.tres",
		"res://resources/skills/titan_breaker.tres",
		"res://resources/skills/consecrated_slam.tres",
		"res://resources/skills/oath_of_valor.tres",
		"res://resources/skills/frost_nova.tres",
		"res://resources/skills/glacial_shuriken.tres",
		"res://resources/skills/shadow_blink.tres",
		"res://resources/skills/blizzard_flurry.tres",
	]:
		var res := load(p) as SkillData
		if res != null:
			all_skills[res.id] = res


func _load_heroes() -> void:
	for p in [
		"res://resources/heroes/runebreaker.tres",
		"res://resources/heroes/iron_paladin.tres",
		"res://resources/heroes/frost_stalker.tres",
	]:
		var res := load(p) as HeroData
		if res != null:
			all_heroes[res.id] = res


func get_selected_hero() -> HeroData:
	var hid := StringName(SaveManager.data.get("selected_hero_id", "runebreaker"))
	if all_heroes.has(hid):
		return all_heroes[hid] as HeroData
	return all_heroes[&"runebreaker"] as HeroData


func select_hero(hero_id: StringName) -> void:
	if not all_heroes.has(hero_id):
		return
	SaveManager.data["selected_hero_id"] = String(hero_id)
	var hero := all_heroes[hero_id] as HeroData
	if hero.default_loadout.size() == 4:
		var eq: Array = []
		for sid in hero.default_loadout:
			eq.append(String(sid))
		SaveManager.data["equipped_loadout"] = eq
	SaveManager.save_now()
	EventBus.loadout_preset_changed.emit(hero.display_name)


func get_stat_level(stat_key: String) -> int:
	return int(SaveManager.data["stat_levels"].get(stat_key, 0))


func get_stat_upgrade_cost(stat_key: String) -> int:
	var base := {"hp": 40, "auto_dmg": 45, "skill_power": 55, "mana_regen": 50}
	var lv: int = get_stat_level(stat_key)
	return int(round(float(base.get(stat_key, 50)) * pow(1.35, float(lv))))


func upgrade_stat(stat_key: String) -> bool:
	var lv: int = get_stat_level(stat_key)
	if lv >= 15:
		return false
	var cost: int = get_stat_upgrade_cost(stat_key)
	if gold < cost:
		return false
	gold -= cost
	SaveManager.data["gold"] = gold
	SaveManager.data["stat_levels"][stat_key] = lv + 1
	SaveManager.save_now()
	EventBus.gold_changed.emit(gold)
	return true


func get_skill_power_mult() -> float:
	var base: float = 1.0 + float(get_stat_level("skill_power")) * 0.08
	if has_item("ring_cinder"):
		base += 0.15
	return base


func has_item(item_id: String) -> bool:
	var items: Array = SaveManager.data.get("owned_items", [])
	return items.has(item_id)


func get_revive_potions() -> int:
	return clampi(int(SaveManager.data.get("revive_potions", 0)), 0, ShopCatalog.MAX_REVIVE_POTIONS)


func buy_item(item_id: String) -> bool:
	var spec: Dictionary = ShopCatalog.get_item(item_id)
	if spec.is_empty():
		return false
	var cost: int = int(spec["cost"])
	if gold < cost:
		return false
	if bool(spec.get("consumable", false)):
		var cur: int = get_revive_potions()
		if cur >= ShopCatalog.MAX_REVIVE_POTIONS:
			return false
		gold -= cost
		SaveManager.data["gold"] = gold
		SaveManager.data["revive_potions"] = cur + 1
	else:
		if has_item(item_id):
			return false
		gold -= cost
		SaveManager.data["gold"] = gold
		var items: Array = SaveManager.data.get("owned_items", [])
		items.append(item_id)
		SaveManager.data["owned_items"] = items
	SaveManager.save_now()
	EventBus.gold_changed.emit(gold)
	return true


func consume_revive_potion() -> bool:
	var cur: int = get_revive_potions()
	if cur <= 0:
		return false
	SaveManager.data["revive_potions"] = cur - 1
	SaveManager.save_now()
	return true


func get_skill_level(skill_id: StringName) -> int:
	return int(SaveManager.data["skill_levels"].get(String(skill_id), 1))


func get_skill_upgrade_cost(skill_id: StringName) -> int:
	var costs := [120, 280, 560, 1000]
	var lv: int = get_skill_level(skill_id)
	if lv >= 5:
		return 0
	return int(costs[clampi(lv - 1, 0, costs.size() - 1)])


func upgrade_skill(skill_id: StringName) -> bool:
	var lv: int = get_skill_level(skill_id)
	if lv >= 5:
		return false
	var cost: int = get_skill_upgrade_cost(skill_id)
	if gold < cost:
		return false
	gold -= cost
	SaveManager.data["gold"] = gold
	SaveManager.data["skill_levels"][String(skill_id)] = lv + 1
	SaveManager.save_now()
	EventBus.gold_changed.emit(gold)
	return true


func get_equipped_skills() -> Array[SkillData]:
	var result: Array[SkillData] = []
	for sid_v in SaveManager.data["equipped_loadout"]:
		var sid := StringName(String(sid_v))
		if all_skills.has(sid):
			result.append(all_skills[sid] as SkillData)
	if result.size() < 4:
		result.clear()
		var hero: HeroData = get_selected_hero()
		for sid_s in hero.default_loadout:
			var sn := StringName(sid_s)
			if all_skills.has(sn):
				result.append(all_skills[sn] as SkillData)
	return result


func toggle_preset() -> void:
	var cur := StringName(SaveManager.data.get("selected_hero_id", "runebreaker"))
	var idx: int = hero_order.find(cur)
	var next_id: StringName = hero_order[(idx + 1) % hero_order.size()]
	select_hero(next_id)


func get_preset_name() -> String:
	return get_selected_hero().display_name


func is_sfx_muted() -> bool:
	return bool(SaveManager.data.get("sfx_muted", false))


func toggle_sfx_muted() -> bool:
	var next_val: bool = not is_sfx_muted()
	SaveManager.data["sfx_muted"] = next_val
	SaveManager.save_now()
	return next_val


func reset_run() -> void:
	glyph_charges = 2 if has_item("seal_start") else 0
	overcharge_timer = 0.0
	kill_combo = 0
	combo_timer = 0.0
	perk_mods = {
		"auto_rate_mult": 1.0,
		"auto_dmg_mult": 1.0,
		"mana_regen_bonus": 0.0,
		"mana_on_hit_bonus": 0.0,
		"move_speed_mult": 1.0,
		"shatter_mult": 1.0,
		"overcharge_free_mana": 0.0,
		"parry_heal_pct": 0.0,
		"double_shot_chance": 0.0,
		"cinder_radius_mult": 1.0,
		"frost_radius_mult": 1.0,
		"skill_dmg_mult": 1.0,
		"siphon_on_kill": 3.0 if has_item("scythe_soul") else 0.0,
	}
	EventBus.gold_changed.emit(gold)
	EventBus.glyph_charges_changed.emit(glyph_charges, MAX_GLYPH_CHARGES)
	EventBus.overcharge_changed.emit(false)


func add_gold(amount: int) -> void:
	gold += amount
	SaveManager.data["gold"] = gold
	EventBus.gold_changed.emit(gold)


func record_stage_clear(stage_idx: int, bonus_gold: int) -> void:
	add_gold(bonus_gold)
	if stage_idx >= int(SaveManager.data["max_unlocked_stage"]) and stage_idx < 10:
		SaveManager.data["max_unlocked_stage"] = stage_idx + 1
	elif stage_idx >= 10:
		SaveManager.data["max_unlocked_stage"] = 10
	SaveManager.save_now()


func record_endless_wave(wave_idx: int) -> void:
	if wave_idx > int(SaveManager.data["endless_best_wave"]):
		SaveManager.data["endless_best_wave"] = wave_idx
	SaveManager.save_now()


func add_glyph_charge(amount: int = 1) -> void:
	glyph_charges = clampi(glyph_charges + amount, 0, MAX_GLYPH_CHARGES)
	EventBus.glyph_charges_changed.emit(glyph_charges, MAX_GLYPH_CHARGES)


func consume_awakened() -> bool:
	if glyph_charges >= MAX_GLYPH_CHARGES:
		glyph_charges = 0
		EventBus.glyph_charges_changed.emit(glyph_charges, MAX_GLYPH_CHARGES)
		return true
	return false


func lose_glyph_charge(amount: int = 1) -> void:
	if glyph_charges > 0:
		glyph_charges = clampi(glyph_charges - amount, 0, MAX_GLYPH_CHARGES)
		EventBus.glyph_charges_changed.emit(glyph_charges, MAX_GLYPH_CHARGES)


func trigger_overcharge() -> void:
	var was_active := overcharge_timer > 0.0
	overcharge_timer = OVERCHARGE_DURATION
	if not was_active:
		EventBus.overcharge_changed.emit(true)


func is_overcharge_active() -> bool:
	return overcharge_timer > 0.0


func consume_overcharge() -> bool:
	if overcharge_timer > 0.0:
		overcharge_timer = 0.0
		EventBus.overcharge_changed.emit(false)
		return true
	return false


func apply_perk(perk: PerkData) -> void:
	var key: String = String(perk.stat_key)
	if not perk_mods.has(key):
		return
	if key.ends_with("_mult"):
		perk_mods[key] = float(perk_mods[key]) * (1.0 + perk.value)
	else:
		perk_mods[key] = float(perk_mods[key]) + perk.value
