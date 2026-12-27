class_name SkillBar
extends Control

const _Drawer := preload("res://scripts/ui/skill_bar_drawer.gd")

signal attack_hold_changed(is_held: bool)
signal jump_requested

const CAST_RADIUS: float = 20.0
const SKILL_RADIUS: float = 12.5
const JUMP_CENTER := Vector2(456.0, 200.0)
const JUMP_RADIUS: float = 14.5
const HIDDEN_SKILL_CENTER := Vector2(408.0, 218.0)
const HIDDEN_SKILL_RADIUS: float = 12.5

var input_enabled: bool = true
var _skills: Array[SkillData] = []
var _cast_center: Vector2 = Vector2(442.0, 240.0)
var _skill_centers: Array[Vector2] = [
	Vector2(324.0, 248.0),
	Vector2(352.0, 248.0),
	Vector2(380.0, 248.0),
	Vector2(408.0, 248.0),
]
var _cooldowns: Dictionary = {}
var _cooldown_totals: Dictionary = {}
var _current_mana: float = 100.0
var _attack_touch_id: int = -1
var _pressed_skill_idx: int = -1
var _jump_pressed: bool = false
var _pulse_time: float = 0.0


func _ready() -> void:
	PixelUiTheme.apply_to_tree(self)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	EventBus.loadout_preset_changed.connect(_on_loadout_changed)
	EventBus.hidden_skill_unlocked.connect(_on_hidden_skill_unlocked)
	EventBus.skill_cooldown_started.connect(_on_cooldown_started)
	EventBus.player_stats_changed.connect(_on_player_stats)
	EventBus.overcharge_changed.connect(_on_overcharge_changed)
	_load_equipped()


func _exit_tree() -> void:
	var pairs: Array = [
		[EventBus.loadout_preset_changed, _on_loadout_changed],
		[EventBus.hidden_skill_unlocked, _on_hidden_skill_unlocked],
		[EventBus.skill_cooldown_started, _on_cooldown_started],
		[EventBus.player_stats_changed, _on_player_stats],
		[EventBus.overcharge_changed, _on_overcharge_changed],
	]
	for p in pairs:
		var sig: Signal = p[0]
		var cb: Callable = p[1]
		if sig.is_connected(cb):
			sig.disconnect(cb)


func _on_loadout_changed(_preset_name: String) -> void:
	_load_equipped()


func _on_hidden_skill_unlocked(_hero_id: StringName, _skill_id: StringName) -> void:
	_load_equipped()


func _on_overcharge_changed(_active: bool) -> void:
	queue_redraw()


func _load_equipped() -> void:
	_skills = GameState.get_combat_skills()
	_pressed_skill_idx = -1
	queue_redraw()


func is_skill_ready(skill: SkillData) -> bool:
	if skill == null:
		return false
	if float(_cooldowns.get(skill.id, 0.0)) > 0.0:
		return false
	if GameState.start_in_training and GameState.training_zero_cd:
		return true
	var free_mana: bool = GameState.is_overcharge_active() and skill.id == &"cinder_meteor" and float(GameState.perk_mods.get("overcharge_free_mana", 0.0)) > 0.0
	return free_mana or _current_mana >= skill.mana_cost


func clear_cooldowns() -> void:
	_cooldowns.clear()
	_cooldown_totals.clear()
	queue_redraw()


func force_release_attack() -> void:
	if _attack_touch_id != -1:
		_attack_touch_id = -1
		attack_hold_changed.emit(false)
	_pressed_skill_idx = -1
	queue_redraw()


func _on_player_stats(_hp: float, _max_hp: float, mana: float, _max_mana: float) -> void:
	_current_mana = mana


func _on_cooldown_started(skill_id: StringName, duration: float) -> void:
	_cooldowns[skill_id] = duration
	_cooldown_totals[skill_id] = maxf(0.5, duration)


func _process(delta: float) -> void:
	_pulse_time += delta * 3.0
	for k in _cooldowns.keys():
		var v: float = float(_cooldowns[k])
		if v > 0.0:
			_cooldowns[k] = maxf(0.0, v - delta)
	queue_redraw()


func _slot_center(idx: int) -> Vector2:
	return HIDDEN_SKILL_CENTER if idx == 4 else _skill_centers[idx]


func _slot_radius(idx: int) -> float:
	return HIDDEN_SKILL_RADIUS if idx == 4 else SKILL_RADIUS


func _try_cast_slot(idx: int) -> void:
	if idx < 0 or idx >= _skills.size():
		return
	var skill: SkillData = _skills[idx]
	if is_skill_ready(skill):
		EventBus.skill_cast_requested.emit(skill)


func _input(event: InputEvent) -> void:
	if not visible or not input_enabled:
		if _attack_touch_id != -1:
			force_release_attack()
		return

	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed:
			if t.position.distance_to(JUMP_CENTER) <= JUMP_RADIUS + 5.0:
				_jump_pressed = true
				jump_requested.emit()
				queue_redraw()
				return
			if t.position.distance_to(_cast_center) <= CAST_RADIUS + 6.0:
				_attack_touch_id = t.index
				attack_hold_changed.emit(true)
				queue_redraw()
				return
			for i in range(mini(_skills.size(), 5)):
				if t.position.distance_to(_slot_center(i)) <= _slot_radius(i) + 5.0:
					_pressed_skill_idx = i
					_try_cast_slot(i)
					queue_redraw()
					return
		else:
			if t.index == _attack_touch_id:
				_attack_touch_id = -1
				attack_hold_changed.emit(false)
				queue_redraw()
			elif _pressed_skill_idx != -1 or _jump_pressed:
				_pressed_skill_idx = -1
				_jump_pressed = false
				queue_redraw()
	elif event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo:
			var slot_idx: int = -1
			match k.keycode:
				KEY_1: slot_idx = 0
				KEY_2: slot_idx = 1
				KEY_3: slot_idx = 2
				KEY_4: slot_idx = 3
				KEY_5, KEY_Q: slot_idx = 4
			if slot_idx >= 0 and slot_idx < mini(_skills.size(), 5):
				_try_cast_slot(slot_idx)
				queue_redraw()


func _draw() -> void:
	for i in range(mini(_skills.size(), 5)):
		var s: SkillData = _skills[i]
		var c: Vector2 = _slot_center(i)
		var base_r: float = _slot_radius(i)
		var r: float = base_r - (1.5 if _pressed_skill_idx == i else 0.0)
		var cd_rem: float = float(_cooldowns.get(s.id, 0.0))
		var cd_total: float = float(_cooldown_totals.get(s.id, maxf(0.5, s.cooldown_sec)))
		var ready: bool = is_skill_ready(s)
		var over_cinder: bool = (GameState.is_overcharge_active() and s.id == &"cinder_meteor")
		var tex: Texture2D = ProceduralSpriteCache.get_skill_icon(String(s.id), s.accent_color)
		_Drawer.draw_skill_slot(self, s, c, r, cd_rem, cd_total, ready, over_cinder, i == 4, _pulse_time, tex)

	_Drawer.draw_cast_button(self, _cast_center, CAST_RADIUS, _attack_touch_id != -1, _pulse_time)
	_Drawer.draw_jump_button(self, JUMP_CENTER, JUMP_RADIUS, _jump_pressed)
