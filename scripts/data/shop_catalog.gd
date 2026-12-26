class_name ShopCatalog
extends RefCounted

const MAX_REVIVE_POTIONS: int = 3
const MAX_PROTECTION_CHARMS: int = 99

const ITEMS := [
	{
		"id": "ring_cinder",
		"name": "Nhẫn Tro Tàn",
		"cost": 180,
		"desc": "+15% sát thương mọi kỹ năng",
		"color": Color(1.0, 0.48, 0.2),
		"consumable": false,
	},
	{
		"id": "cloak_steel",
		"name": "Áo Choàng Thép",
		"cost": 160,
		"desc": "+30 Máu tối đa (Max HP)",
		"color": Color(0.68, 0.78, 0.94),
		"consumable": false,
	},
	{
		"id": "amulet_mana",
		"name": "Bùa Mana Cổ",
		"cost": 170,
		"desc": "+1.2 Mana/s hồi nền",
		"color": Color(0.32, 0.88, 0.98),
		"consumable": false,
	},
	{
		"id": "boots_north",
		"name": "Giày Gió Bắc",
		"cost": 150,
		"desc": "+15% tốc độ di chuyển",
		"color": Color(0.54, 0.86, 1.0),
		"consumable": false,
	},
	{
		"id": "scythe_soul",
		"name": "Lưỡi Hái Hút Hồn",
		"cost": 240,
		"desc": "+3 HP mỗi lần hạ quái bằng chiêu",
		"color": Color(0.95, 0.36, 0.62),
		"consumable": false,
	},
	{
		"id": "seal_start",
		"name": "Ấn Khởi Đầu",
		"cost": 260,
		"desc": "Bắt đầu trận với 2/3 Ngọc Ấn",
		"color": Color(1.0, 0.86, 0.3),
		"consumable": false,
	},
	{
		"id": "revive_potion",
		"name": "Bình Hồi Sinh",
		"cost": 90,
		"desc": "Tự hồi 45% HP khi sắp gục (tối đa 3)",
		"color": Color(0.45, 1.0, 0.62),
		"consumable": true,
	},
	{
		"id": "protection_charm",
		"name": "Bùa Bảo Hộ",
		"cost": 110,
		"desc": "Giữ nguyên cấp cường hóa +10..+14 khi thất bại (tối đa 99)",
		"color": Color(0.95, 0.82, 0.34),
		"consumable": true,
		"max_stack": 99,
	},
]


static func get_item(item_id: String) -> Dictionary:
	for it in ITEMS:
		if String(it["id"]) == item_id:
			return it
	return {}
