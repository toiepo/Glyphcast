class_name BossSwordSaint
extends EnemyBase

const _Chap := preload("res://scripts/data/chapter_catalog.gd")
const SHEET_PATH := "res://assets/sprites/chibi/boss_sword_saint_sheet.png"
const BOSS_KEY := "boss_sword_saint"
const ACCENT := Color(0.133, 0.827, 0.933)
const GLYPH_ID := "glyph_sever_blade"

var _volley_cd: float = 2.6
var _dash_cd: float = 4.2
var _phase2: bool = false
var _sword_angle: float = 0.0
var _cast_anim_timer: float = 0.0


func setup(p_data: EnemyData, hp_mult: float, pos: Vector2, p_proj: Node2D, p_vfx: Node2D) -> void:
	super.setup(p_data, hp_mult, pos, p_proj, p_vfx)
	if _sprite != null and ResourceLoader.exists(SHEET_PATH):
		var csf := SpriteSheetBuilder.build_grid_frames(SHEET_PATH, 160, 160, {
			"idle": [0, 0, 4, 6.0, true],
			"walk": [1, 0, 4, 8.0, true],
			"attack": [2, 0, 4, 11.0, false],
			"cast": [3, 0, 4, 9.0, false],
		})
		_sprite.sprite_frames = csf
		_using_chibi_sheet = (csf != null)
		_base_scale = 0.56
		_sprite.scale = Vector2(_base_scale, _base_scale)
		_sprite.position.y = -24.0
		if csf != null:
			_sprite.play(&"idle")
	EventBus.boss_hp_changed.emit(p_data.display_name, hp, max_hp, true)
	EventBus.boss_dialogue_changed.emit(_Chap.get_dialogue(BOSS_KEY, "intro"), ACCENT)


func _ensure_sprite() -> void:
	super._ensure_sprite()
	if _sprite != null and ResourceLoader.exists(SHEET_PATH):
		var csf := SpriteSheetBuilder.build_grid_frames(SHEET_PATH, 160, 160, {
			"idle": [0, 0, 4, 6.0, true],
			"walk": [1, 0, 4, 8.0, true],
			"attack": [2, 0, 4, 11.0, false],
			"cast": [3, 0, 4, 9.0, false],
		})
		_sprite.sprite_frames = csf
		_using_chibi_sheet = (csf != null)
		_base_scale = 0.56
		_sprite.scale = Vector2(_base_scale, _base_scale)
		_sprite.position.y = -24.0


func _tick_ai(delta: float, player: PlayerEntity, speed_mult: float) -> void:
	_sword_angle += delta * (3.8 if _phase2 else 2.2)
	_cast_anim_timer = maxf(0.0, _cast_anim_timer - delta)

	if not _phase2 and hp <= max_hp * 0.5:
		_phase2 = true
		var q2: String = _Chap.get_dialogue(BOSS_KEY, "phase2")
		EventBus.boss_dialogue_changed.emit(q2, ACCENT)
		EventBus.story_line_requested.emit(
			"Phế Kiếm Tôn Giả",
			"\"%s\"" % q2,
			Color(0.42, 0.92, 1.0),
			false
		)
		if vfx_parent != null:
			BoxVfx.spawn_light_pillar(vfx_parent, global_position.x, _SideBg.GROUND_Y, 52.0, Color(0.38, 0.88, 1.0), 0.60)
			BoxVfx.spawn_text(vfx_parent, global_position + Vector2(0, -48), "VẠN KIẾM QUY TÔNG!", Color(0.55, 0.96, 1.0), 8)
		_fire_spirit_swords(player, 5)

	var to_p: Vector2 = player.global_position - global_position
	var dist_x: float = absf(to_p.x)
	var dir_x: float = signf(to_p.x) if dist_x > 2.0 else -1.0

	_volley_cd -= delta
	if _volley_cd <= 0.0:
		_fire_spirit_swords(player, 5 if _phase2 else 3)
		_volley_cd = 2.4 if _phase2 else 3.2
		return

	_dash_cd -= delta
	if _dash_cd <= 0.0 and dist_x > 46.0:
		_dash_cd = 3.4 if _phase2 else 4.6
		trigger_attack_anim(0.38)
		global_position.x = clampf(global_position.x + dir_x * 64.0, arena_bounds.position.x + 24.0, arena_bounds.end.x - 24.0)
		if vfx_parent != null:
			BoxVfx.spawn_ring(vfx_parent, global_position, 32.0, Color(0.38, 0.88, 1.0), 0.22)
		if absf(player.global_position.x - global_position.x) <= 44.0 and absf(player.global_position.y - global_position.y) <= 36.0:
			player.take_damage(data.contact_damage, self)
		return

	if dist_x > 48.0 and not status.is_rooted():
		var spd: float = data.move_speed * (1.28 if _phase2 else 1.0) * speed_mult
		global_position.x += dir_x * spd * delta
	elif dist_x <= 52.0 and _attack_cd <= 0.0:
		_attack_cd = 1.2 if _phase2 else 1.6
		trigger_attack_anim(0.36)
		if absf(player.global_position.y - global_position.y) <= 36.0:
			player.take_damage(data.contact_damage * 0.85, self)

	if _sprite != null and _sprite.sprite_frames != null and _cast_anim_timer > 0.0 and _sprite.sprite_frames.has_animation(&"cast"):
		if _sprite.animation != &"cast":
			_sprite.play(&"cast")


func _fire_spirit_swords(player: PlayerEntity, count: int) -> void:
	_cast_anim_timer = 0.45
	if _sprite != null and _sprite.sprite_frames != null and _sprite.sprite_frames.has_animation(&"cast"):
		_sprite.play(&"cast")
	if projectiles_parent == null or player == null or not is_instance_valid(player):
		return
	var base_dir: Vector2 = (player.global_position - global_position).normalized()
	for i in range(count):
		var ang: float = (float(i) - float(count - 1) * 0.5) * 0.19
		var p := Projectile.new()
		p.setup(global_position + Vector2(0, -18), base_dir.rotated(ang), 162.0, data.contact_damage * 0.68, true, Color(0.38, 0.92, 1.0), self)
		projectiles_parent.add_child(p)


func take_damage(amount: float, is_skill: bool = false, is_basic: bool = true) -> void:
	super.take_damage(amount, is_skill, is_basic)
	if is_dead:
		_Chap.unlock_glyph(GLYPH_ID)
		EventBus.boss_dialogue_changed.emit(_Chap.get_dialogue(BOSS_KEY, "defeat"), ACCENT)
		EventBus.boss_hp_changed.emit("", 0.0, max_hp, false)
	else:
		EventBus.boss_hp_changed.emit(data.display_name, hp, max_hp, true)


func _draw() -> void:
	# Orbiting halo of 6 glowing cyan spectral spirit swords behind Boss
	for i in range(6):
		var a: float = _sword_angle + float(i) * (TAU / 6.0)
		var sp := Vector2(cos(a) * 32.0, -24.0 + sin(a) * 20.0)
		var tip := sp + Vector2(cos(a), sin(a)) * 10.0
		var tail := sp - Vector2(cos(a), sin(a)) * 5.0
		draw_line(tail, tip, Color(0.45, 0.94, 1.0, 0.88 if _phase2 else 0.68), 2.2)
		draw_circle(tip, 1.8, Color(0.88, 1.0, 1.0, 0.95))
	super._draw()
	if _phase2:
		draw_arc(Vector2(0, -20), 38.0, 0.0, TAU, 28, Color(0.38, 0.88, 1.0, 0.42), 1.6)
