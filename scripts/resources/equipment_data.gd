class_name EquipmentData
extends Resource

enum SlotType {
	WEAPON,
	ARMOR,
	ACCESSORY,
}

enum Rarity {
	COMMON = 0,
	UNCOMMON = 1,
	RARE = 2,
	EPIC = 3,
	LEGENDARY = 4,
}

@export var template_id: String = ""
@export var display_name: String = ""
@export var hero_class: StringName = &"mage"
@export var slot: SlotType = SlotType.WEAPON
@export var rarity: Rarity = Rarity.COMMON
@export var base_hp_bonus: float = 0.0
@export var base_dmg_bonus: float = 0.0
@export var base_skill_bonus: float = 0.0
@export var base_speed_bonus: float = 0.0
@export var base_mana_bonus: float = 0.0
@export var enhance_level: int = 0
@export var uid: String = ""


func get_slot_key() -> String:
	match slot:
		SlotType.WEAPON: return "weapon"
		SlotType.ARMOR: return "armor"
		_: return "accessory"


func to_dict() -> Dictionary:
	return {
		"uid": uid,
		"template_id": template_id,
		"hero_class": String(hero_class),
		"slot": get_slot_key(),
		"rarity": int(rarity),
		"enhance_level": clampi(enhance_level, 0, 15),
	}
