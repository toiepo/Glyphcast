class_name PlayerEntity
extends CharacterBody2D

signal died
signal parry_succeeded(source_node: Node2D)
signal damaged(amount: float)

const _Stats := preload("res://scripts/entities/player_stats_helper.gd")
const _Atk := preload("res://scripts/entities/player_attack_helper.gd")
const _Scheduler := preload("res://scripts/combat/combat_sync_scheduler.gd")
const _SideBg := preload("res://scripts/combat/side_scroller_bg_drawer.gd")

const MAX_MANA: float = 100.0
const BASE_MANA_ON_HIT: float = 2.5
const GRAVITY: float = 680.0
const JUMP_VEL: float = -278.0
const DOUBLE_JUMP_VEL: float = -248.0
const MAX_FALL_SPEED: float = 420.0
const FOOT_OFFSET: float = 8.0

var arena_bounds := Rect2(10, 32, 460, 228)
var joystick: FloatingJoystick = null; var projectiles_parent: Node2D = null; var vfx_parent: Node2D = null
var sync_scheduler: _Scheduler = null; var controller: Node = null
var combat_active: bool = true; var attack_held: bool = false; var _last_facing := Vector2.RIGHT
var max_hp := 100.0; var hp := 100.0; var max_mana := MAX_MANA; var mana := MAX_MANA
var hit_radius := 8.0; var parry_radius := 28.0
var is_grounded: bool = false; var jumps_left: int = 2
var _vy: float = 0.0; var _coyote_timer: float = 0.0; var _drop_through_timer: float = 0.0
var _jump_key_was_down: bool = false; var _joy_up_was_down: bool = false
var _squash_x: float = 1.0; var _squash_y: float = 1.0
var _attack_timer := 0.0; var _auto_combo_count := 0; var _invuln_timer := 0.0; var _parry_timer := 0.0
var _parry_mana_gain := 25.0; var _oath_dr_timer := 0.0; var _oath_dr_pct := 0.0; var _haste_timer := 0.0
var _speed_buff_timer := 0.0; var _speed_buff_mult := 1.0; var _flash_timer := 0.0; var _orbit_angle := 0.0
var _locked_target: EnemyBase = null; var _is_dead := false
var _sprite: AnimatedSprite2D = null; var _flash_mat: ShaderMaterial = null
var _loaded_hero_id: StringName = &""; var _bob_time := 0.0; var _attack_anim_timer := 0.0; var _cast_anim_timer := 0.0
var _base_sprite_scale := 0.27; var _idle_time := 0.0; var _using_chibi_sheet := true

func _ready() -> void:
	add_to_group("player"); _ensure_collider(); _ensure_sprite()
	EventBus.loadout_preset_changed.connect(_on_loadout_preset_changed)
	EventBus.equipment_changed.connect(_on_equipment_changed)
	EventBus.player_stats_changed.emit(hp, max_hp, mana, max_mana)

func _exit_tree() -> void:
	for pair in [[EventBus.loadout_preset_changed, _on_loadout_preset_changed], [EventBus.equipment_changed, _on_equipment_changed]]:
		if (pair[0] as Signal).is_connected(pair[1] as Callable): (pair[0] as Signal).disconnect(pair[1] as Callable)

func _on_loadout_preset_changed(_n: String) -> void: sync_hero_mid_run()
func _on_equipment_changed(_h: StringName) -> void: _refresh_stats_keep_ratio()

func _ensure_collider() -> void:
	for ch in get_children():
		if ch is CollisionShape2D: return
	var col := CollisionShape2D.new(); var cs := CircleShape2D.new(); cs.radius = hit_radius; col.shape = cs; add_child(col)

func _ensure_sprite() -> void:
	if _sprite != null: return
	_sprite = AnimatedSprite2D.new(); _sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_sprite.scale = Vector2(_base_sprite_scale, _base_sprite_scale); _sprite.position = Vector2(0.0, -6.0)
	var sh := load("res://assets/shaders/hit_flash.gdshader") as Shader
	if sh != null: _flash_mat = ShaderMaterial.new(); _flash_mat.shader = sh; _sprite.material = _flash_mat
	add_child(_sprite); _sync_hero_sprite()

