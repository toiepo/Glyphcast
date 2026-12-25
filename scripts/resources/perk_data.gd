class_name PerkData
extends Resource

enum Rarity { COMMON, RARE, EPIC }

@export var id: StringName = &""
@export var title: String = ""
@export var rarity: Rarity = Rarity.COMMON
@export_multiline var effect_text: String = ""
@export var stat_key: StringName = &""
@export var value: float = 0.25


static func make(
	p_id: StringName,
	p_title: String,
	p_rarity: Rarity,
	p_text: String,
	p_key: StringName,
	p_val: float
) -> PerkData:
	var p := PerkData.new()
	p.id = p_id
	p.title = p_title
	p.rarity = p_rarity
	p.effect_text = p_text
	p.stat_key = p_key
	p.value = p_val
	return p
