class_name ToxicMistHazard
extends Node2D

## Independent 3-state FSM for Sương Độc Dâng Trào (COOLDOWN -> WARNING -> ACTIVE).
## Balance knobs: interval_sec, phase2_interval_sec, warning_sec, duration_sec, tick_sec, tick_hp_pct, mist_height.

enum State { COOLDOWN, WARNING, ACTIVE }

const _SideBg := preload("res://scripts/combat/side_scroller_bg_drawer.gd")

var active: bool = false
var interval_sec: float = 15.0
var phase2_interval_sec: float = 11.0
var warning_sec: float = 2.0
var duration_sec: float = 5.0
var fade_out_sec: float = 0.5
var tick_sec: float = 0.5
var tick_hp_pct: float = 0.03
var mist_height: float = 28.0

var player: PlayerEntity = null
var vfx_parent: Node2D = null

var _state: State = State.COOLDOWN
var _timer: float = 0.0
var _tick_timer: float = 0.0
var _anim_t: float = 0.0


func configure(cfg: Dictionary) -> void:
	interval_sec = float(cfg.get("interval_sec", 15.0))
	phase2_interval_sec = float(cfg.get("phase2_interval_sec", 11.0))
	warning_sec = float(cfg.get("warning_sec", 2.0))
	duration_sec = float(cfg.get("duration_sec", 5.0))
	fade_out_sec = float(cfg.get("fade_out_sec", 0.5))
	tick_sec = float(cfg.get("tick_sec", 0.5))
	tick_hp_pct = float(cfg.get("tick_hp_pct", 0.03))
	mist_height = float(cfg.get("mist_height", 28.0))
	reset_state()
	active = true


func reset_state() -> void:
	_state = State.COOLDOWN
	_timer = 0.0
	_tick_timer = 0.0
	queue_redraw()


func set_interval(sec: float) -> void:
	interval_sec = maxf(4.0, sec)
	if _state == State.COOLDOWN and _timer > interval_sec:
		_timer = interval_sec


func trigger_now() -> void:
	if not active:
		return
	_state = State.WARNING
	_timer = 0.0
	_tick_timer = 0.0
	queue_redraw()


func get_state() -> int:
	return int(_state)


func is_active() -> bool:
	return active and _state == State.ACTIVE


func _process(delta: float) -> void:
	if not active:
		return
	_anim_t += delta
	_timer += delta
	match _state:
		State.COOLDOWN:
			if _timer >= interval_sec:
				_state = State.WARNING
				_timer = 0.0
		State.WARNING:
			if _timer >= warning_sec:
				_state = State.ACTIVE
				_timer = 0.0
				_tick_timer = 0.05
		State.ACTIVE:
			_tick_timer -= delta
			if _tick_timer <= 0.0:
				_tick_timer = tick_sec
				_apply_tick_damage()
			if _timer >= duration_sec:
				_state = State.COOLDOWN
				_timer = 0.0
	queue_redraw()


func _apply_tick_damage() -> void:
	if player == null or not is_instance_valid(player) or not player.combat_active:
		return
	# Enemies & Bosses are immune; players standing on Tier 1/2 platforms stay safe above mist_height
	var foot_y: float = player.global_position.y + 8.0
	if foot_y >= _SideBg.GROUND_Y - mist_height:
		var dmg: float = maxf(3.0, player.max_hp * tick_hp_pct)
		player.take_damage(dmg, null)
		if vfx_parent != null:
			BoxVfx.spawn_text(vfx_parent, player.global_position + Vector2(0, -18), "ĐỘC -%d" % int(round(dmg)), Color(0.76, 0.44, 1.0), 7)


func _draw() -> void:
	if not active or _state == State.COOLDOWN:
		return
	if _state == State.WARNING:
		var pulse: float = 0.25 + 0.20 * absf(sin(_anim_t * 10.0))
		draw_rect(Rect2(0.0, _SideBg.GROUND_Y - 11.0, 480.0, 13.0), Color(0.62, 0.34, 0.96, pulse))
		draw_line(Vector2(0.0, _SideBg.GROUND_Y - 11.0), Vector2(480.0, _SideBg.GROUND_Y - 11.0), Color(0.86, 0.68, 1.0, 0.85), 1.4)
		for i in range(6):
			var wx: float = fposmod(float(i) * 86.0 + _anim_t * 28.0, 500.0) - 10.0
			draw_circle(Vector2(wx, _SideBg.GROUND_Y - 4.0), 10.0, Color(0.68, 0.42, 1.0, pulse * 0.7))
	else:
		var fade: float = 1.0
		if _timer > duration_sec - fade_out_sec:
			fade = clampf((duration_sec - _timer) / maxf(0.1, fade_out_sec), 0.0, 1.0)
		var h: float = mist_height
		draw_rect(Rect2(0.0, _SideBg.GROUND_Y - h, 480.0, h + 3.0), Color(0.46, 0.18, 0.82, 0.46 * fade))
		draw_rect(Rect2(0.0, _SideBg.GROUND_Y - h * 0.55, 480.0, h * 0.55 + 3.0), Color(0.32, 0.10, 0.58, 0.52 * fade))
		draw_line(Vector2(0.0, _SideBg.GROUND_Y - h), Vector2(480.0, _SideBg.GROUND_Y - h), Color(0.84, 0.62, 1.0, 0.88 * fade), 1.5)
		for i in range(8):
			var bx: float = fposmod(float(i) * 64.0 + _anim_t * 18.0, 512.0) - 16.0
			var by: float = _SideBg.GROUND_Y - h + sin(_anim_t * 3.0 + float(i)) * 3.5
			draw_circle(Vector2(bx, by), 11.0, Color(0.66, 0.34, 0.98, 0.34 * fade))
