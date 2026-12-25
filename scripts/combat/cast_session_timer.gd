class_name CastSessionTimer
extends Node

signal timed_out

const GRACE_PENALTY_MS: int = 400

var is_running: bool = false
var target_shape: StringName = &""
var min_confidence: float = 0.68
var perfect_confidence: float = 0.88
var max_grace: int = 0
var grace_left: int = 0
var errors_used: int = 0
var duration_ms: int = 1800
var deadline_ms: int = 0


func start_session(
	p_shape: StringName,
	duration_sec: float,
	p_min_conf: float,
	p_perf_conf: float,
	allow_grace: bool
) -> void:
	target_shape = p_shape
	min_confidence = p_min_conf
	perfect_confidence = p_perf_conf
	max_grace = 1 if allow_grace else 0
	grace_left = max_grace
	errors_used = 0
	duration_ms = maxi(500, int(duration_sec * 1000.0))
	deadline_ms = Time.get_ticks_msec() + duration_ms
	is_running = true


func stop() -> void:
	is_running = false


func get_remaining_ratio() -> float:
	if not is_running or duration_ms <= 0:
		return 0.0
	var rem: int = deadline_ms - Time.get_ticks_msec()
	return clampf(float(rem) / float(duration_ms), 0.0, 1.0)


func is_perfect_eligible(confidence: float) -> bool:
	return errors_used == 0 and get_remaining_ratio() > 0.5 and confidence >= perfect_confidence


func consume_grace_retry() -> bool:
	if grace_left <= 0:
		return false
	grace_left -= 1
	errors_used += 1
	deadline_ms -= GRACE_PENALTY_MS
	if Time.get_ticks_msec() >= deadline_ms:
		is_running = false
		return false
	return true


func _process(_delta: float) -> void:
	if not is_running:
		return
	if Time.get_ticks_msec() >= deadline_ms:
		is_running = false
		timed_out.emit()
