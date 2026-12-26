class_name StoryData
extends RefCounted

const COLOR_HERO := Color(0.36, 0.92, 0.85)
const COLOR_PALADIN := Color(1.0, 0.82, 0.34)
const COLOR_FROST := Color(0.55, 0.86, 1.0)
const COLOR_SWORD := Color(0.95, 0.56, 0.34)
const COLOR_RANGER := Color(0.46, 0.94, 0.56)
const COLOR_NARRATOR := Color(0.82, 0.85, 0.96)
const COLOR_WARDEN := Color(1.0, 0.38, 0.45)
const COLOR_LICH := Color(0.76, 0.44, 1.0)
const COLOR_STONE := Color(1.0, 0.86, 0.32)

const STAGE_INTROS := {
	2: {"speaker": "Người Kể Chuyện", "text": "Tầng 2 — Hành Lang Khiên Sắt. Tàn quân cận vệ đã hóa thép vô hồn.", "color": COLOR_NARRATOR, "pause": true},
	3: {"speaker": "Bia Đá Cổ", "text": "Tầng 3 — Bia Đá Thề Ước. Dọn sạch canh gác để nhận Lời Thề sức mạnh.", "color": COLOR_STONE, "pause": true},
	4: {"speaker": "Người Kể Chuyện", "text": "Tầng 4 — Hầm Dược Nổ. Cẩn thận lũ cảm tử nhồi tro phép!", "color": COLOR_NARRATOR, "pause": true},
	6: {"speaker": "Người Kể Chuyện", "text": "Tầng 6 — Thư Viện Hắc Ám. Các pháp sư đang đọc lại trang chú cấm.", "color": COLOR_LICH, "pause": true},
	8: {"speaker": "Bia Đá Cổ", "text": "Tầng 8 — Sảnh Huyết Ấn. Thành phố xưa đã đổi linh hồn lấy sự bất tử.", "color": COLOR_STONE, "pause": true},
	9: {"speaker": "Người Kể Chuyện", "text": "Tầng 9 — Bậc Thang Cuối. Toàn bộ tàn quân dồn lên bảo vệ vị vua mục nát.", "color": COLOR_NARRATOR, "pause": true},
}


static func get_wave_intro(stage_idx: int, wave_idx: int, is_endless: bool, hero_id: StringName = &"runebreaker") -> Dictionary:
	if is_endless:
		if wave_idx == 1:
			return {"speaker": "Bia Đá Cổ", "text": "Dư âm của hầm ngục chưa tắt... Ngươi sẽ trụ được bao lâu?", "color": COLOR_STONE, "pause": false}
		if wave_idx % 10 == 0:
			return {"speaker": "Archlich Malakor", "text": "Bóng tối vẫn chưa kết thúc đâu!", "color": COLOR_LICH, "pause": false}
		if wave_idx % 5 == 0:
			return {"speaker": "Iron Warden", "text": "Bóng ma của ta lại đứng dậy canh cổng!", "color": COLOR_WARDEN, "pause": false}
		return {}

	if wave_idx == 1:
		if stage_idx == 1:
			return _stage1_line(hero_id)
		if stage_idx == 5:
			if hero_id == &"iron_paladin":
				return {"speaker": "Iron Warden", "text": "Con trai...? Dừng tay đi! Lớp giáp này không còn biết đến tình phụ tử!", "color": COLOR_WARDEN, "pause": true}
			if hero_id == &"sword_master":
				return {"speaker": "Lãng Kiếm Khách", "text": "Áo giáp nặng nề kia cũng không đỡ nổi một đường kiếm đoạn phong!", "color": COLOR_SWORD, "pause": true}
			if hero_id == &"sylvan_ranger":
				return {"speaker": "Xạ Thủ Rừng Cổ", "text": "Rễ cây và tên gió sẽ tìm ra khe hở trên lớp giáp thép đó!", "color": COLOR_RANGER, "pause": true}
			return {"speaker": "Iron Warden", "text": "Kẻ xâm nhập! Ta khóa linh hồn nơi đây để không ai đánh thức tầng đáy!", "color": COLOR_WARDEN, "pause": true}
		if stage_idx == 7:
			return _stage7_line(hero_id)
		if stage_idx == 10:
			return _stage10_line(hero_id)
		if STAGE_INTROS.has(stage_idx):
			return STAGE_INTROS[stage_idx]

	if stage_idx == 5 and wave_idx == 3:
		return {"speaker": "Iron Warden", "text": "Bước qua xác ta nếu ngươi dám!", "color": COLOR_WARDEN, "pause": false}
	if stage_idx == 10 and wave_idx == 4:
		return {"speaker": "Archlich Malakor", "text": "Đến lúc khép lại vòng lặp này rồi!", "color": COLOR_LICH, "pause": false}
	return {}


