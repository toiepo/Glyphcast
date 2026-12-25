class_name ComboMatcher
extends Node

signal step_matched(step_index: int, total: int)
signal grace_cracked(step_index: int, penalty_ms: int)
signal completed(result: StringName)

const GRACE_PENALTY_MS: int = 300

var is_running: bool = false
var combo: PackedInt32Array = PackedInt32Array()
var current_index: int = 0
var grace_left: int = 0
var max_grace: int = 0
var errors_used: int = 0
var duration_ms: int = 1600
var deadline_ms: int = 0


func start_combo(p_combo: PackedInt32Array, duration_sec: float) -> void:
	combo = p_combo.duplicate()
	current_index = 0
	max_grace = 1 if combo.size() >= 4 else 0
	grace_left = max_grace
	errors_used = 0
	duration_ms = maxi(400, int(duration_sec * 1000.0))
	deadline_ms = Time.get_ticks_msec() + duration_ms
	is_running = true


func stop() -> void:
	is_running = false


func get_remaining_ratio() -> float:
	if not is_running or duration_ms <= 0:
		return 0.0
	var rem: int = deadline_ms - Time.get_ticks_msec()
	return clampf(float(rem) / float(duration_ms), 0.0, 1.0)


func get_remaining_sec() -> float:
	if not is_running:
		return 0.0
	return maxf(0.0, float(deadline_ms - Time.get_ticks_msec()) / 1000.0)


func _process(_delta: float) -> void:
	if not is_running:
		return
	if Time.get_ticks_msec() >= deadline_ms:
		is_running = false
		completed.emit(&"fizzle")


func feed_direction(dir: int) -> void:
	if not is_running or current_index >= combo.size():
		return

	if dir == combo[current_index]:
		current_index += 1
		step_matched.emit(current_index, combo.size())
		if current_index >= combo.size():
			var ratio: float = get_remaining_ratio()
			is_running = false
			if ratio > 0.5 and errors_used == 0:
				completed.emit(&"perfect")
			else:
				completed.emit(&"success")
	else:
		if grace_left > 0:
			grace_left -= 1
			errors_used += 1
			deadline_ms -= GRACE_PENALTY_MS
			grace_cracked.emit(current_index, GRACE_PENALTY_MS)
			if Time.get_ticks_msec() >= deadline_ms:
				is_running = false
				completed.emit(&"fizzle")
		else:
			is_running = false
			completed.emit(&"fizzle")
