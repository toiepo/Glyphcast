class_name CombatSyncScheduler
extends Node

var _entries: Array[Dictionary] = []
var _generation: int = 0


func schedule(delay_sec: float, callback: Callable) -> void:
	if not callback.is_valid():
		return
	if delay_sec <= 0.0:
		callback.call()
		return
	_entries.append({
		"delay": delay_sec,
		"elapsed": 0.0,
		"callback": callback,
		"gen": _generation,
	})


func cancel_all() -> void:
	_generation += 1
	_entries.clear()


func pending_count() -> int:
	return _entries.size()


func _process(delta: float) -> void:
	if _entries.is_empty():
		return
	var gen_at_start: int = _generation
	var due: Array[Callable] = []
	var remaining: Array[Dictionary] = []
	for entry in _entries:
		var el: float = float(entry["elapsed"]) + delta
		entry["elapsed"] = el
		if el >= float(entry["delay"]):
			due.append(entry["callback"] as Callable)
		else:
			remaining.append(entry)
	_entries = remaining
	for cb in due:
		if _generation != gen_at_start:
			break
		if cb.is_valid():
			cb.call()