static func _stage1_line(hero_id: StringName) -> Dictionary:
	match hero_id:
		&"iron_paladin":
			return {"speaker": "Hậu Duệ Thép", "text": "Tầng 1 — Ngục Tro Tàn. Phụ thân... con nhất định sẽ đưa cha trở về!", "color": COLOR_PALADIN, "pause": true}
		&"frost_stalker":
			return {"speaker": "Kẻ Gác Bắc", "text": "Tầng 1 — Ngục Tro Tàn. Lời thề Cổng Bắc chưa tắt. Kẻ phản bội sẽ trả giá!", "color": COLOR_FROST, "pause": true}
		&"sword_master":
			return {"speaker": "Lãng Kiếm Khách", "text": "Tầng 1 — Ngục Tro Tàn. Thanh kiếm này tìm kiếm kẻ xứng đáng từ tro tàn cổ!", "color": COLOR_SWORD, "pause": true}
		&"sylvan_ranger":
			return {"speaker": "Xạ Thủ Rừng Cổ", "text": "Tầng 1 — Ngục Tro Tàn. Rễ rừng thiêng báo động độc khí từ dưới sâu...", "color": COLOR_RANGER, "pause": true}
		_:
			return {"speaker": "Kẻ Mang Ấn", "text": "Tầng 1 — Ngục Tro Tàn. Chuông cổ đã rung... Ta phải tìm lại tên thật của mình!", "color": COLOR_HERO, "pause": true}


static func _stage7_line(hero_id: StringName) -> Dictionary:
	match hero_id:
		&"iron_paladin":
			return {"speaker": "Hậu Duệ Thép", "text": "Thanh kiếm của cha đã nhẹ hơn... Ta phải chấm dứt nguồn gốc nguyền rủa này.", "color": COLOR_PALADIN, "pause": true}
		&"frost_stalker":
			return {"speaker": "Kẻ Gác Bắc", "text": "Sương lạnh ở đây giống hệt đêm Cổng Bắc đóng băng... Malakor đang ở rất gần.", "color": COLOR_FROST, "pause": true}
		&"sword_master":
			return {"speaker": "Lãng Kiếm Khách", "text": "Sách cổ ghi lại kiếm pháp thất truyền của vương triều đã sụp đổ...", "color": COLOR_SWORD, "pause": true}
		&"sylvan_ranger":
			return {"speaker": "Xạ Thủ Rừng Cổ", "text": "Tro phép làm héo tàn cánh rừng. Ta sẽ cắt đứt nguồn chú cấm tại đây!", "color": COLOR_RANGER, "pause": true}
		_:
			return {"speaker": "Kẻ Mang Ấn", "text": "Ký ức ùa về... Ta từng đứng cạnh Malakor trước khi ngôi đền sụp đổ!", "color": COLOR_HERO, "pause": true}


static func _stage10_line(hero_id: StringName) -> Dictionary:
	match hero_id:
		&"iron_paladin":
			return {"speaker": "Archlich Malakor", "text": "Con trai của Cai Ngục Sắt? Cha ngươi đã chọn sai phe rồi!", "color": COLOR_LICH, "pause": true}
		&"frost_stalker":
			return {"speaker": "Archlich Malakor", "text": "Lính gác Cổng Bắc vẫn còn sống sao? Linh hồn đồng đội ngươi đang nuôi ta đấy!", "color": COLOR_LICH, "pause": true}
		&"sword_master":
			return {"speaker": "Lãng Kiếm Khách", "text": "Ngươi dùng tà thuật trói buộc kiếm hồn? Để Cửu Kiếm tiễn ngươi yên nghỉ!", "color": COLOR_SWORD, "pause": true}
		&"sylvan_ranger":
			return {"speaker": "Xạ Thủ Rừng Cổ", "text": "Mũi tên rừng thiêng sẽ thanh tẩy ngai vàng mục nát của ngươi, Malakor!", "color": COLOR_RANGER, "pause": true}
		_:
			return {"speaker": "Archlich Malakor", "text": "Học trò của ta... Ngươi vẫn chưa hiểu ta cứu thành phố này bằng cách nào sao?", "color": COLOR_LICH, "pause": true}


