class_name StatusComponent
extends Node

signal burn_tick(damage: float)
signal bleed_tick(damage: float)
signal poison_tick(damage: float)

var frozen_time: float = 0.0
var burn_time: float = 0.0
var burn_dps: float = 8.0
var exposed_time: float = 0.0
var stun_time: float = 0.0
var bleed_time: float = 0.0
var bleed_dps: float = 6.0
var poison_time: float = 0.0
var poison_dps: float = 4.0
var root_time: float = 0.0
var shield_broken: bool = false

var _burn_accum: float = 0.0
var _bleed_accum: float = 0.0
var _poison_accum: float = 0.0


func _process(delta: float) -> void:
	if frozen_time > 0.0:
		frozen_time = maxf(0.0, frozen_time - delta)
	if exposed_time > 0.0:
		exposed_time = maxf(0.0, exposed_time - delta)
	if stun_time > 0.0:
		stun_time = maxf(0.0, stun_time - delta)
	if root_time > 0.0:
		root_time = maxf(0.0, root_time - delta)
	if burn_time > 0.0:
		burn_time = maxf(0.0, burn_time - delta)
		_burn_accum += delta
		if _burn_accum >= 0.5:
			_burn_accum -= 0.5
			burn_tick.emit(burn_dps * 0.5)
	if bleed_time > 0.0:
		bleed_time = maxf(0.0, bleed_time - delta)
		_bleed_accum += delta
		if _bleed_accum >= 0.5:
			_bleed_accum -= 0.5
			bleed_tick.emit(bleed_dps * 0.5)
	if poison_time > 0.0:
		poison_time = maxf(0.0, poison_time - delta)
		_poison_accum += delta
		if _poison_accum >= 0.5:
			_poison_accum -= 0.5
			poison_tick.emit(poison_dps * 0.5)


func apply_frozen(duration: float) -> void:
	frozen_time = maxf(frozen_time, duration)


func apply_burn(duration: float, dps: float = 8.0) -> void:
	burn_time = maxf(burn_time, duration)
	burn_dps = maxf(burn_dps, dps)


func apply_exposed(duration: float) -> void:
	exposed_time = maxf(exposed_time, duration)


func apply_stun(duration: float) -> void:
	stun_time = maxf(stun_time, duration)


func apply_bleed(duration: float, dps: float = 6.0) -> void:
	bleed_time = maxf(bleed_time, duration)
	bleed_dps = maxf(bleed_dps, dps)


func apply_poison(duration: float, dps: float = 4.0) -> void:
	poison_time = maxf(poison_time, duration)
	poison_dps = maxf(poison_dps, dps)


func apply_root(duration: float) -> void:
	root_time = maxf(root_time, duration)


func is_frozen() -> bool:
	return frozen_time > 0.0


func is_burning() -> bool:
	return burn_time > 0.0


func is_exposed() -> bool:
	return exposed_time > 0.0


func is_stunned() -> bool:
	return stun_time > 0.0


func is_bleeding() -> bool:
	return bleed_time > 0.0


func is_poisoned() -> bool:
	return poison_time > 0.0


func is_rooted() -> bool:
	return root_time > 0.0


func has_any_negative() -> bool:
	return is_frozen() or is_burning() or is_exposed() or is_stunned() or is_bleeding() or is_poisoned() or is_rooted()


func clear_all_negative() -> void:
	frozen_time = 0.0
	burn_time = 0.0
	exposed_time = 0.0
	stun_time = 0.0
	bleed_time = 0.0
	poison_time = 0.0
	root_time = 0.0
	_burn_accum = 0.0
	_bleed_accum = 0.0
	_poison_accum = 0.0
