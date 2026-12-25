class_name StageLibrary
extends RefCounted


static func get_stage(idx: int) -> StageData:
	var s := StageData.new()
	s.stage_index = clampi(idx, 1, 10)
	match s.stage_index:
		1:
			s.title = "Tầng 1 — Ngục Tro Tàn"
			s.hp_multiplier = 0.85
			s.gold_clear_reward = 100
			s.wave_queues = [
				PackedStringArray(["goblin", "goblin", "goblin", "goblin", "goblin"]),
				PackedStringArray(["goblin", "goblin", "goblin", "sniper", "goblin"]),
				PackedStringArray(["goblin", "goblin", "sniper", "goblin", "goblin", "goblin"]),
			]
		2:
			s.title = "Tầng 2 — Hành Lang Khiên Sắt"
			s.hp_multiplier = 1.0
			s.gold_clear_reward = 130
			s.wave_queues = [
				PackedStringArray(["shielder", "goblin", "goblin", "goblin", "goblin"]),
				PackedStringArray(["shielder", "sniper", "goblin", "goblin", "goblin"]),
				PackedStringArray(["shielder", "shielder", "sniper", "goblin", "goblin", "goblin"]),
			]
		3:
			s.title = "Tầng 3 — Bia Đá Thề Ước"
			s.hp_multiplier = 1.1
			s.gold_clear_reward = 160
			s.perk_after_waves = PackedInt32Array([2])
			s.wave_queues = [
				PackedStringArray(["goblin", "goblin", "shielder", "goblin", "sniper"]),
				PackedStringArray(["shielder", "goblin", "goblin", "sniper", "goblin", "goblin"]),
				PackedStringArray(["shielder", "shielder", "sniper", "goblin", "goblin", "goblin"]),
				PackedStringArray(["sniper", "shielder", "goblin", "goblin", "sniper", "goblin"]),
			]
		4:
			s.title = "Tầng 4 — Hầm Dược Nổ"
			s.hp_multiplier = 1.2
			s.gold_clear_reward = 190
			s.perk_after_waves = PackedInt32Array([2, 3])
			s.wave_queues = [
				PackedStringArray(["goblin", "bomber", "goblin", "goblin", "goblin", "goblin"]),
				PackedStringArray(["shielder", "bomber", "goblin", "goblin", "sniper", "goblin"]),
				PackedStringArray(["bomber", "bomber", "shielder", "goblin", "goblin", "sniper"]),
				PackedStringArray(["shielder", "bomber", "sniper", "goblin", "goblin", "bomber"]),
			]
		5:
			s.title = "Tầng 5 — Cổng Sắt (Iron Warden)"
			s.hp_multiplier = 1.25
			s.gold_clear_reward = 280
			s.perk_after_waves = PackedInt32Array([2])
			s.wave_queues = [
				PackedStringArray(["shielder", "goblin", "goblin", "sniper", "goblin", "bomber"]),
				PackedStringArray(["shielder", "shielder", "bomber", "goblin", "goblin", "sniper"]),
				PackedStringArray(["boss_warden", "shielder", "shielder"]),
			]
		6:
			s.title = "Tầng 6 — Thư Viện Hắc Ám"
			s.hp_multiplier = 1.35
			s.gold_clear_reward = 240
			s.perk_after_waves = PackedInt32Array([2, 3])
			s.wave_queues = [
				PackedStringArray(["hex_weaver", "goblin", "goblin", "goblin", "shielder"]),
				PackedStringArray(["hex_weaver", "sniper", "goblin", "goblin", "bomber", "goblin"]),
				PackedStringArray(["hex_weaver", "shielder", "shielder", "sniper", "goblin"]),
				PackedStringArray(["hex_weaver", "bomber", "sniper", "shielder", "goblin", "goblin"]),
			]
		7:
			s.title = "Tầng 7 — Lò Luyện Ký Ức"
			s.hp_multiplier = 1.48
			s.gold_clear_reward = 280
			s.perk_after_waves = PackedInt32Array([2, 3])
			s.wave_queues = [
				PackedStringArray(["goblin", "bomber", "goblin", "goblin", "hex_weaver", "goblin"]),
				PackedStringArray(["bomber", "bomber", "shielder", "sniper", "goblin", "goblin"]),
				PackedStringArray(["hex_weaver", "bomber", "shielder", "goblin", "goblin", "sniper"]),
				PackedStringArray(["hex_weaver", "bomber", "bomber", "shielder", "sniper", "goblin"]),
			]
		8:
			s.title = "Tầng 8 — Sảnh Huyết Ấn"
			s.hp_multiplier = 1.6
			s.gold_clear_reward = 320
			s.perk_after_waves = PackedInt32Array([2, 4])
			s.wave_queues = [
				PackedStringArray(["shielder", "sniper", "sniper", "goblin", "goblin", "goblin"]),
				PackedStringArray(["hex_weaver", "shielder", "bomber", "goblin", "sniper"]),
				PackedStringArray(["shielder", "shielder", "sniper", "sniper", "bomber", "goblin"]),
				PackedStringArray(["hex_weaver", "shielder", "bomber", "sniper", "goblin", "goblin"]),
				PackedStringArray(["hex_weaver", "shielder", "shielder", "sniper", "bomber", "bomber"]),
			]
		9:
			s.title = "Tầng 9 — Bậc Thang Cuối"
			s.hp_multiplier = 1.72
			s.gold_clear_reward = 380
			s.perk_after_waves = PackedInt32Array([2, 4])
			s.wave_queues = [
				PackedStringArray(["hex_weaver", "shielder", "goblin", "goblin", "bomber", "sniper"]),
				PackedStringArray(["shielder", "shielder", "hex_weaver", "bomber", "sniper", "goblin"]),
				PackedStringArray(["sniper", "sniper", "bomber", "bomber", "shielder", "goblin"]),
				PackedStringArray(["hex_weaver", "hex_weaver", "shielder", "goblin", "goblin", "sniper"]),
				PackedStringArray(["hex_weaver", "shielder", "shielder", "bomber", "sniper", "sniper"]),
			]
		10:
			s.title = "Tầng 10 — Ngai Ấn Cổ (Malakor)"
			s.hp_multiplier = 1.8
			s.gold_clear_reward = 650
			s.perk_after_waves = PackedInt32Array([2, 3])
			s.wave_queues = [
				PackedStringArray(["hex_weaver", "shielder", "goblin", "goblin", "sniper", "bomber"]),
				PackedStringArray(["shielder", "shielder", "hex_weaver", "sniper", "bomber", "goblin"]),
				PackedStringArray(["hex_weaver", "bomber", "bomber", "sniper", "shielder", "goblin"]),
				PackedStringArray(["boss_archlich", "hex_weaver", "shielder"]),
			]
	return s
