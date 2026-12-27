class_name SaveSanitizer
extends RefCounted


static func sanitize(data: Dictionary, obj: Dictionary, hero_defaults: Dictionary, all_skill_ids: Array, default_unlocked: Array, global_keys: Array) -> void:
	var prev_ver: int = int(obj.get("schema_version", 1))
	data["gold"] = maxi(0, int(obj.get("gold", 0)))
	data["gems"] = maxi(0, int(obj.get("gems", 350)))
	data["stamina_max"] = 10
	data["stamina"] = clampi(int(obj.get("stamina", 10)), 0, 10)
	data["stamina_last_ts"] = maxi(0, int(obj.get("stamina_last_ts", 0)))
	data["summon_tickets"] = maxi(0, int(obj.get("summon_tickets", 2)))
	data["player_title"] = String(obj.get("player_title", "Kẻ Mang Ấn"))
	var pname: String = String(obj.get("player_name", "Lãng Khách")).strip_edges()
	data["player_name"] = pname.substr(0, 18) if not pname.is_empty() else "Lãng Khách"
	data["joystick_mode"] = clampi(int(obj.get("joystick_mode", 0)), 0, 2)
	data["show_damage_numbers"] = bool(obj.get("show_damage_numbers", true))
	data["checkin_day"] = clampi(int(obj.get("checkin_day", 0)), 0, 7)
	data["checkin_last_date"] = String(obj.get("checkin_last_date", ""))
	data["max_unlocked_stage"] = clampi(int(obj.get("max_unlocked_stage", 1)), 1, 10)
	data["endless_best_wave"] = maxi(0, int(obj.get("endless_best_wave", 0)))
	data["sfx_muted"] = bool(obj.get("sfx_muted", false))
	data["revive_potions"] = clampi(int(obj.get("revive_potions", 0)), 0, 3)
	data["protection_charms"] = clampi(int(obj.get("protection_charms", 0)), 0, 99)
	data["forge_stones"] = clampi(int(obj.get("forge_stones", 48)), 0, 9999)
	data["player_level"] = clampi(int(obj.get("player_level", 1)), 1, 30)
	data["player_xp"] = maxi(0, int(obj.get("player_xp", 0)))
	data["next_item_uid"] = maxi(1, int(obj.get("next_item_uid", 1)))

	if typeof(obj.get("owned_items")) == TYPE_ARRAY:
		var clean_items: Array = []
		for it in (obj["owned_items"] as Array):
			var s_it: String = String(it)
			if not clean_items.has(s_it):
				clean_items.append(s_it)
		data["owned_items"] = clean_items

	var unlocked: Array = default_unlocked.duplicate()
	if prev_ver >= 4 and typeof(obj.get("unlocked_heroes")) == TYPE_ARRAY:
		for uh in (obj["unlocked_heroes"] as Array):
			var suh := String(uh)
			if hero_defaults.has(suh) and not unlocked.has(suh):
				unlocked.append(suh)
	data["unlocked_heroes"] = unlocked

	var hid: String = String(obj.get("selected_hero_id", "runebreaker"))
	if not hero_defaults.has(hid) or not unlocked.has(hid):
		hid = "runebreaker"
	data["selected_hero_id"] = hid

	_load_dicts(data, obj, hero_defaults, all_skill_ids, global_keys)
	_load_v4_arrays(data, obj)
	_load_loadout(data, obj, hid, hero_defaults)