func _sync_hero_sprite() -> void:
	if _sprite == null: return
	var hero: HeroData = GameState.get_selected_hero()
	if _loaded_hero_id == hero.id and _sprite.sprite_frames != null: return
	_loaded_hero_id = hero.id; _sprite.sprite_frames = ProceduralSpriteCache.get_hero_frames(String(hero.id))
	_using_chibi_sheet = ResourceLoader.exists("res://assets/sprites/chibi/hero_%s_sheet.png" % String(hero.id))
	_base_sprite_scale = 0.27 if _using_chibi_sheet else 0.82
	_sprite.scale = Vector2(_base_sprite_scale, _base_sprite_scale)
	_sprite.position = Vector2(0.0, -7.5 if _using_chibi_sheet else -6.0)
	_sprite.rotation = 0.0
	if _sprite.sprite_frames != null: _sprite.play(&"idle")

func sync_hero_mid_run() -> void:
	_loaded_hero_id = &""; _sync_hero_sprite(); _auto_combo_count = 0
	if GameState.get_selected_hero().id != &"frost_stalker": _haste_timer = 0.0
	_refresh_stats_keep_ratio(); queue_redraw()

func _refresh_stats_keep_ratio() -> void:
	var ratio: float = clampf(hp / maxf(1.0, max_hp), 0.0, 1.0)
	max_hp = _Stats.compute_max_hp(GameState.get_selected_hero())
	if not _is_dead: hp = clampf(max_hp * ratio, 1.0, max_hp)
	EventBus.player_stats_changed.emit(hp, max_hp, mana, max_mana)

func play_attack_anim(duration: float = 0.28) -> void:
	_attack_anim_timer = maxf(0.18, duration)
	if _cast_anim_timer > 0.0: return
	if _sprite != null and _sprite.sprite_frames != null and _sprite.sprite_frames.has_animation(&"attack"):
		_sprite.frame = 0; _sprite.play(&"attack")

func play_cast_anim(duration: float = 0.34) -> void:
	_cast_anim_timer = maxf(0.28, duration)
	if _sprite != null and _sprite.sprite_frames != null:
		var anim_name: StringName = &"cast" if _sprite.sprite_frames.has_animation(&"cast") else &"attack"
		if _sprite.sprite_frames.has_animation(anim_name):
			_sprite.frame = 0; _sprite.play(anim_name)

func try_jump() -> bool:
	if _is_dead or not combat_active: return false
	var down_held: bool = Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)
	if down_held and is_grounded and global_position.y < _SideBg.GROUND_Y - 12.0:
		_drop_through_timer = 0.24; is_grounded = false; _vy = 40.0; return true
	if is_grounded or _coyote_timer > 0.0:
		_vy = JUMP_VEL; is_grounded = false; _coyote_timer = 0.0; jumps_left = 1
		_squash_x = 0.88; _squash_y = 1.14
		if vfx_parent != null: BoxVfx.spawn_ring(vfx_parent, global_position + Vector2(0, FOOT_OFFSET), 12.0, Color(0.85, 0.90, 1.0), 0.16)
		return true
	if jumps_left > 0:
		_vy = DOUBLE_JUMP_VEL; jumps_left -= 1; _squash_x = 0.86; _squash_y = 1.16
		if vfx_parent != null: BoxVfx.spawn_ring(vfx_parent, global_position + Vector2(0, FOOT_OFFSET), 16.0, Color(0.45, 0.92, 1.0), 0.2)
		return true
	return false

func reset_player(start_pos: Vector2) -> void:
	var hero: HeroData = GameState.get_selected_hero()
	var safe_y: float = minf(start_pos.y, _SideBg.GROUND_Y - FOOT_OFFSET)
	global_position = SkillExecutorHelpers.resolve_dash_dest(controller, Vector2(start_pos.x, safe_y), self)
	max_hp = _Stats.compute_max_hp(hero); hp = max_hp; mana = MAX_MANA
	_vy = 0.0; is_grounded = (global_position.y >= _SideBg.GROUND_Y - FOOT_OFFSET - 1.0); jumps_left = 2
	_coyote_timer = 0.0; _drop_through_timer = 0.0; _squash_x = 1.0; _squash_y = 1.0
	_attack_timer = 0.0; _auto_combo_count = 0; _invuln_timer = 0.0; _parry_timer = 0.0; _parry_mana_gain = 25.0
	_oath_dr_timer = 0.0; _oath_dr_pct = 0.0; _haste_timer = 0.0; _speed_buff_timer = 0.0; _speed_buff_mult = 1.0
	_flash_timer = 0.0; _attack_anim_timer = 0.0; _cast_anim_timer = 0.0
	_is_dead = false; _locked_target = null; _sync_hero_sprite()
	EventBus.player_stats_changed.emit(hp, max_hp, mana, max_mana); queue_redraw()

