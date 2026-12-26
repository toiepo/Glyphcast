class_name QuestService
extends RefCounted

const _QCat := preload("res://scripts/data/quest_catalog.gd")
const _Prog := preload("res://scripts/data/progression_service.gd")
const _Equip := preload("res://scripts/data/equipment_service.gd")


static func get_progress(quest_id: String) -> int:
	var q: Dictionary = _QCat.get_quest(quest_id)
	if q.is_empty():
		return 0
	var p_map: Dictionary = SaveManager.data.get("quest_progress", {})
	var kind: String = String(q["kind"])
	if kind == "boss_or_kills_35":
		if int(p_map.get("boss_any", 0)) >= 1:
			return int(q["target_count"])
		return int(p_map.get("kills", 0))
	return int(p_map.get(kind, 0))


static func is_claimed(quest_id: String) -> bool:
	var claimed: Array = SaveManager.data.get("claimed_quests", [])
	return claimed.has(quest_id)


static func is_level_met(quest_id: String) -> bool:
	var q: Dictionary = _QCat.get_quest(quest_id)
	if q.is_empty():
		return false
	return _Prog.get_player_level() >= int(q["req_player_level"])


static func can_claim(quest_id: String) -> bool:
	if is_claimed(quest_id):
		return false
	var q: Dictionary = _QCat.get_quest(quest_id)
	if q.is_empty():
		return false
	return is_level_met(quest_id) and get_progress(quest_id) >= int(q["target_count"])


static func claim_quest(quest_id: String) -> bool:
	if not can_claim(quest_id):
		return false
	var q: Dictionary = _QCat.get_quest(quest_id)
	var claimed: Array = SaveManager.data.get("claimed_quests", [])
	claimed.append(quest_id)
	SaveManager.data["claimed_quests"] = claimed

	var r_gold: int = int(q["reward_gold"])
	if r_gold > 0:
		GameState.add_gold(r_gold)
	var r_xp: int = int(q["reward_xp"])
	if r_xp > 0:
		_Prog.add_player_xp(r_xp)
	var r_charms: int = int(q["reward_charms"])
	if r_charms > 0:
		var cur_c: int = int(SaveManager.data.get("protection_charms", 0))
		SaveManager.data["protection_charms"] = mini(99, cur_c + r_charms)
	if bool(q.get("reward_rare_equip", false)):
		var h_cls := String(GameState.get_selected_hero().hero_class)
		var item: Dictionary = _Equip.create_item_instance(h_cls, "weapon", 2)
		_Equip.add_to_inventory_or_salvage(item)
	var unlock_hid: String = String(q.get("unlock_hero_id", ""))
	if not unlock_hid.is_empty():
		_Prog.unlock_hero_free(StringName(unlock_hid))
	SaveManager.save_now()
	EventBus.quest_updated.emit(StringName(quest_id))
	return true


static func record_kill(count: int = 1) -> void:
	_add_progress("kills", count)


static func record_combo(combo: int) -> void:
	_max_progress("max_combo", combo)


static func record_stage_clear(stage_idx: int) -> void:
	_max_progress("stage_clear", stage_idx)


static func record_enhance_level(level: int) -> void:
	_max_progress("enhance_level", level)


static func record_boss_kill(archetype: int) -> void:
	_add_progress("boss_any", 1)
	if archetype == 5: # EnemyData.Archetype.BOSS_WARDEN
		_add_progress("boss_warden", 1)
	elif archetype == 6: # EnemyData.Archetype.BOSS_ARCHLICH
		_add_progress("boss_archlich", 1)


static func _add_progress(kind: String, amount: int) -> void:
	var p_map: Dictionary = SaveManager.data.get("quest_progress", {})
	p_map[kind] = int(p_map.get(kind, 0)) + amount
	SaveManager.data["quest_progress"] = p_map
	EventBus.quest_updated.emit(StringName(kind))


static func _max_progress(kind: String, val: int) -> void:
	var p_map: Dictionary = SaveManager.data.get("quest_progress", {})
	if val > int(p_map.get(kind, 0)):
		p_map[kind] = val
		SaveManager.data["quest_progress"] = p_map
		EventBus.quest_updated.emit(StringName(kind))
