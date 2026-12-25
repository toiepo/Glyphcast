class_name EnemyData
extends Resource

enum Archetype {
	SWARMER,
	SHIELDER,
	SNIPER,
	BOMBER,
	HEX_WEAVER,
	BOSS_WARDEN,
	BOSS_ARCHLICH,
}

@export var id: StringName = &""
@export var display_name: String = ""
@export var archetype: Archetype = Archetype.SWARMER
@export var box_size: Vector2 = Vector2(14, 14)
@export var body_color: Color = Color(0.48, 0.72, 0.29, 1.0)
@export var accent_color: Color = Color(0.1, 0.1, 0.15, 1.0)
@export var max_hp: float = 28.0
@export var move_speed: float = 52.0
@export var contact_damage: float = 10.0
@export var gold_reward: int = 4
@export var has_front_shield: bool = false
@export var is_boss: bool = false
