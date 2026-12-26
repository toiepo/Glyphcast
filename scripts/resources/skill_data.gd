class_name SkillData
extends Resource

enum TargetMode {
	CLUSTER,
	NEAREST_FROZEN_OR_SHIELD,
	SELF_AOE,
	BACKLINE_OR_BURN,
	ALL_STATUS,
	LINE_PIERCE,
	DASH_DIR,
}

@export var id: StringName = &""
@export var display_name: String = ""
@export var short_label: String = ""
@export var accent_color: Color = Color.CYAN
@export var mana_cost: float = 25.0
@export var cooldown_sec: float = 6.0
@export var base_power: float = 50.0
@export var aoe_radius: float = 42.0
@export var target_mode: TargetMode = TargetMode.CLUSTER
@export_multiline var lore_line: String = ""

# 5-Beat Acting Timeline & Game Juice (patch-gg/pixelfx spec)
@export var windup_sec: float = 0.1
@export var impact_delay_sec: float = 0.0
@export var active_sec: float = 0.24
@export var hitstop_sec: float = 0.055
@export var shake_px: float = 3.5
@export var vfx_sheet_id: String = ""
@export var status_id: String = ""
@export var status_duration: float = 0.0
@export var synergy_trigger: String = ""
@export var synergy_bonus: String = ""
@export var is_hidden: bool = false
@export var hero_class: StringName = &"mage"
