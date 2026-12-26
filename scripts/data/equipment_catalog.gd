class_name EquipmentCatalog
extends RefCounted

const MAX_ENHANCE_LEVEL: int = 15
const HIDDEN_RATE_THRESHOLD: int = 10

const ENHANCE_RATES := [
	1.00, 0.95, 0.90, 0.85, 0.80,
	0.72, 0.64, 0.56, 0.48, 0.40,
	0.32, 0.25, 0.18, 0.12, 0.08,
]

const RARITY_NAMES := ["Thường", "Tốt", "Hiếm", "Sử Thi", "Huyền Thoại"]
const RARITY_COLORS := [
	Color(0.784, 0.816, 0.863),
	Color(0.282, 0.910, 0.510),
	Color(0.282, 0.659, 1.000),
	Color(0.769, 0.361, 1.000),
	Color(1.000, 0.722, 0.188),
]

const SLOTS := ["weapon", "armor", "accessory"]
const SLOT_LABELS := {"weapon": "Vũ Khí", "armor": "Giáp", "accessory": "Phụ Kiện"}
const CLASS_LABELS := {
	"mage": "Pháp Sư",
	"paladin": "Đỡ Đòn",
	"assassin": "Sát Thủ",
	"swordmaster": "Kiếm Khách",
	"ranger": "Xạ Thủ",
}

const TEMPLATES := {
	"mage_weapon": {"name": "Trượng Tro Tàn", "hero_class": "mage", "slot": "weapon", "hp": 0.0, "dmg": 4.0, "skill": 0.12, "spd": 0.0, "mana": 0.4},
	"mage_armor": {"name": "Áo Choàng Ấn Cổ", "hero_class": "mage", "slot": "armor", "hp": 22.0, "dmg": 0.0, "skill": 0.05, "spd": 2.0, "mana": 0.6},
	"mage_accessory": {"name": "Ngọc Ấn Ma Pháp", "hero_class": "mage", "slot": "accessory", "hp": 10.0, "dmg": 2.0, "skill": 0.09, "spd": 3.0, "mana": 0.9},
	"paladin_weapon": {"name": "Thánh Chùy Hộ Vệ", "hero_class": "paladin", "slot": "weapon", "hp": 14.0, "dmg": 5.5, "skill": 0.08, "spd": 0.0, "mana": 0.2},
	"paladin_armor": {"name": "Chiến Giáp Thép", "hero_class": "paladin", "slot": "armor", "hp": 36.0, "dmg": 1.0, "skill": 0.04, "spd": 1.0, "mana": 0.3},
	"paladin_accessory": {"name": "Ấn Thề Bất Khuất", "hero_class": "paladin", "slot": "accessory", "hp": 20.0, "dmg": 2.5, "skill": 0.07, "spd": 2.0, "mana": 0.5},
	"assassin_weapon": {"name": "Song Tiêu Tuyết Ảnh", "hero_class": "assassin", "slot": "weapon", "hp": 0.0, "dmg": 5.0, "skill": 0.10, "spd": 4.0, "mana": 0.3},
	"assassin_armor": {"name": "Áo Choàng Đêm Lạnh", "hero_class": "assassin", "slot": "armor", "hp": 18.0, "dmg": 2.0, "skill": 0.05, "spd": 6.0, "mana": 0.4},
	"assassin_accessory": {"name": "Bùa Hàn Phong", "hero_class": "assassin", "slot": "accessory", "hp": 8.0, "dmg": 3.5, "skill": 0.08, "spd": 6.0, "mana": 0.6},
	"swordmaster_weapon": {"name": "Thanh Kiếm Vô Khuyết", "hero_class": "swordmaster", "slot": "weapon", "hp": 6.0, "dmg": 6.0, "skill": 0.10, "spd": 2.0, "mana": 0.2},
	"swordmaster_armor": {"name": "Chiến Bào Lãng Khách", "hero_class": "swordmaster", "slot": "armor", "hp": 26.0, "dmg": 2.0, "skill": 0.05, "spd": 4.0, "mana": 0.3},
	"swordmaster_accessory": {"name": "Kiếm Tuệ Ngọc Bội", "hero_class": "swordmaster", "slot": "accessory", "hp": 12.0, "dmg": 3.5, "skill": 0.09, "spd": 4.0, "mana": 0.5},
	"ranger_weapon": {"name": "Cung Cổ Rừng Thiêng", "hero_class": "ranger", "slot": "weapon", "hp": 0.0, "dmg": 5.2, "skill": 0.11, "spd": 3.0, "mana": 0.3},
	"ranger_armor": {"name": "Áo Lá Mắt Ưng", "hero_class": "ranger", "slot": "armor", "hp": 20.0, "dmg": 1.5, "skill": 0.05, "spd": 6.0, "mana": 0.4},
	"ranger_accessory": {"name": "Tên Lông Linh Phong", "hero_class": "ranger", "slot": "accessory", "hp": 10.0, "dmg": 3.0, "skill": 0.09, "spd": 5.0, "mana": 0.6},
}


static func get_template(template_id: String) -> Dictionary:
	return TEMPLATES.get(template_id, {})


static func get_templates_for_class(hero_class: String) -> Array[String]:
	var out: Array[String] = []
	for slot_key in SLOTS:
		var tid := "%s_%s" % [hero_class, slot_key]
		if TEMPLATES.has(tid):
			out.append(tid)
	return out


static func get_rarity_name(rarity: int) -> String:
	return RARITY_NAMES[clampi(rarity, 0, RARITY_NAMES.size() - 1)]


static func get_rarity_color(rarity: int) -> Color:
	return RARITY_COLORS[clampi(rarity, 0, RARITY_COLORS.size() - 1)]


static func get_enhance_rate(level: int) -> float:
	if level < 0 or level >= MAX_ENHANCE_LEVEL:
		return 0.0
	return float(ENHANCE_RATES[level])


static func get_enhance_cost(level: int, rarity: int) -> int:
	return 50 + clampi(level, 0, MAX_ENHANCE_LEVEL) * 45 + clampi(rarity, 0, 4) * 35


static func format_enhance_rate_text(level: int) -> String:
	if level >= MAX_ENHANCE_LEVEL:
		return "MAX (+15)"
	if level >= HIDDEN_RATE_THRESHOLD:
		return "Tỉ lệ: ???"
	return "Tỉ lệ: %d%%" % int(round(get_enhance_rate(level) * 100.0))


static func compute_item_stats(item: Dictionary) -> Dictionary:
	var tid: String = String(item.get("template_id", ""))
	var tpl: Dictionary = TEMPLATES.get(tid, {})
	if tpl.is_empty():
		return {"hp": 0.0, "dmg": 0.0, "skill": 0.0, "spd": 0.0, "mana": 0.0}
	var rarity: int = clampi(int(item.get("rarity", 0)), 0, 4)
	var enh: int = clampi(int(item.get("enhance_level", 0)), 0, MAX_ENHANCE_LEVEL)
	var scale: float = (1.0 + float(rarity) * 0.22) * (1.0 + float(enh) * 0.12)
	return {
		"hp": float(tpl["hp"]) * scale,
		"dmg": float(tpl["dmg"]) * scale,
		"skill": float(tpl["skill"]) * scale,
		"spd": float(tpl["spd"]) * scale,
		"mana": float(tpl["mana"]) * scale,
	}


static func get_salvage_value(item: Dictionary) -> int:
	var rarity: int = clampi(int(item.get("rarity", 0)), 0, 4)
	var enh: int = clampi(int(item.get("enhance_level", 0)), 0, MAX_ENHANCE_LEVEL)
	return 15 * (rarity + 1) + enh * 8
