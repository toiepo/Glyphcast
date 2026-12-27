class_name ProgressionService
extends RefCounted

const MAX_PLAYER_LEVEL: int = 30
const MAX_HERO_LEVEL: int = 20
const MAX_GLOBAL_SKILL_LEVEL: int = 10
const MAX_SIGNATURE_LEVEL: int = 5
const HIDDEN_SKILL_GOLD_COST: int = 200
const SIGNATURE_COSTS := [140, 260, 420, 620, 880]

static func get_player_level() -> int: return clampi(int(SaveManager.data.get("player_level", 1)), 1, MAX_PLAYER_LEVEL)
static func get_player_xp() -> int: return maxi(0, int(SaveManager.data.get("player_xp", 0)))
static func xp_required_for_level(lv: int) -> int: return 100 + (maxi(1, lv) - 1) * 75
static func get_player_power_mult() -> float: return 1.0 + float(get_player_level() - 1) * 0.02

static func add_player_xp(amount: int) -> bool:
	if amount <= 0:
		return false
	var lv: int = get_player_level()
	var xp: int = get_player_xp() + amount
	var leveled: bool = false
	while lv < MAX_PLAYER_LEVEL and xp >= xp_required_for_level(lv):
		xp -= xp_required_for_level(lv)
		lv += 1
		leveled = true
	SaveManager.data["player_level"] = lv
	SaveManager.data["player_xp"] = 0 if lv >= MAX_PLAYER_LEVEL else xp
	SaveManager.save_now()
	if leveled:
		EventBus.player_leveled_up.emit(lv)
	return leveled

static func is_hero_unlocked(hero_id: StringName) -> bool:
	return (SaveManager.data.get("unlocked_heroes", ["runebreaker", "iron_paladin"]) as Array).has(String(hero_id))

static func can_unlock_hero_by_gold(hero_id: StringName) -> bool:
	if is_hero_unlocked(hero_id):
		return false
	var hero := GameState.all_heroes.get(hero_id) as HeroData
	return hero != null and hero.unlock_gold_cost > 0 and GameState.gold >= hero.unlock_gold_cost

static func unlock_hero_by_gold(hero_id: StringName) -> bool:
	if not can_unlock_hero_by_gold(hero_id):
		return false
	var hero := GameState.all_heroes.get(hero_id) as HeroData
	GameState.add_gold(-hero.unlock_gold_cost)
	return unlock_hero_free(hero_id)

static func unlock_hero_free(hero_id: StringName) -> bool:
	if not GameState.all_heroes.has(hero_id):
		return false
	var arr: Array = SaveManager.data.get("unlocked_heroes", [])
	var sid := String(hero_id)
	if not arr.has(sid):
		arr.append(sid)
		SaveManager.data["unlocked_heroes"] = arr
		SaveManager.save_now()
		EventBus.hero_unlocked.emit(hero_id)
	return true

static func get_global_skill_level(key: String) -> int:
	return clampi(int((SaveManager.data.get("global_skill_levels", {}) as Dictionary).get(key, 0)), 0, MAX_GLOBAL_SKILL_LEVEL)

static func get_global_skill_cost(key: String) -> int:
	var lv: int = get_global_skill_level(key)
	return 0 if lv >= MAX_GLOBAL_SKILL_LEVEL else (80 + lv * 65)

static func upgrade_global_skill(key: String) -> bool:
	var d: Dictionary = SaveManager.data.get("global_skill_levels", {})
	var lv: int = get_global_skill_level(key)
	var cost: int = get_global_skill_cost(key)
	if not d.has(key) or lv >= MAX_GLOBAL_SKILL_LEVEL or GameState.gold < cost:
		return false
	d[key] = lv + 1
	SaveManager.data["global_skill_levels"] = d
	GameState.add_gold(-cost)
	SaveManager.save_now()
	return true

static func get_crit_chance() -> float:
	return float(get_global_skill_level("global_crit")) * 0.025

static func get_global_cdr_reduction() -> float:
	return float(get_global_skill_level("global_cdr")) * 0.025

static func get_greed_mult() -> float:
	return 1.0 + float(get_global_skill_level("global_greed")) * 0.06

static func get_hero_level(hero_id: StringName) -> int:
	return clampi(int((SaveManager.data.get("hero_levels", {}) as Dictionary).get(String(hero_id), 1)), 1, MAX_HERO_LEVEL)

static func hero_xp_required(lv: int) -> int:
	return 80 + (maxi(1, lv) - 1) * 50

static func get_hero_upgrade_cost(hero_id: StringName) -> int:
	var lv: int = get_hero_level(hero_id)
	return 0 if lv >= MAX_HERO_LEVEL else (60 + (lv - 1) * 45)

static func upgrade_hero_level(hero_id: StringName) -> bool:
	var lv: int = get_hero_level(hero_id)
	var cost: int = get_hero_upgrade_cost(hero_id)
	if not is_hero_unlocked(hero_id) or lv >= MAX_HERO_LEVEL or GameState.gold < cost:
		return false
	GameState.add_gold(-cost)
	_set_hero_level(hero_id, lv + 1)
	return true

