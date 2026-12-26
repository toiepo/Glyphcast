class_name MapLayoutLibrary
extends RefCounted

const ARENA_BOUNDS := Rect2(10.0, 32.0, 460.0, 228.0)


static func get_layout_for_stage(stage_idx: int, is_endless: bool = false, _wave: int = 1) -> Dictionary:
	if is_endless or stage_idx >= 9:
		return _abyss_throne()
	if stage_idx >= 7:
		return _arcane_archive(2 if stage_idx >= 8 else 1)
	if stage_idx >= 5:
		return _iron_bastion()
	if stage_idx >= 3:
		return _oath_grove()
	return _courtyard_ruins()


static func _obs(kind: String, rect: Rect2, blocks_move: bool = true, blocks_proj: bool = true) -> Dictionary:
	return {
		"kind": kind,
		"rect": rect,
		"blocks_move": blocks_move,
		"blocks_proj": blocks_proj,
	}


static func _courtyard_ruins() -> Dictionary:
	var obstacles: Array[Dictionary] = [
		_obs("pillar", Rect2(92, 54, 16, 18)),
		_obs("pillar", Rect2(92, 206, 16, 18)),
		_obs("pillar", Rect2(344, 54, 16, 18)),
		_obs("pillar", Rect2(344, 206, 16, 18)),
		_obs("tree", Rect2(34, 62, 22, 22)),
		_obs("tree", Rect2(228, 204, 22, 22)),
		_obs("tree", Rect2(416, 56, 22, 22)),
		_obs("wall", Rect2(174, 186, 34, 14)),
		_obs("wall", Rect2(276, 186, 34, 14)),
	]
	return {
		"id": "courtyard_ruins",
		"name": "Sân Đá Tro Tàn",
		"biome": 0,
		"obstacles": obstacles,
	}


static func _oath_grove() -> Dictionary:
	var obstacles: Array[Dictionary] = [
		_obs("tree", Rect2(40, 56, 22, 22)),
		_obs("tree", Rect2(42, 212, 22, 22)),
		_obs("tree", Rect2(229, 40, 20, 20)),
		_obs("tree", Rect2(414, 62, 22, 22)),
		_obs("tree", Rect2(414, 208, 22, 22)),
		_obs("pillar", Rect2(142, 58, 16, 20)),
		_obs("pillar", Rect2(324, 58, 16, 20)),
		_obs("wall", Rect2(174, 198, 32, 14)),
		_obs("wall", Rect2(276, 198, 32, 14)),
	]
	return {
		"id": "oath_grove",
		"name": "Rừng Bia Thề Ước",
		"biome": 0,
		"obstacles": obstacles,
	}


static func _iron_bastion() -> Dictionary:
	var obstacles: Array[Dictionary] = [
		_obs("wall", Rect2(182, 168, 16, 42)),
		_obs("wall", Rect2(288, 168, 16, 42)),
		_obs("pillar", Rect2(114, 56, 18, 18)),
		_obs("pillar", Rect2(114, 214, 18, 18)),
		_obs("pillar", Rect2(342, 56, 18, 18)),
		_obs("pillar", Rect2(342, 214, 18, 18)),
		_obs("brazier", Rect2(52, 139, 14, 14), true, false),
		_obs("brazier", Rect2(233, 216, 14, 14), true, false),
	]
	return {
		"id": "iron_bastion",
		"name": "Pháo Đài Cổng Sắt",
		"biome": 1,
		"obstacles": obstacles,
	}


static func _arcane_archive(biome_idx: int = 1) -> Dictionary:
	var obstacles: Array[Dictionary] = [
		_obs("wall", Rect2(96, 62, 36, 14)),
		_obs("wall", Rect2(96, 208, 36, 14)),
		_obs("wall", Rect2(342, 62, 36, 14)),
		_obs("wall", Rect2(342, 208, 36, 14)),
		_obs("pillar", Rect2(204, 196, 16, 18)),
		_obs("pillar", Rect2(262, 196, 16, 18)),
		_obs("tree", Rect2(36, 135, 22, 22)),
		_obs("tree", Rect2(422, 198, 22, 22)),
	]
	return {
		"id": "arcane_archive",
		"name": "Thư Viện Ấn Cổ",
		"biome": biome_idx,
		"obstacles": obstacles,
	}


static func _abyss_throne() -> Dictionary:
	var obstacles: Array[Dictionary] = [
		_obs("pillar", Rect2(138, 66, 16, 18)),
		_obs("pillar", Rect2(138, 198, 16, 18)),
		_obs("pillar", Rect2(326, 66, 16, 18)),
		_obs("pillar", Rect2(326, 198, 16, 18)),
		_obs("pillar", Rect2(204, 212, 16, 18)),
		_obs("pillar", Rect2(260, 212, 16, 18)),
		_obs("tree", Rect2(40, 74, 22, 22)),
		_obs("tree", Rect2(420, 206, 22, 22)),
		_obs("brazier", Rect2(46, 204, 14, 14), true, false),
		_obs("brazier", Rect2(424, 68, 14, 14), true, false),
	]
	return {
		"id": "abyss_throne",
		"name": "Ngai Vàng Vực Thẳm",
		"biome": 2,
		"obstacles": obstacles,
	}