func _physics_process(delta: float) -> void:
	if _is_dead or not combat_active: return
	_orbit_angle += delta * 2.8
	_invuln_timer = maxf(0.0, _invuln_timer - delta); _parry_timer = maxf(0.0, _parry_timer - delta)
	_oath_dr_timer = maxf(0.0, _oath_dr_timer - delta); if _oath_dr_timer <= 0.0: _oath_dr_pct = 0.0
	_haste_timer = maxf(0.0, _haste_timer - delta); _speed_buff_timer = maxf(0.0, _speed_buff_timer - delta)
	if _speed_buff_timer <= 0.0: _speed_buff_mult = 1.0
	_flash_timer = maxf(0.0, _flash_timer - delta); _attack_anim_timer = maxf(0.0, _attack_anim_timer - delta)
	_cast_anim_timer = maxf(0.0, _cast_anim_timer - delta); _drop_through_timer = maxf(0.0, _drop_through_timer - delta)
	if is_grounded: _coyote_timer = 0.11
	else: _coyote_timer = maxf(0.0, _coyote_timer - delta)

	var hero: HeroData = GameState.get_selected_hero()
	mana = minf(max_mana, mana + _Stats.compute_mana_regen(hero) * delta)
	var move_vec: Vector2 = _Stats.read_move_vector(joystick)
	var move_x: float = move_vec.x
	if Input.is_key_pressed(KEY_LEFT): move_x = -1.0
	elif Input.is_key_pressed(KEY_RIGHT): move_x = 1.0

	var jump_key: bool = Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_K)
	var joy_up: bool = (joystick != null and joystick.move_vector.y < -0.72)
	if (jump_key and not _jump_key_was_down) or (joy_up and not _joy_up_was_down):
		try_jump()
	_jump_key_was_down = jump_key; _joy_up_was_down = joy_up

	_idle_time += delta
	if absf(move_x) > 0.1: _last_facing = Vector2(signf(move_x), 0.0); _bob_time += delta * 11.0
	else: _bob_time = 0.0

	var prev_y: float = global_position.y
	var was_grounded: bool = is_grounded
	_vy = minf(MAX_FALL_SPEED, _vy + GRAVITY * delta)
	var next_x: float = clampf(global_position.x + move_x * _Stats.compute_move_speed(hero) * _speed_buff_mult * delta, arena_bounds.position.x + 10.0, arena_bounds.end.x - 10.0)
	var next_y: float = maxf(arena_bounds.position.y + 8.0, prev_y + _vy * delta)
	is_grounded = false
	if _vy >= 0.0 and _drop_through_timer <= 0.0:
		for plat in _SideBg.PLATFORMS:
			if next_x >= plat.position.x - 4.0 and next_x <= plat.end.x + 4.0:
				if prev_y + FOOT_OFFSET <= plat.position.y + 4.0 and next_y + FOOT_OFFSET >= plat.position.y:
					next_y = plat.position.y - FOOT_OFFSET; _vy = 0.0; is_grounded = true; break
	if next_y + FOOT_OFFSET >= _SideBg.GROUND_Y:
		next_y = _SideBg.GROUND_Y - FOOT_OFFSET; _vy = 0.0; is_grounded = true
	if is_grounded:
		jumps_left = 2
		if not was_grounded: _squash_x = 1.14; _squash_y = 0.88
	global_position = SkillExecutorHelpers.resolve_dash_dest(controller, Vector2(next_x, next_y), self)

	_squash_x = lerpf(_squash_x, 1.0, minf(1.0, delta * 12.0)); _squash_y = lerpf(_squash_y, 1.0, minf(1.0, delta * 12.0))
	if _sprite != null:
		_sprite.flip_h = (_last_facing.x < -0.1)
		var bs: float = _base_sprite_scale
		_sprite.scale = Vector2(bs * _squash_x, bs * _squash_y); _sprite.rotation = 0.0
		_sprite.position.y = -7.5 if _using_chibi_sheet else -6.0
		if _sprite.sprite_frames != null:
			var want: StringName = &"idle"
			if _cast_anim_timer > 0.0: want = &"cast" if _sprite.sprite_frames.has_animation(&"cast") else &"attack"
			elif _attack_anim_timer > 0.0: want = &"attack"
			elif absf(move_x) > 0.1 and is_grounded: want = &"walk"
			if _sprite.sprite_frames.has_animation(want) and _sprite.animation != want: _sprite.play(want)
	if _flash_mat != null: _flash_mat.set_shader_parameter("flash_amount", 1.0 if _flash_timer > 0.0 else 0.0)
	_update_auto_attack(delta); EventBus.player_stats_changed.emit(hp, max_hp, mana, max_mana); queue_redraw()

