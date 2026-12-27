class_name ChapterCatalog
extends RefCounted

const CONFIG_PATH := "res://resources/chapters/chapters_config.json"

static var _chapters_cache: Array[Dictionary] = []


static func get_chapters() -> Array[Dictionary]:
	if not _chapters_cache.is_empty():
		return _chapters_cache
	_chapters_cache.clear()
	if not FileAccess.file_exists(CONFIG_PATH):
		push_warning("ChapterCatalog: missing " + CONFIG_PATH)
		return _chapters_cache
	var raw: String = FileAccess.get_file_as_string(CONFIG_PATH)
	var parsed: Variant = JSON.parse_string(raw)
	if typeof(parsed) == TYPE_ARRAY:
		for entry in (parsed as Array):
			if typeof(entry) == TYPE_DICTIONARY:
				_chapters_cache.append((entry as Dictionary).duplicate(true))
	return _chapters_cache


static func get_chapter_by_index(idx: int) -> Dictionary:
	for ch in get_chapters():
		if int(ch.get("chapter_index", 0)) == idx:
			return ch
	var all_c := get_chapters()
	return all_c[0] if not all_c.is_empty() else {}


static func get_chapter_for_stage(stage_idx: int) -> Dictionary:
	var best: Dictionary = {}
	for ch in get_chapters():
		var st_id: int = int(ch.get("stage_id", 1))
		if stage_idx >= st_id:
			best = ch
	if best.is_empty():
		var all_c := get_chapters()
		return all_c[0] if not all_c.is_empty() else {}
	return best


static func get_chapter_by_boss_id(boss_id: String) -> Dictionary:
	for ch in get_chapters():
		if String(ch.get("boss_id", "")) == boss_id:
			return ch
	return {}


static func get_accent_color(ch: Dictionary) -> Color:
	var hex: String = String(ch.get("accent_color", "#22D3EE"))
	return Color.html(hex) if not hex.is_empty() else Color(0.13, 0.83, 0.93)


static func get_dialogue(boss_id: String, phase_key: String) -> String:
	var ch := get_chapter_by_boss_id(boss_id)
	var dlg: Dictionary = ch.get("boss_dialogues", {})
	return String(dlg.get(phase_key, ""))


static func get_cleared_chapter_count() -> int:
	var mx: int = int(SaveManager.data.get("max_unlocked_stage", 1))
	var cnt: int = 0
	for ch in get_chapters():
		var st_id: int = int(ch.get("stage_id", 1))
		var gid: String = String(ch.get("reward_glyph_id", ""))
		if mx > st_id or is_glyph_unlocked(gid):
			cnt += 1
	return cnt


static func get_all_glyphs() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for ch in get_chapters():
		var gid: String = String(ch.get("reward_glyph_id", ""))
		if gid.is_empty():
			continue
		out.append({
			"id": gid,
			"name": String(ch.get("reward_glyph_name", gid)),
			"desc": String(ch.get("reward_glyph_desc", "")),
			"accent": String(ch.get("accent_color", "#22D3EE")),
			"chapter": String(ch.get("short_name", "")),
		})
	return out


static func is_glyph_unlocked(glyph_id: String) -> bool:
	if glyph_id.is_empty():
		return false
	var arr: Array = SaveManager.data.get("unlocked_glyphs", [])
	return arr.has(glyph_id)


static func unlock_glyph(glyph_id: String) -> bool:
	if glyph_id.is_empty():
		return false
	var arr: Array = SaveManager.data.get("unlocked_glyphs", [])
	if arr.has(glyph_id):
		return false
	arr.append(glyph_id)
	SaveManager.data["unlocked_glyphs"] = arr
	SaveManager.save_now()
	return true


static func get_equipped_glyphs() -> Array:
	return SaveManager.data.get("equipped_glyphs", [])


static func toggle_equip_glyph(glyph_id: String) -> bool:
	if not is_glyph_unlocked(glyph_id):
		return false
	var eq: Array = SaveManager.data.get("equipped_glyphs", [])
	if eq.has(glyph_id):
		eq.erase(glyph_id)
	else:
		if eq.size() >= 2:
			eq.pop_front()
		eq.append(glyph_id)
	SaveManager.data["equipped_glyphs"] = eq
	SaveManager.save_now()
	return true


static func get_forge_stones() -> int:
	return maxi(0, int(SaveManager.data.get("forge_stones", 48)))


static func add_forge_stones(amount: int) -> void:
	SaveManager.data["forge_stones"] = maxi(0, get_forge_stones() + amount)
	SaveManager.save_now()
