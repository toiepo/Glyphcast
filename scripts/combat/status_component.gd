class_name StatusComponent
extends Node

signal burn_tick(damage: float)

var frozen_time: float = 0.0
var burn_time: float = 0.0
var burn_dps: float = 8.0
var exposed_time: float = 0.0
var stun_time: float = 0.0
var shield_broken: bool = false

var _burn_accum: float = 0.0


func _process(delta: float) -> void:
	if frozen_time > 0.0:
		frozen_time = maxf(0.0, frozen_time - delta)
	if exposed_time > 0.0:
		exposed_time = maxf(0.0, exposed_time - delta)
	if stun_time > 0.0:
		stun_time = maxf(0.0, stun_time - delta)
	if burn_time > 0.0:
		burn_time = maxf(0.0, burn_time - delta)
		_burn_accum += delta
		if _burn_accum >= 0.5:
			_burn_accum -= 0.5
			burn_tick.emit(burn_dps * 0.5)


func apply_frozen(duration: float) -> void:
	frozen_time = maxf(frozen_time, duration)


func apply_burn(duration: float, dps: float = 8.0) -> void:
	burn_time = maxf(burn_time, duration)
	burn_dps = maxf(burn_dps, dps)


func apply_exposed(duration: float) -> void:
	exposed_time = maxf(exposed_time, duration)


func apply_stun(duration: float) -> void:
	stun_time = maxf(stun_time, duration)


func is_frozen() -> bool:
	return frozen_time > 0.0


func is_burning() -> bool:
	return burn_time > 0.0


func is_exposed() -> bool:
	return exposed_time > 0.0


func is_stunned() -> bool:
	return stun_time > 0.0


func has_any_negative() -> bool:
	return is_frozen() or is_burning() or is_exposed() or is_stunned()


func clear_all_negative() -> void:
	frozen_time = 0.0
	burn_time = 0.0
	exposed_time = 0.0
	stun_time = 0.0
	_burn_accum = 0.0
