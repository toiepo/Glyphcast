class_name StageData
extends Resource

@export var stage_index: int = 1
@export var title: String = "Tầng 1"
@export var hp_multiplier: float = 1.0
@export var gold_clear_reward: int = 100
@export var perk_after_waves: PackedInt32Array = PackedInt32Array()
@export var wave_queues: Array = []  # Array of PackedStringArray with enemy ids
