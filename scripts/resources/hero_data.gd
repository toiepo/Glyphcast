class_name HeroData
extends Resource

@export var id: StringName = &"runebreaker"
@export var display_name: String = "Kẻ Mang Ấn"
@export var role_title: String = "Pháp Sư Tro Tàn"
@export_multiline var lore_line: String = ""
@export var body_color: Color = Color(0.3, 0.88, 0.82, 1.0)
@export var trim_color: Color = Color(0.91, 0.97, 1.0, 1.0)
@export var base_hp: float = 100.0
@export var base_speed: float = 82.0
@export var base_auto_dmg: float = 10.0
@export var base_auto_rate: float = 1.6
@export var base_mana_regen: float = 3.0
@export var default_loadout: PackedStringArray = PackedStringArray()
@export var hero_class: StringName = &"mage"
@export var unlocked_by_default: bool = true
@export var unlock_gold_cost: int = 0
@export var unlock_req_player_level: int = 1
@export var unlock_quest_id: StringName = &""
@export var signature_name: String = ""
@export_multiline var signature_desc: String = ""
@export var hidden_skill_id: StringName = &""
