extends Node

const SAVE_PATH: String = "user://save_v1.json"
const SAVE_TMP_PATH: String = "user://save_v1.json.tmp"
const SCHEMA_VERSION: int = 3

const ALL_SKILL_IDS := [
	"arcane_ward", "cinder_meteor", "arc_tempest", "rune_shatter",
	"aegis_bash", "titan_breaker", "consecrated_slam", "oath_of_valor",
	"frost_nova", "glacial_shuriken", "shadow_blink", "blizzard_flurry",
]

const HERO_DEFAULTS := {
	"runebreaker": ["arcane_ward", "cinder_meteor", "arc_tempest", "rune_shatter"],
	"iron_paladin": ["aegis_bash", "titan_breaker", "consecrated_slam", "oath_of_valor"],
	"frost_stalker": ["frost_nova", "glacial_shuriken", "shadow_blink", "blizzard_flurry"],
}

var data: Dictionary = {}


func _ready() -> void:
	load_save()


func _default_data() -> Dictionary:
	var sk_levels := {}
	for sid in ALL_SKILL_IDS:
		sk_levels[sid] = 1
	return {
		"schema_version": SCHEMA_VERSION,
		"gold": 0,
		"max_unlocked_stage": 1,
		"endless_best_wave": 0,
		"selected_hero_id": "runebreaker",
		"sfx_muted": false,
		"owned_items": [],
		"revive_potions": 0,
		"stat_levels": {
			"hp": 0,
			"auto_dmg": 0,
			"skill_power": 0,
			"mana_regen": 0,
		},
		"skill_levels": sk_levels,
		"unlocked_skills": ALL_SKILL_IDS.duplicate(),
		"equipped_loadout": HERO_DEFAULTS["runebreaker"].duplicate(),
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
	var obj := parsed as Dictionary
	data["gold"] = maxi(0, int(obj.get("gold", 0)))
	data["max_unlocked_stage"] = clampi(int(obj.get("max_unlocked_stage", 1)), 1, 10)
	data["endless_best_wave"] = maxi(0, int(obj.get("endless_best_wave", 0)))
	data["sfx_muted"] = bool(obj.get("sfx_muted", false))
	data["revive_potions"] = clampi(int(obj.get("revive_potions", 0)), 0, 3)
	if typeof(obj.get("owned_items")) == TYPE_ARRAY:
		var clean_items: Array = []
		for it in (obj["owned_items"] as Array):
			var s_it: String = String(it)
			if not clean_items.has(s_it):
				clean_items.append(s_it)
		data["owned_items"] = clean_items

	var hid: String = String(obj.get("selected_hero_id", "runebreaker"))
	if not HERO_DEFAULTS.has(hid):
		hid = "runebreaker"
	data["selected_hero_id"] = hid

	if typeof(obj.get("stat_levels")) == TYPE_DICTIONARY:
		var sl: Dictionary = obj["stat_levels"]
		for k in ["hp", "auto_dmg", "skill_power", "mana_regen"]:
			data["stat_levels"][k] = clampi(int(sl.get(k, 0)), 0, 15)

	if typeof(obj.get("skill_levels")) == TYPE_DICTIONARY:
		var skl: Dictionary = obj["skill_levels"]
		for k in ALL_SKILL_IDS:
			data["skill_levels"][k] = clampi(int(skl.get(k, 1)), 1, 5)

	var valid_loadout: bool = false
	if typeof(obj.get("equipped_loadout")) == TYPE_ARRAY:
		var eq: Array = obj["equipped_loadout"]
		if eq.size() == 4:
			valid_loadout = true
			for item in eq:
				if not ALL_SKILL_IDS.has(String(item)):
					valid_loadout = false
					break
			if valid_loadout:
				data["equipped_loadout"] = eq.duplicate()
	if not valid_loadout:
		data["equipped_loadout"] = HERO_DEFAULTS[hid].duplicate()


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
