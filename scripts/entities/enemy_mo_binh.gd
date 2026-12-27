class_name EnemyMoBinh
extends EnemyBase

## Mộ Binh Khiên Gỗ FSM — frontal wooden-shield guard teaching shield-break & backstabs.
## Row 0: Guard Idle, Row 1: Guard March, Row 2: Bash/Thrust, Row 3: Broken/Die.

enum State { GUARD_IDLE, GUARD_MARCH, ATTACK_BASH_THRUST, GUARD_BROKEN, DEAD }

const SHEET_PATH := "res://assets/sprites/chibi/enemy_mo_binh_sheet.png"
const MAX_SHIELD_DUR: float = 100.0
const BROKEN_SEC: float = 3.0
const TELEGRAPH_SEC: float = 0.45

var shield_durability: float = MAX_SHIELD_DUR
var _state: State = State.GUARD_IDLE
var _state_timer: float = 0.0
var _facing: float = -1.0
var _bash_done: bool = false
var _thrust_done: bool = false


func _ensure_sprite() -> void:
	super._ensure_sprite()
	if _sprite != null and ResourceLoader.exists(SHEET_PATH):
		var csf := SpriteSheetBuilder.build_grid_frames(SHEET_PATH, 128, 128, {
			"idle": [0, 0, 4, 5.0, true],
			"walk": [1, 0, 4, 7.0, true],
			"attack": [2, 0, 4, 9.0, false],
			"hurt": [3, 0, 4, 6.0, false],
		})
		_sprite.sprite_frames = csf
		_using_chibi_sheet = (csf != null)
		_base_scale = 0.31
		_sprite.scale = Vector2(_base_scale, _base_scale)
		_sprite.position.y = -5.0
		if csf != null:
			_sprite.play(&"idle")


func has_active_shield() -> bool:
	return _state != State.GUARD_BROKEN and shield_durability > 0.0


func get_fsm_state() -> int:
	return int(_state)


func enter_state(next_st: State) -> void:
	_state = next_st
	_state_timer = 0.0
	_bash_done = false
	_thrust_done = false
	if next_st == State.GUARD_BROKEN:
		shield_durability = 0.0
		status.shield_broken = true
	if _sprite == null or _sprite.sprite_frames == null:
		return
	match next_st:
		State.GUARD_IDLE:
			if _sprite.sprite_frames.has_animation(&"idle"): _sprite.play(&"idle")
		State.GUARD_MARCH:
			if _sprite.sprite_frames.has_animation(&"walk"): _sprite.play(&"walk")
		State.ATTACK_BASH_THRUST:
			_sprite.animation = &"attack"; _sprite.pause(); _sprite.frame = 0
		State.GUARD_BROKEN, State.DEAD:
			_sprite.animation = &"hurt"; _sprite.pause(); _sprite.frame = 0


func take_damage(amount: float, is_skill: bool = false, is_basic: bool = true) -> void:
	if is_dead:
		return
	var final_dmg: float = amount
	var player := get_tree().get_first_node_in_group("player") as PlayerEntity if is_inside_tree() else null
	var is_front: bool = true
	if player != null and is_instance_valid(player):
		is_front = ((player.global_position.x - global_position.x) * _facing >= -2.0)

	if _state == State.GUARD_BROKEN:
		final_dmg = amount * 1.5
	elif not is_front:
		# Backstab bypasses wooden shield completely + bonus damage!
		final_dmg = amount * 1.25
		if vfx_parent != null:
			BoxVfx.spawn_text(vfx_parent, global_position + Vector2(0, -22), "ĐÁNH LÉN!", Color(1.0, 0.86, 0.34), 7)
	elif _state == State.GUARD_IDLE or _state == State.GUARD_MARCH:
		var is_breaker: bool = (is_skill or (GameState.get_selected_hero().id == &"iron_paladin"))
		shield_durability = maxf(0.0, shield_durability - (65.0 if is_breaker else 15.0))
		final_dmg = amount * (0.25 if (is_basic and not is_skill) else 0.70)
		if vfx_parent != null:
			BoxVfx.spawn_text(vfx_parent, global_position + Vector2(_facing * 8, -18), "ĐỠ", Color(0.86, 0.76, 0.56), 7)
		if shield_durability <= 0.0:
			enter_state(State.GUARD_BROKEN)
			if vfx_parent != null:
				BoxVfx.spawn_text(vfx_parent, global_position + Vector2(0, -26), "VỠ KHIÊN!", Color(1.0, 0.48, 0.28), 8)

	# Bypass EnemyBase basic 0.2x reduction since we handled directional guard above
	super.take_damage(final_dmg, true, false)


func _tick_ai(delta: float, player: PlayerEntity, speed_mult: float) -> void:
	if is_dead:
		_state = State.DEAD
		return
	_state_timer += delta
	var to_p: Vector2 = player.global_position - global_position
	var dist_x: float = absf(to_p.x)
	if _state == State.GUARD_IDLE or _state == State.GUARD_MARCH:
		_facing = signf(to_p.x) if dist_x > 2.0 else _facing
	if _sprite != null:
		_sprite.flip_h = (_facing < 0.0)

	match _state:
		State.GUARD_IDLE:
			if _state_timer >= 0.4:
				enter_state(State.GUARD_MARCH)
		State.GUARD_MARCH:
			if dist_x <= 38.0 and absf(to_p.y) <= 28.0:
				enter_state(State.ATTACK_BASH_THRUST)
			elif not status.is_rooted():
				global_position.x += _facing * data.move_speed * speed_mult * delta
		State.ATTACK_BASH_THRUST:
			if not _bash_done and _state_timer >= TELEGRAPH_SEC:
				_bash_done = true
				if _sprite != null and _sprite.sprite_frames != null: _sprite.frame = 1
				if absf(player.global_position.x - global_position.x) <= 32.0:
					player.take_damage(data.contact_damage * 0.55, self)
			if not _thrust_done and _state_timer >= TELEGRAPH_SEC + 0.28:
				_thrust_done = true
				if _sprite != null and _sprite.sprite_frames != null: _sprite.frame = 2
				if absf(player.global_position.x - global_position.x) <= 38.0:
					if player.is_parrying():
						player.on_successful_parry(self, 32.0)
						GameState.add_glyph_charge(1)
						enter_state(State.GUARD_BROKEN)
						if vfx_parent != null:
							BoxVfx.spawn_text(vfx_parent, global_position + Vector2(0, -24), "VỠ KHIÊN!", Color(1.0, 0.85, 0.3), 8)
					else:
						player.take_damage(data.contact_damage, self)
			if _state_timer >= TELEGRAPH_SEC + 0.72:
				enter_state(State.GUARD_IDLE)
		State.GUARD_BROKEN:
			if _state_timer >= BROKEN_SEC:
				shield_durability = MAX_SHIELD_DUR
				status.shield_broken = false
				enter_state(State.GUARD_IDLE)


func _draw() -> void:
	if _state == State.ATTACK_BASH_THRUST and _state_timer < TELEGRAPH_SEC:
		draw_line(Vector2.ZERO, Vector2(_facing * 32.0, 0.0), Color(1.0, 0.72, 0.32, 0.85), 1.8)
	super._draw()
	if has_active_shield():
		var sr: float = clampf(shield_durability / MAX_SHIELD_DUR, 0.0, 1.0)
		draw_rect(Rect2(Vector2(-12, -23), Vector2(24, 2.0)), Color(0.10, 0.08, 0.06))
		draw_rect(Rect2(Vector2(-12, -23), Vector2(24 * sr, 2.0)), Color(0.95, 0.78, 0.36))
