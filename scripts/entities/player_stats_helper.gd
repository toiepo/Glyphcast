class_name PlayerStatsHelper
extends RefCounted

const _Prog := preload("res://scripts/data/progression_service.gd")
const _Equip := preload("res://scripts/data/equipment_service.gd")


static func get_sig_level(hero_id: StringName) -> int:
	return _Prog.get_signature_level(hero_id)


static func compute_crit_roll() -> float:
	var cc: float = _Prog.get_crit_chance()
	return 1.5 if (cc > 0.0 and randf() < cc) else 1.0


static func compute_max_hp(hero: HeroData) -> float:
	var hm: Dictionary = _Prog.get_hero_stat_mults(hero.id)
	var gear: Dictionary = _Equip.get_hero_gear_bonuses(hero.id)
	var sig_mult: float = 1.0 + (float(get_sig_level(&"iron_paladin")) * 0.05 if hero.id == &"iron_paladin" else 0.0)
	var base: float = hero.base_hp + float(GameState.get_stat_level("hp")) * 15.0 + (30.0 if GameState.has_item("cloak_steel") else 0.0) + float(gear.get("hp", 0.0))
	return base * float(hm["hp_mult"]) * sig_mult


static func compute_move_speed(hero: HeroData) -> float:
	var hm: Dictionary = _Prog.get_hero_stat_mults(hero.id)
	var gear: Dictionary = _Equip.get_hero_gear_bonuses(hero.id)
	var sig_spd: float = 1.0 + (float(get_sig_level(&"frost_stalker")) * 0.03 if hero.id == &"frost_stalker" else 0.0)
	var item_spd: float = 1.15 if GameState.has_item("boots_north") else 1.0
	var perk_spd: float = float(GameState.perk_mods.get("move_speed_mult", 1.0))
	return (hero.base_speed + float(hm["speed_bonus"]) + float(gear.get("spd", 0.0))) * perk_spd * item_spd * sig_spd


static func compute_mana_regen(hero: HeroData) -> float:
	var gear: Dictionary = _Equip.get_hero_gear_bonuses(hero.id)
	var bonus_item: float = 1.2 if GameState.has_item("amulet_mana") else 0.0
	return hero.base_mana_regen + float(GameState.get_stat_level("mana_regen")) * 0.35 + float(GameState.perk_mods.get("mana_regen_bonus", 0.0)) + bonus_item + float(gear.get("mana", 0.0))


static func compute_auto_dmg(hero: HeroData) -> float:
	var hm: Dictionary = _Prog.get_hero_stat_mults(hero.id)
	var gear: Dictionary = _Equip.get_hero_gear_bonuses(hero.id)
	var sig_auto: float = 1.0 + (float(get_sig_level(&"runebreaker")) * 0.06 if hero.id == &"runebreaker" else 0.0)
	var base: float = hero.base_auto_dmg + float(GameState.get_stat_level("auto_dmg")) * 2.5 + float(gear.get("dmg", 0.0))
	return base * float(hm["auto_dmg_mult"]) * float(GameState.perk_mods.get("auto_dmg_mult", 1.0)) * sig_auto * compute_crit_roll()


static func compute_melee_dr() -> float:
	return 0.12 + float(get_sig_level(&"iron_paladin")) * 0.03


static func read_move_vector(joystick: FloatingJoystick) -> Vector2:
	if joystick != null and joystick.move_vector.length() > 0.01:
		return joystick.move_vector
	var kb := Vector2(
		(1.0 if Input.is_key_pressed(KEY_D) else 0.0) - (1.0 if Input.is_key_pressed(KEY_A) else 0.0),
		(1.0 if Input.is_key_pressed(KEY_S) else 0.0) - (1.0 if Input.is_key_pressed(KEY_W) else 0.0)
	)
	return kb.normalized() if kb.length() > 0.0 else Vector2.ZERO