static func get_warden_enrage() -> Dictionary:
	return {"speaker": "Iron Warden", "text": "Giáp ta đã nứt... Hãy dừng lại khi còn kịp!", "color": COLOR_WARDEN, "pause": false}


static func get_archlich_phase_line(phase: int, hero_id: StringName = &"runebreaker") -> Dictionary:
	if phase == 2:
		if hero_id == &"frost_stalker":
			return {"speaker": "Kẻ Gác Bắc", "text": "Giáp Băng kia... là linh hồn của những người gác cổng phương Bắc!", "color": COLOR_FROST, "pause": false}
		if hero_id == &"sword_master":
			return {"speaker": "Lãng Kiếm Khách", "text": "Giáp Băng Vĩnh Cửu? Trước kiếm khí của ta mọi tầng băng đều vỡ!", "color": COLOR_SWORD, "pause": false}
		if hero_id == &"sylvan_ranger":
			return {"speaker": "Xạ Thủ Rừng Cổ", "text": "Tên xuyên tâm sẽ rạch nát lớp giáp băng tà ác kia!", "color": COLOR_RANGER, "pause": false}
		if hero_id == &"iron_paladin":
			return {"speaker": "Archlich Malakor", "text": "Giáp Băng Vĩnh Cửu — Thép và thánh quang của ngươi phá nổi không?", "color": COLOR_LICH, "pause": false}
		return {"speaker": "Archlich Malakor", "text": "Giáp Băng Vĩnh Cửu — Tia Phá Ma của ngươi có rạch nát nổi không?", "color": COLOR_LICH, "pause": false}
	return {"speaker": "Archlich Malakor", "text": "Ta không để ngươi phá nát sự bất tử này!", "color": COLOR_WARDEN, "pause": false}


static func get_victory_line(stage_idx: int, hero_id: StringName = &"runebreaker") -> Dictionary:
	if stage_idx == 5:
		if hero_id == &"iron_paladin":
			return {"speaker": "Iron Warden", "text": "Con trai... hãy cầm lấy chìa khóa và đừng lặp lại sai lầm của cha.", "color": COLOR_WARDEN, "pause": false}
		return {"speaker": "Iron Warden", "text": "Cầm lấy chìa khóa... Xin hãy chấm dứt cơn ác mộng ở tầng đáy.", "color": COLOR_WARDEN, "pause": false}
	if stage_idx >= 10:
		match hero_id:
			&"frost_stalker":
				return {"speaker": "Kẻ Gác Bắc", "text": "Linh hồn phương Bắc đã được giải thoát. Giờ chỉ còn Endless Abyss...", "color": COLOR_FROST, "pause": false}
			&"iron_paladin":
				return {"speaker": "Hậu Duệ Thép", "text": "Lời thề với cha đã tròn. Endless Abyss đang mở ra phía trước...", "color": COLOR_PALADIN, "pause": false}
			&"sword_master":
				return {"speaker": "Lãng Kiếm Khách", "text": "Ngai Cổ đã vỡ dưới kiếm ý. Giờ chỉ còn Endless Abyss thử thách!", "color": COLOR_SWORD, "pause": false}
			&"sylvan_ranger":
				return {"speaker": "Xạ Thủ Rừng Cổ", "text": "Rừng thiêng đã hồi sinh. Giờ ta bước vào Endless Abyss!", "color": COLOR_RANGER, "pause": false}
			_:
				return {"speaker": "Kẻ Mang Ấn", "text": "Ngai Ấn Cổ đã yên nghỉ. Giờ chỉ còn Endless Abyss chờ thử thách...", "color": COLOR_HERO, "pause": false}
	return {"speaker": "Người Kể Chuyện", "text": "Tầng %d đã thông. Con đường xuống sâu dần mở ra." % stage_idx, "color": COLOR_NARRATOR, "pause": false}