static func add_hero_xp(hero_id: StringName, amount: int) -> bool:
	if amount <= 0 or not is_hero_unlocked(hero_id):
		return false
	var lv: int = get_hero_level(hero_id)
	var xps: Dictionary = SaveManager.data.get("hero_xp", {})
	var xp: int = maxi(0, int(xps.get(String(hero_id), 0))) + amount
	var leveled: bool = false
	while lv < MAX_HERO_LEVEL and xp >= hero_xp_required(lv):
		xp -= hero_xp_required(lv)
		lv += 1
		leveled = true
	xps[String(hero_id)] = 0 if lv >= MAX_HERO_LEVEL else xp
	SaveManager.data["hero_xp"] = xps
	if leveled:
		_set_hero_level(hero_id, lv)
	else:
		SaveManager.save_now()
	return leveled

static func _set_hero_level(hero_id: StringName, new_lv: int) -> void:
	var lvs: Dictionary = SaveManager.data.get("hero_levels", {})
	lvs[String(hero_id)] = clampi(new_lv, 1, MAX_HERO_LEVEL)
	SaveManager.data["hero_levels"] = lvs
	if new_lv >= 4:
		_grant_hidden_skill(hero_id)
	SaveManager.save_now()
	EventBus.hero_leveled_up.emit(hero_id, new_lv)

static func get_signature_level(hero_id: StringName) -> int:
	return clampi(int((SaveManager.data.get("signature_levels", {}) as Dictionary).get(String(hero_id), 0)), 0, MAX_SIGNATURE_LEVEL)

static func get_signature_upgrade_cost(hero_id: StringName) -> int:
	var lv: int = get_signature_level(hero_id)
	return 0 if lv >= MAX_SIGNATURE_LEVEL else int(SIGNATURE_COSTS[lv])

static func upgrade_signature(hero_id: StringName) -> bool:
	var lv: int = get_signature_level(hero_id)
	var cost: int = get_signature_upgrade_cost(hero_id)
	if not is_hero_unlocked(hero_id) or lv >= MAX_SIGNATURE_LEVEL or GameState.gold < cost:
		return false
	var d: Dictionary = SaveManager.data.get("signature_levels", {})
	d[String(hero_id)] = lv + 1
	SaveManager.data["signature_levels"] = d
	GameState.add_gold(-cost)
	SaveManager.save_now()
	return true

static func is_hidden_skill_unlocked(hero_id: StringName) -> bool:
	return bool((SaveManager.data.get("hidden_skills_unlocked", {}) as Dictionary).get(String(hero_id), false))

static func can_unlock_hidden_skill(hero_id: StringName) -> bool:
	return is_hero_unlocked(hero_id) and not is_hidden_skill_unlocked(hero_id) and get_hero_level(hero_id) >= 2 and GameState.gold >= HIDDEN_SKILL_GOLD_COST

static func unlock_hidden_skill(hero_id: StringName) -> bool:
	if not can_unlock_hidden_skill(hero_id):
		return false
	_grant_hidden_skill(hero_id)
	GameState.add_gold(-HIDDEN_SKILL_GOLD_COST)
	SaveManager.save_now()
	return true

static func _grant_hidden_skill(hero_id: StringName) -> void:
	var d: Dictionary = SaveManager.data.get("hidden_skills_unlocked", {})
	if bool(d.get(String(hero_id), false)):
		return
	d[String(hero_id)] = true
	SaveManager.data["hidden_skills_unlocked"] = d
	var hero := GameState.all_heroes.get(hero_id) as HeroData
	if hero != null and not hero.hidden_skill_id.is_empty():
		EventBus.hidden_skill_unlocked.emit(hero_id, hero.hidden_skill_id)

static func get_combat_skills(hero_id: StringName) -> Array[SkillData]:
	var result: Array[SkillData] = []
	var hero := GameState.all_heroes.get(hero_id) as HeroData
	if hero == null:
		return result
	for sid_s in hero.default_loadout:
		if GameState.all_skills.has(StringName(sid_s)):
			result.append(GameState.all_skills[StringName(sid_s)] as SkillData)
	if is_hidden_skill_unlocked(hero_id) and GameState.all_skills.has(hero.hidden_skill_id):
		result.append(GameState.all_skills[hero.hidden_skill_id] as SkillData)
	return result

static func get_hero_stat_mults(hero_id: StringName) -> Dictionary:
	var h_lv: int = get_hero_level(hero_id)
	var stars: int = clampi(int((SaveManager.data.get("hero_stars", {}) as Dictionary).get(String(hero_id), 1)), 1, 5)
	var star_m: float = 1.0 + float(stars - 1) * 0.12
	var p_mult: float = get_player_power_mult() * star_m
	return {"hp_mult": (1.0 + float(h_lv - 1) * 0.06) * p_mult, "auto_dmg_mult": (1.0 + float(h_lv - 1) * 0.05) * p_mult, "skill_power_mult": (1.0 + float(h_lv - 1) * 0.04) * p_mult, "speed_bonus": float(h_lv - 1) * 1.2}
