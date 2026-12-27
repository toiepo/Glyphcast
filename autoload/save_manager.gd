extends Node

const _Sanitizer := preload("res://scripts/data/save_sanitizer.gd")

const SAVE_PATH: String = "user://save_v1.json"
const SAVE_TMP_PATH: String = "user://save_v1.json.tmp"
const SCHEMA_VERSION: int = 4

const DEFAULT_UNLOCKED_HEROES := ["runebreaker", "iron_paladin"]
const GLOBAL_SKILL_KEYS := ["global_crit", "global_cdr", "global_greed"]

const ALL_SKILL_IDS := [
	"arcane_ward", "cinder_meteor", "arc_tempest", "rune_shatter", "arcane_cataclysm",
	"aegis_bash", "titan_breaker", "consecrated_slam", "oath_of_valor", "divine_judgment",
	"frost_nova", "glacial_shuriken", "shadow_blink", "blizzard_flurry", "absolute_zero",
	"crescent_parry", "tempest_iaido", "whirlwind_blade", "heaven_cleave", "phantom_nine_slashes",
	"thorn_snare", "piercing_gale_arrow", "emerald_arrow_rain", "spirit_wind_step", "verdant_skyfall",
]

const HERO_DEFAULTS := {
	"runebreaker": ["arcane_ward", "cinder_meteor", "arc_tempest", "rune_shatter"],
	"iron_paladin": ["aegis_bash", "titan_breaker", "consecrated_slam", "oath_of_valor"],
	"frost_stalker": ["frost_nova", "glacial_shuriken", "shadow_blink", "blizzard_flurry"],
	"sword_master": ["crescent_parry", "tempest_iaido", "whirlwind_blade", "heaven_cleave"],
	"sylvan_ranger": ["thorn_snare", "piercing_gale_arrow", "emerald_arrow_rain", "spirit_wind_step"],
}

var data: Dictionary = {}


func _ready() -> void:
	load_save()


func _default_data() -> Dictionary:
	var sk_levels := {}
	for sid in ALL_SKILL_IDS:
		sk_levels[sid] = 1
	var h_levels := {}
	var h_xp := {}
	var sig_levels := {}
	var hidden_map := {}
	var eq_gear := {}
	var h_shards := {}
	var h_stars := {}
	for hid in HERO_DEFAULTS.keys():
		h_levels[hid] = 1
		h_xp[hid] = 0
		sig_levels[hid] = 0
		hidden_map[hid] = false
		eq_gear[hid] = {"weapon": "", "armor": "", "accessory": ""}
		h_shards[hid] = 0
		h_stars[hid] = 1
	return {
		"schema_version": SCHEMA_VERSION,
		"gold": 0,
		"gems": 350,
		"stamina": 10,
		"stamina_max": 10,
		"stamina_last_ts": 0,
		"summon_tickets": 2,
		"player_name": "Lãng Khách",
		"player_title": "Kẻ Mang Ấn",
		"joystick_mode": 0,
		"show_damage_numbers": true,
		"max_unlocked_stage": 1,
		"endless_best_wave": 0,
		"selected_hero_id": "runebreaker",
		"unlocked_heroes": DEFAULT_UNLOCKED_HEROES.duplicate(),
		"player_level": 1,
		"player_xp": 0,
		"hero_levels": h_levels,
		"hero_xp": h_xp,
		"hero_shards": h_shards,
		"hero_stars": h_stars,
		"global_skill_levels": {"global_crit": 0, "global_cdr": 0, "global_greed": 0},
		"signature_levels": sig_levels,
		"hidden_skills_unlocked": hidden_map,
		"sfx_muted": false,
		"owned_items": [],
		"unlocked_glyphs": [],
		"equipped_glyphs": [],
		"forge_stones": 48,
		"revive_potions": 0,
		"protection_charms": 0,
		"stat_levels": {"hp": 0, "auto_dmg": 0, "skill_power": 0, "mana_regen": 0},
		"skill_levels": sk_levels,
		"unlocked_skills": ALL_SKILL_IDS.duplicate(),
		"equipped_loadout": HERO_DEFAULTS["runebreaker"].duplicate(),
		"quest_progress": {},
		"claimed_quests": [],
		"claimed_mails": [],
		"deleted_mails": [],
		"claimed_milestones": [],
		"shop_bought": {},
		"checkin_day": 0,
		"checkin_last_date": "",
		"redeemed_codes": [],
		"inventory": [],
		"equipped_gear": eq_gear,
		"next_item_uid": 1,
	}


func load_save() -> void:
	data = _default_data()
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var raw: String = FileAccess.get_file_as_string(SAVE_PATH)
	var parsed: Variant = JSON.parse_string(raw)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("SaveManager: corrupt save file, using defaults")
		return
	_Sanitizer.sanitize(data, parsed as Dictionary, HERO_DEFAULTS, ALL_SKILL_IDS, DEFAULT_UNLOCKED_HEROES, GLOBAL_SKILL_KEYS)


func save_now() -> void:
	data["schema_version"] = SCHEMA_VERSION
	var json_str: String = JSON.stringify(data)
	var f := FileAccess.open(SAVE_TMP_PATH, FileAccess.WRITE)
	if f == null:
		push_error("SaveManager: cannot write temp save")
		return
	f.store_string(json_str)
	f.close()
	var dir := DirAccess.open("user://")
	if dir != null:
		if dir.file_exists("save_v1.json"):
			dir.remove("save_v1.json")
		dir.rename("save_v1.json.tmp", "save_v1.json")
