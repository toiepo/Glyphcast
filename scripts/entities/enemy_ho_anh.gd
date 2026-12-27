class_name EnemyHoAnh
extends EnemyBase

## Hồ Ảnh Tiểu Yêu FSM — fast melee skirmisher teaching Parry timing.
## Row 0: Idle, Row 1: Move, Row 2: Attack, Row 3: Hurt/Die (all facing RIGHT).

enum State { IDLE, CHASE, TELEGRAPH, LUNGE_ATTACK, RECOVER, HURT, DEAD }

const SHEET_PATH := "res://assets/sprites/chibi/enemy_ho_anh_sheet.png"
const ATTACK_RANGE: float = 44.0
const TELEGRAPH_SEC: float = 0.35
const LUNGE_SEC: float = 0.30
const RECOVER_SEC: float = 0.80
const STAGGER_SEC: float = 1.20

var _state: State = State.IDLE
var _state_timer: float = 0.0
var _facing: float = -1.0
var _hit_done: bool = false


func _ensure_sprite() -> void:
	super._ensure_sprite()
	if _sprite != null and ResourceLoader.exists(SHEET_PATH):
		var csf := SpriteSheetBuilder.build_grid_frames(SHEET_PATH, 128, 128, {
			"idle": [0, 0, 4, 6.0, true],
			"walk": [1, 0, 4, 9.0, true],
			"attack": [2, 0, 4, 11.0, false],
			"hurt": [3, 0, 4, 8.0, false],
		})
		_sprite.sprite_frames = csf
		_using_chibi_sheet = (csf != null)
		_base_scale = 0.29
		_sprite.scale = Vector2(_base_scale, _base_scale)
		_sprite.position.y = -4.0
		if csf != null:
			_sprite.play(&"idle")


func get_fsm_state() -> int:
	return int(_state)


func enter_state(next_st: State) -> void:
	_state = next_st
	_state_timer = 0.0
	_hit_done = false
	if _sprite == null or _sprite.sprite_frames == null:
		return
	match next_st:
		State.IDLE, State.RECOVER:
			if _sprite.sprite_frames.has_animation(&"idle"): _sprite.play(&"idle")
		State.CHASE:
			if _sprite.sprite_frames.has_animation(&"walk"): _sprite.play(&"walk")
		State.TELEGRAPH:
			_sprite.animation = &"attack"; _sprite.pause(); _sprite.frame = 0
		State.LUNGE_ATTACK:
			if _sprite.sprite_frames.has_animation(&"attack"):
				_sprite.play(&"attack"); _sprite.frame = 1
		State.HURT, State.DEAD:
			_sprite.animation = &"hurt"; _sprite.pause(); _sprite.frame = 0


func _tick_ai(delta: float, player: PlayerEntity, speed_mult: float) -> void:
	if is_dead:
		_state = State.DEAD
		return
	_state_timer += delta
	var to_p: Vector2 = player.global_position - global_position
	var dist_x: float = absf(to_p.x)
	if _state != State.TELEGRAPH and _state != State.LUNGE_ATTACK:
		_facing = signf(to_p.x) if dist_x > 2.0 else _facing
	if _sprite != null:
		_sprite.flip_h = (_facing < 0.0)

	match _state:
		State.IDLE:
			if _state_timer >= 0.25:
				enter_state(State.CHASE)
		State.CHASE:
			if dist_x <= ATTACK_RANGE and absf(to_p.y) <= 32.0:
				enter_state(State.TELEGRAPH)
			elif not status.is_rooted():
				global_position.x += _facing * data.move_speed * speed_mult * delta
		State.TELEGRAPH:
			if _state_timer >= TELEGRAPH_SEC:
				enter_state(State.LUNGE_ATTACK)
		State.LUNGE_ATTACK:
			if not status.is_rooted():
				global_position.x = clampf(global_position.x + _facing * 145.0 * delta, arena_bounds.position.x + 12.0, arena_bounds.end.x - 12.0)
			if not _hit_done and _state_timer >= 0.08:
				_hit_done = true
				_check_lunge_hit(player)
			if _state_timer >= LUNGE_SEC:
				enter_state(State.RECOVER)
		State.RECOVER:
			if _state_timer >= RECOVER_SEC:
				enter_state(State.CHASE)
		State.HURT:
			if _state_timer >= STAGGER_SEC:
				enter_state(State.CHASE)


func _check_lunge_hit(player: PlayerEntity) -> void:
	if player == null or not is_instance_valid(player):
		return
	if absf(player.global_position.x - global_position.x) <= 30.0 and absf(player.global_position.y - global_position.y) <= 26.0:
		if player.is_parrying():
			player.on_successful_parry(self, 28.0)
			GameState.add_glyph_charge(1)
			status.apply_stun(STAGGER_SEC)
			enter_state(State.HURT)
			if vfx_parent != null:
				BoxVfx.spawn_text(vfx_parent, global_position + Vector2(0, -22), "CHOÁNG!", Color(1.0, 0.88, 0.34), 8)
		else:
			player.take_damage(data.contact_damage, self)


func _draw() -> void:
	if _state == State.TELEGRAPH:
		draw_line(Vector2.ZERO, Vector2(_facing * 38.0, 0.0), Color(0.76, 0.44, 1.0, 0.85), 1.8)
		draw_circle(Vector2(_facing * 12.0, -8.0), 4.0, Color(0.90, 0.62, 1.0, 0.90))
	super._draw()
