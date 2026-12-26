class_name EquipmentService
extends RefCounted

const _Cat := preload("res://scripts/data/equipment_catalog.gd")
const MAX_INVENTORY: int = 24


static func create_item_instance(hero_class: String, slot_key: String = "", rarity: int = 0) -> Dictionary:
	var chosen_slot: String = slot_key
	if chosen_slot.is_empty() or not _Cat.SLOTS.has(chosen_slot):
		chosen_slot = _Cat.SLOTS[randi() % _Cat.SLOTS.size()]
	var tid: String = "%s_%s" % [hero_class, chosen_slot]
	if not _Cat.TEMPLATES.has(tid):
		tid = "mage_weapon"
		hero_class = "mage"
		chosen_slot = "weapon"
	var uid_num: int = maxi(1, int(SaveManager.data.get("next_item_uid", 1)))
	SaveManager.data["next_item_uid"] = uid_num + 1
	return {
		"uid": "eq_%d" % uid_num,
		"template_id": tid,
		"hero_class": hero_class,
		"slot": chosen_slot,
		"rarity": clampi(rarity, 0, 4),
		"enhance_level": 0,
	}


static func get_inventory() -> Array:
	return SaveManager.data.get("inventory", [])


static func find_item(item_uid: String) -> Dictionary:
	for it in get_inventory():
		if it is Dictionary and String(it.get("uid", "")) == item_uid:
			return it
	return {}


static func is_item_equipped(item_uid: String) -> bool:
	var eq_map: Dictionary = SaveManager.data.get("equipped_gear", {})
	for hid in eq_map.keys():
		var slots: Dictionary = eq_map[hid]
		for sk in _Cat.SLOTS:
			if String(slots.get(sk, "")) == item_uid:
				return true
	return false


static func add_to_inventory_or_salvage(item: Dictionary) -> bool:
	var inv: Array = get_inventory()
	if inv.size() >= MAX_INVENTORY:
		GameState.add_gold(_Cat.get_salvage_value(item))
		SaveManager.save_now()
		return false
	inv.append(item)
	SaveManager.data["inventory"] = inv
	SaveManager.save_now()
	EventBus.loot_picked_up.emit(item)
	return true


static func equip_item(hero_id: StringName, item_uid: String) -> bool:
	var hero := GameState.all_heroes.get(hero_id) as HeroData
	var item: Dictionary = find_item(item_uid)
	if hero == null or item.is_empty():
		return false
	if String(hero.hero_class) != String(item.get("hero_class", "")):
		return false
	var eq_map: Dictionary = SaveManager.data.get("equipped_gear", {})
	var hid_s := String(hero_id)
	if not eq_map.has(hid_s) or typeof(eq_map[hid_s]) != TYPE_DICTIONARY:
		eq_map[hid_s] = {"weapon": "", "armor": "", "accessory": ""}
	var slot_k: String = String(item.get("slot", "weapon"))
	eq_map[hid_s][slot_k] = item_uid
	SaveManager.data["equipped_gear"] = eq_map
	SaveManager.save_now()
	EventBus.equipment_changed.emit(hero_id)
	return true


static func unequip_slot(hero_id: StringName, slot_key: String) -> bool:
	var eq_map: Dictionary = SaveManager.data.get("equipped_gear", {})
	var hid_s := String(hero_id)
	if not eq_map.has(hid_s):
		return false
	eq_map[hid_s][slot_key] = ""
	SaveManager.data["equipped_gear"] = eq_map
	SaveManager.save_now()
	EventBus.equipment_changed.emit(hero_id)
	return true


static func get_equipped_items(hero_id: StringName) -> Dictionary:
	var eq_map: Dictionary = SaveManager.data.get("equipped_gear", {})
	var slots: Dictionary = eq_map.get(String(hero_id), {})
	var out: Dictionary = {}
	for sk in _Cat.SLOTS:
		var uid: String = String(slots.get(sk, ""))
		out[sk] = find_item(uid) if not uid.is_empty() else {}
	return out


static func get_hero_gear_bonuses(hero_id: StringName) -> Dictionary:
	var total := {"hp": 0.0, "dmg": 0.0, "skill": 0.0, "spd": 0.0, "mana": 0.0}
	var equipped: Dictionary = get_equipped_items(hero_id)
	for sk in _Cat.SLOTS:
		var item: Dictionary = equipped.get(sk, {})
		if item.is_empty():
			continue
		var st: Dictionary = _Cat.compute_item_stats(item)
		for k in total.keys():
			total[k] = float(total[k]) + float(st[k])
	return total


static func manual_salvage(item_uid: String) -> int:
	if is_item_equipped(item_uid):
		return 0
	var inv: Array = get_inventory()
	for i in range(inv.size()):
		var it := inv[i] as Dictionary
		if String(it.get("uid", "")) == item_uid:
			var refund: int = _Cat.get_salvage_value(it)
			inv.remove_at(i)
			SaveManager.data["inventory"] = inv
			GameState.add_gold(refund)
			SaveManager.save_now()
			EventBus.equipment_changed.emit(GameState.get_selected_hero().id)
			return refund
	return 0


static func get_protection_charms() -> int:
	return clampi(int(SaveManager.data.get("protection_charms", 0)), 0, 99)


static func enhance_item(item_uid: String, use_charm: bool = false, forced_roll: float = -1.0) -> Dictionary:
	var item: Dictionary = find_item(item_uid)
	if item.is_empty():
		return {"ok": false, "reason": "missing", "new_level": 0}
	var lv: int = clampi(int(item.get("enhance_level", 0)), 0, _Cat.MAX_ENHANCE_LEVEL)
	if lv >= _Cat.MAX_ENHANCE_LEVEL:
		return {"ok": false, "reason": "max", "new_level": lv}
	var rarity: int = clampi(int(item.get("rarity", 0)), 0, 4)
	var cost: int = _Cat.get_enhance_cost(lv, rarity)
	if GameState.gold < cost:
		return {"ok": false, "reason": "gold", "new_level": lv}

	GameState.gold -= cost
	SaveManager.data["gold"] = GameState.gold
	var charm_consumed: bool = false
	if lv >= _Cat.HIDDEN_RATE_THRESHOLD and use_charm and get_protection_charms() > 0:
		SaveManager.data["protection_charms"] = get_protection_charms() - 1
		charm_consumed = true

	var rate: float = _Cat.get_enhance_rate(lv)
	var roll: float = randf() if forced_roll < 0.0 else forced_roll
	var succeeded: bool = (roll < rate)
	if succeeded:
		lv += 1
		item["enhance_level"] = lv
		var qs := load("res://scripts/data/quest_service.gd") as Script
		if qs != null:
			qs.call("record_enhance_level", lv)
	elif lv >= _Cat.HIDDEN_RATE_THRESHOLD and not charm_consumed:
		lv = maxi(_Cat.HIDDEN_RATE_THRESHOLD, lv - 1)
		item["enhance_level"] = lv

	SaveManager.save_now()
	EventBus.gold_changed.emit(GameState.gold)
	EventBus.equipment_changed.emit(GameState.get_selected_hero().id)
	return {"ok": true, "success": succeeded, "new_level": lv, "charm_used": charm_consumed}