static func _load_dicts(data: Dictionary, obj: Dictionary, hero_defaults: Dictionary, all_skill_ids: Array, global_keys: Array) -> void:
	if typeof(obj.get("stat_levels")) == TYPE_DICTIONARY:
		var sl: Dictionary = obj["stat_levels"]
		for k in ["hp", "auto_dmg", "skill_power", "mana_regen"]:
			data["stat_levels"][k] = clampi(int(sl.get(k, 0)), 0, 15)
	if typeof(obj.get("skill_levels")) == TYPE_DICTIONARY:
		var skl: Dictionary = obj["skill_levels"]
		for k in all_skill_ids:
			data["skill_levels"][k] = clampi(int(skl.get(k, 1)), 1, 5)
	if typeof(obj.get("global_skill_levels")) == TYPE_DICTIONARY:
		var gsl: Dictionary = obj["global_skill_levels"]
		for k in global_keys:
			data["global_skill_levels"][k] = clampi(int(gsl.get(k, 0)), 0, 10)
	for hid in hero_defaults.keys():
		if typeof(obj.get("hero_levels")) == TYPE_DICTIONARY:
			data["hero_levels"][hid] = clampi(int(obj["hero_levels"].get(hid, 1)), 1, 20)
		if typeof(obj.get("hero_xp")) == TYPE_DICTIONARY:
			data["hero_xp"][hid] = maxi(0, int(obj["hero_xp"].get(hid, 0)))
		if typeof(obj.get("hero_shards")) == TYPE_DICTIONARY:
			data["hero_shards"][hid] = maxi(0, int(obj["hero_shards"].get(hid, 0)))
		if typeof(obj.get("hero_stars")) == TYPE_DICTIONARY:
			data["hero_stars"][hid] = clampi(int(obj["hero_stars"].get(hid, 1)), 1, 5)
		if typeof(obj.get("signature_levels")) == TYPE_DICTIONARY:
			data["signature_levels"][hid] = clampi(int(obj["signature_levels"].get(hid, 0)), 0, 5)
		if typeof(obj.get("hidden_skills_unlocked")) == TYPE_DICTIONARY:
			data["hidden_skills_unlocked"][hid] = bool(obj["hidden_skills_unlocked"].get(hid, false))
		if typeof(obj.get("equipped_gear")) == TYPE_DICTIONARY and typeof(obj["equipped_gear"].get(hid)) == TYPE_DICTIONARY:
			var g_src: Dictionary = obj["equipped_gear"][hid]
			for sk in ["weapon", "armor", "accessory"]:
				data["equipped_gear"][hid][sk] = String(g_src.get(sk, ""))


static func _load_v4_arrays(data: Dictionary, obj: Dictionary) -> void:
	if typeof(obj.get("shop_bought")) == TYPE_DICTIONARY:
		var sb: Dictionary = {}
		for sk in (obj["shop_bought"] as Dictionary).keys():
			sb[String(sk)] = maxi(0, int(obj["shop_bought"][sk]))
		data["shop_bought"] = sb
	if typeof(obj.get("quest_progress")) == TYPE_DICTIONARY:
		var qp: Dictionary = {}
		for qk in (obj["quest_progress"] as Dictionary).keys():
			qp[String(qk)] = maxi(0, int(obj["quest_progress"][qk]))
		data["quest_progress"] = qp
	if typeof(obj.get("claimed_quests")) == TYPE_ARRAY:
		var cq: Array = []
		for qid in (obj["claimed_quests"] as Array):
			var sq := String(qid)
			if not cq.has(sq):
				cq.append(sq)
		data["claimed_quests"] = cq
	for arr_key in ["claimed_mails", "deleted_mails", "claimed_milestones", "redeemed_codes", "unlocked_glyphs", "equipped_glyphs"]:
		if typeof(obj.get(arr_key)) == TYPE_ARRAY:
			var clean_arr: Array = []
			for val in (obj[arr_key] as Array):
				var sv := String(val)
				if not clean_arr.has(sv):
					clean_arr.append(sv)
			data[arr_key] = clean_arr
	if typeof(obj.get("inventory")) == TYPE_ARRAY:
		var inv: Array = []
		for it in (obj["inventory"] as Array):
			if inv.size() >= 24:
				break
			if typeof(it) == TYPE_DICTIONARY and (it as Dictionary).has("template_id"):
				var d := (it as Dictionary).duplicate()
				d["enhance_level"] = clampi(int(d.get("enhance_level", 0)), 0, 15)
				d["rarity"] = clampi(int(d.get("rarity", 0)), 0, 4)
				inv.append(d)
		data["inventory"] = inv


static func _load_loadout(data: Dictionary, obj: Dictionary, hid: String, hero_defaults: Dictionary) -> void:
	var valid_loadout: bool = false
	var allowed: Array = hero_defaults[hid]
	if typeof(obj.get("equipped_loadout")) == TYPE_ARRAY:
		var eq: Array = obj["equipped_loadout"]
		if eq.size() == 4:
			var seen: Dictionary = {}
			valid_loadout = true
			for item in eq:
				var s_item: String = String(item)
				if not allowed.has(s_item) or seen.has(s_item):
					valid_loadout = false
					break
				seen[s_item] = true
			if valid_loadout:
				data["equipped_loadout"] = eq.duplicate()
	if not valid_loadout:
		data["equipped_loadout"] = (hero_defaults[hid] as Array).duplicate()