func _update_auto_attack(delta: float) -> void:
	var hero: HeroData = GameState.get_selected_hero()
	var rng: float = _Atk.get_auto_range(hero.id)
	_locked_target = _Atk.find_nearest_enemy(global_position, get_tree(), rng)
	_attack_timer = maxf(0.0, _attack_timer - delta)
	if not (attack_held or Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_J)) or _attack_timer > 0.0: return
	var rate: float = hero.base_auto_rate * float(GameState.perk_mods.get("auto_rate_mult", 1.0)) * (1.2 if _haste_timer > 0.0 else 1.0)
	_attack_timer = 1.0 / maxf(0.4, rate); _auto_combo_count += 1; var c_idx: int = _auto_combo_count
	play_attack_anim(minf(0.28, _attack_timer * 0.85))
	if sync_scheduler != null:
		sync_scheduler.schedule(0.08, func():
			if _is_dead or not combat_active: return
			var tgt: EnemyBase = _locked_target if (_locked_target != null and is_instance_valid(_locked_target) and not _locked_target.is_dead) else _Atk.find_nearest_enemy(global_position, get_tree(), rng)
			_Atk.fire_auto_attack(self, tgt, c_idx)
		)
	else: _Atk.fire_auto_attack(self, _locked_target, c_idx)

func _get_shadow_surface_y() -> float:
	var best_y: float = _SideBg.GROUND_Y
	for plat in _SideBg.PLATFORMS:
		if global_position.x >= plat.position.x and global_position.x <= plat.end.x and plat.position.y >= global_position.y + FOOT_OFFSET - 2.0:
			best_y = minf(best_y, plat.position.y)
	return best_y

func _on_auto_hit() -> void: add_mana(BASE_MANA_ON_HIT + float(GameState.perk_mods.get("mana_on_hit_bonus", 0.0)))
func activate_parry_window(duration: float, radius: float = 28.0, mana_gain: float = 25.0) -> void: _parry_timer = maxf(_parry_timer, duration); parry_radius = radius; _parry_mana_gain = mana_gain; queue_redraw()
func activate_oath_buff(duration: float, dr_pct: float) -> void: _oath_dr_timer = maxf(_oath_dr_timer, duration); _oath_dr_pct = maxf(_oath_dr_pct, dr_pct); queue_redraw()
func activate_speed_buff(duration: float, mult: float) -> void: _speed_buff_timer = maxf(_speed_buff_timer, duration); _speed_buff_mult = maxf(_speed_buff_mult, mult)
func trigger_frost_haste(duration: float) -> void: if GameState.get_selected_hero().id == &"frost_stalker": _haste_timer = maxf(_haste_timer, duration)
func grant_dash_invuln(duration: float) -> void: _invuln_timer = maxf(_invuln_timer, duration)
func get_last_facing() -> Vector2: return _last_facing.normalized() if _last_facing.length() > 0.05 else Vector2.RIGHT
func is_parrying() -> bool: return _parry_timer > 0.0
func spend_mana(amount: float) -> void: mana = maxf(0.0, mana - amount); EventBus.player_stats_changed.emit(hp, max_hp, mana, max_mana)
func add_mana(amount: float) -> void: mana = minf(max_mana, mana + amount); EventBus.player_stats_changed.emit(hp, max_hp, mana, max_mana)

func on_successful_parry(source_node: Node2D, counter_damage: float) -> void:
	add_mana(_parry_mana_gain); GameState.trigger_overcharge()
	var heal_pct: float = float(GameState.perk_mods.get("parry_heal_pct", 0.0))
	if heal_pct > 0.0: heal(max_hp * heal_pct)
	if source_node is EnemyBase and is_instance_valid(source_node):
		var e := source_node as EnemyBase; e.status.apply_stun(1.8)
		if counter_damage > 0.0: e.take_damage(counter_damage, true, false)
	if vfx_parent != null:
		BoxVfx.spawn_text(vfx_parent, global_position + Vector2(0, -18), "PARRY! +%dMP" % int(round(_parry_mana_gain)), Color(1.0, 0.85, 0.28))
		BoxVfx.spawn_ring(vfx_parent, global_position, parry_radius + 8.0, Color(1.0, 0.85, 0.28), 0.22)
		SkillVfxPlayer.spawn(vfx_parent, "arcane__mana-burst", global_position, Color(0.5, 0.96, 1.0), 0.45, 0.0, true, 1.6)
	parry_succeeded.emit(source_node)

