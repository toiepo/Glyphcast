class_name HitstopController
extends Node

var target_camera: Camera2D = null
var _shake_timer: float = 0.0
var _shake_strength: float = 0.0
var _hitstop_active: bool = false


func _process(delta: float) -> void:
	if target_camera == null:
		return
	if _shake_timer > 0.0:
		_shake_timer = maxf(0.0, _shake_timer - delta)
		var mag: float = _shake_strength * (_shake_timer / maxf(0.01, _shake_timer + 0.04))
		target_camera.offset = Vector2(randf_range(-mag, mag), randf_range(-mag, mag))
		if _shake_timer == 0.0:
			target_camera.offset = Vector2.ZERO


func trigger(hitstop_sec: float, shake_px: float, can_freeze_time: bool) -> void:
	_shake_strength = minf(6.0, maxf(_shake_strength, shake_px))
	_shake_timer = maxf(_shake_timer, 0.16)
	if can_freeze_time and hitstop_sec > 0.0 and not _hitstop_active:
		_hitstop_active = true
		Engine.time_scale = 0.06
		var timer := get_tree().create_timer(hitstop_sec, true, false, true)
		timer.timeout.connect(_end_hitstop, CONNECT_ONE_SHOT)


func force_reset() -> void:
	_hitstop_active = false
	_shake_timer = 0.0
	_shake_strength = 0.0
	Engine.time_scale = 1.0
	if target_camera != null:
		target_camera.offset = Vector2.ZERO


func _end_hitstop() -> void:
	_hitstop_active = false
	if Engine.time_scale < 0.1:
		Engine.time_scale = 1.0