func heal(amount: float) -> void:
	hp = minf(max_hp, hp + amount)
	if vfx_parent != null and amount >= 1.0: BoxVfx.spawn_text(vfx_parent, global_position + Vector2(0, -14), "+%d" % int(round(amount)), Color(0.45, 1.0, 0.6))
	EventBus.player_stats_changed.emit(hp, max_hp, mana, max_mana)

func take_damage(amount: float, source_node: Node2D = null) -> void:
	if _is_dead or _invuln_timer > 0.0: return
	if is_parrying(): on_successful_parry(source_node, 25.0); return
	var final_dmg: float = amount
	if GameState.get_selected_hero().id == &"iron_paladin" and _Atk.find_nearest_enemy(global_position, get_tree(), 56.0) != null:
		final_dmg *= (1.0 - _Stats.compute_melee_dr())
	if _oath_dr_timer > 0.0 and _oath_dr_pct > 0.0: final_dmg *= (1.0 - clampf(_oath_dr_pct, 0.0, 0.75))
	hp = maxf(0.0, hp - final_dmg); _invuln_timer = 0.45; _flash_timer = 0.12
	if final_dmg >= max_hp * 0.15: GameState.lose_glyph_charge(1)
	if vfx_parent != null: BoxVfx.spawn_text(vfx_parent, global_position + Vector2(0, -14), "-%d" % int(round(final_dmg)), Color(1.0, 0.35, 0.42))
	damaged.emit(final_dmg); EventBus.player_stats_changed.emit(hp, max_hp, mana, max_mana)
	if hp <= 0.0:
		if GameState.consume_revive_potion():
			hp = max_hp * 0.45; _invuln_timer = 1.6
			if vfx_parent != null:
				BoxVfx.spawn_text(vfx_parent, global_position + Vector2(0, -24), "HỒI SINH!", Color(0.45, 1.0, 0.65), 9)
				BoxVfx.spawn_ring(vfx_parent, global_position, 44.0, Color(0.45, 1.0, 0.65), 0.35)
			EventBus.player_stats_changed.emit(hp, max_hp, mana, max_mana); return
		_is_dead = true; died.emit()

func _draw() -> void:
	draw_arc(Vector2.ZERO, _Atk.get_auto_range(GameState.get_selected_hero().id), 0.0, TAU, 36, Color(0.3, 0.88, 0.82, 0.10), 1.0)
	if _locked_target != null and is_instance_valid(_locked_target) and not _locked_target.is_dead:
		draw_rect(Rect2(_locked_target.global_position - global_position - Vector2(9, 9), Vector2(18, 18)), Color(0.3, 0.9, 0.85, 0.55), false, 1.0)
	var sh_dist: float = maxf(0.0, _get_shadow_surface_y() - global_position.y - FOOT_OFFSET)
	var sh_scale: float = clampf(1.0 - sh_dist / 120.0, 0.35, 1.0)
	draw_circle(Vector2(0, FOOT_OFFSET + sh_dist), 8.5 * sh_scale, Color(0.0, 0.0, 0.0, 0.36 * sh_scale))
	if _sprite == null or _sprite.sprite_frames == null:
		var hero: HeroData = GameState.get_selected_hero()
		draw_rect(Rect2(Vector2(-8, -8), Vector2(16, 16)), Color(0.06, 0.05, 0.09, 1.0)); draw_rect(Rect2(Vector2(-7, -7), Vector2(14, 14)), Color.WHITE if _flash_timer > 0.0 else hero.body_color)
	if _parry_timer > 0.0: draw_circle(Vector2.ZERO, parry_radius, Color(1.0, 0.84, 0.28, 0.18)); draw_arc(Vector2.ZERO, parry_radius, 0.0, TAU, 28, Color(1.0, 0.84, 0.28, 0.95), 2.0)
	if _oath_dr_timer > 0.0: draw_arc(Vector2.ZERO, 16.0, 0.0, TAU, 24, Color(1.0, 0.92, 0.45, 0.85), 1.8)
	if _haste_timer > 0.0 or _speed_buff_timer > 0.0: draw_arc(Vector2.ZERO, 12.0, _orbit_angle, _orbit_angle + PI * 1.2, 16, Color(0.55, 0.94, 1.0, 0.85), 1.4)
	for i in range(GameState.MAX_GLYPH_CHARGES):
		var ang: float = _orbit_angle + i * (TAU / float(GameState.MAX_GLYPH_CHARGES))
		draw_rect(Rect2(Vector2(cos(ang), sin(ang)) * 14.0 - Vector2(2, 2), Vector2(4, 4)), Color(1.0, 0.86, 0.28, 1.0) if i < GameState.glyph_charges else Color(0.35, 0.4, 0.5, 0.28))
