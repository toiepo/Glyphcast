class_name PlayerEntity
extends CharacterBody2D

signal died
signal parry_succeeded(source_node: Node2D)
signal damaged(amount: float)

const BASE_MAX_HP: float = 100.0
const BASE_MOVE_SPEED: float = 82.0
const BASE_AUTO_DMG: float = 10.0
const BASE_AUTO_RATE: float = 1.6
const AUTO_RANGE: float = 165.0
const MAX_MANA: float = 100.0
const BASE_MANA_REGEN: float = 3.0
const BASE_MANA_ON_HIT: float = 2.5

var arena_bounds: Rect2 = Rect2(10, 32, 460, 228)
var joystick: FloatingJoystick = null
var projectiles_parent: Node2D = null
var vfx_parent: Node2D = null
var combat_active: bool = true
var attack_held: bool = false
var _last_facing: Vector2 = Vector2.RIGHT

var max_hp: float = BASE_MAX_HP
var hp: float = BASE_MAX_HP
var max_mana: float = MAX_MANA
var mana: float = MAX_MANA
var hit_radius: float = 8.0
var parry_radius: float = 28.0

var _attack_timer: float = 0.0
var _invuln_timer: float = 0.0
var _parry_timer: float = 0.0
var _parry_mana_gain: float = 25.0
var _oath_dr_timer: float = 0.0
var _oath_dr_pct: float = 0.0
var _haste_timer: float = 0.0
var _flash_timer: float = 0.0
var _orbit_angle: float = 0.0
var _locked_target: EnemyBase = null
var _is_dead: bool = false


var _sprite: AnimatedSprite2D = null
var _flash_mat: ShaderMaterial = null
var _loaded_hero_id: StringName = &""
var _bob_time: float = 0.0
var _attack_anim_timer: float = 0.0


func _ready() -> void:
	add_to_group("player")
	_ensure_sprite()
	EventBus.loadout_preset_changed.connect(func(_n): _sync_hero_sprite())
	EventBus.player_stats_changed.emit(hp, max_hp, mana, max_mana)


func _ensure_sprite() -> void:
	if _sprite != null:
		return
	_sprite = AnimatedSprite2D.new()
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.scale = Vector2(0.82, 0.82)
	_sprite.position = Vector2(0.0, -3.0)
	var sh := load("res://assets/shaders/hit_flash.gdshader") as Shader
	if sh != null:
		_flash_mat = ShaderMaterial.new()
		_flash_mat.shader = sh
		_sprite.material = _flash_mat
	add_child(_sprite)
	_sync_hero_sprite()


func _sync_hero_sprite() -> void:
	if _sprite == null:
		return
	var hero: HeroData = GameState.get_selected_hero()
	if _loaded_hero_id == hero.id and _sprite.sprite_frames != null:
		return
	_loaded_hero_id = hero.id
	var sheet_path: String = "res://assets/sprites/sheets/hero_%s_sheet.png" % String(hero.id)
	var sf := SpriteSheetBuilder.build_frames(sheet_path, 32, 32, {
		"idle": [0, 4, 6.0, true],
		"walk": [4, 4, 10.0, true],
		"attack": [8, 3, 14.0, false],
	})
	_sprite.sprite_frames = sf
	if sf != null:
		_sprite.play(&"idle")


func play_attack_anim() -> void:
	_attack_anim_timer = 0.22
	if _sprite != null and _sprite.sprite_frames != null and _sprite.sprite_frames.has_animation(&"attack"):
		_sprite.play(&"attack")


func reset_player(start_pos: Vector2) -> void:
	var hero: HeroData = GameState.get_selected_hero()
	global_position = start_pos
	max_hp = hero.base_hp + float(GameState.get_stat_level("hp")) * 15.0 + (30.0 if GameState.has_item("cloak_steel") else 0.0)
	hp = max_hp
	mana = MAX_MANA
	_attack_timer = 0.0
	_invuln_timer = 0.0
	_parry_timer = 0.0
	_parry_mana_gain = 25.0
	_oath_dr_timer = 0.0
	_oath_dr_pct = 0.0
	_haste_timer = 0.0
	_flash_timer = 0.0
	_is_dead = false
	_locked_target = null
	EventBus.player_stats_changed.emit(hp, max_hp, mana, max_mana)
	queue_redraw()


func _physics_process(delta: float) -> void:
	if _is_dead or not combat_active:
		return

	_orbit_angle += delta * 2.8
	_invuln_timer = maxf(0.0, _invuln_timer - delta)
	_parry_timer = maxf(0.0, _parry_timer - delta)
	_oath_dr_timer = maxf(0.0, _oath_dr_timer - delta)
	if _oath_dr_timer <= 0.0:
		_oath_dr_pct = 0.0
	_haste_timer = maxf(0.0, _haste_timer - delta)
	_flash_timer = maxf(0.0, _flash_timer - delta)

	var hero: HeroData = GameState.get_selected_hero()
	var mana_bonus_item: float = 1.2 if GameState.has_item("amulet_mana") else 0.0
	var mana_regen: float = hero.base_mana_regen + float(GameState.get_stat_level("mana_regen")) * 0.35 + float(GameState.perk_mods.get("mana_regen_bonus", 0.0)) + mana_bonus_item
	mana = minf(max_mana, mana + mana_regen * delta)

	var dir: Vector2 = _read_move_vector()
	_attack_anim_timer = maxf(0.0, _attack_anim_timer - delta)
	if dir.length() > 0.1:
		_last_facing = dir.normalized()
		_bob_time += delta * 10.0
	else:
		_bob_time = 0.0
	if _sprite != null:
		_sprite.flip_h = (_last_facing.x < -0.1)
		_sprite.position.y = -3.0 - (absf(sin(_bob_time)) * 1.2 if dir.length() > 0.1 else 0.0)
		if _sprite.sprite_frames != null:
			var want_anim: StringName = &"attack" if _attack_anim_timer > 0.0 else (&"walk" if dir.length() > 0.1 else &"idle")
			if _sprite.animation != want_anim:
				_sprite.play(want_anim)
	if _flash_mat != null:
		_flash_mat.set_shader_parameter("flash_amount", 1.0 if _flash_timer > 0.0 else 0.0)
	var spd_item_mult: float = 1.15 if GameState.has_item("boots_north") else 1.0
	var spd: float = hero.base_speed * float(GameState.perk_mods.get("move_speed_mult", 1.0)) * spd_item_mult
	velocity = dir * spd
	move_and_slide()
	global_position.x = clampf(global_position.x, arena_bounds.position.x + 8.0, arena_bounds.end.x - 8.0)
	global_position.y = clampf(global_position.y, arena_bounds.position.y + 8.0, arena_bounds.end.y - 8.0)

	_update_auto_attack(delta)
	EventBus.player_stats_changed.emit(hp, max_hp, mana, max_mana)
	queue_redraw()


func _read_move_vector() -> Vector2:
	if joystick != null and joystick.move_vector.length() > 0.01:
		return joystick.move_vector
	var kb := Vector2.ZERO
	if Input.is_key_pressed(KEY_A):
		kb.x -= 1.0
	if Input.is_key_pressed(KEY_D):
		kb.x += 1.0
	if Input.is_key_pressed(KEY_W):
		kb.y -= 1.0
	if Input.is_key_pressed(KEY_S):
		kb.y += 1.0
	return kb.normalized() if kb.length() > 0.0 else Vector2.ZERO


func _update_auto_attack(delta: float) -> void:
	_locked_target = _find_nearest_enemy(AUTO_RANGE)
	_attack_timer = maxf(0.0, _attack_timer - delta)
	var wants_attack: bool = attack_held or Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_J)
	if wants_attack and _attack_timer <= 0.0:
		var hero: HeroData = GameState.get_selected_hero()
		var haste_mult: float = 1.2 if _haste_timer > 0.0 else 1.0
		var rate: float = hero.base_auto_rate * float(GameState.perk_mods.get("auto_rate_mult", 1.0)) * haste_mult
		_attack_timer = 1.0 / maxf(0.4, rate)
		play_attack_anim()
		_fire_auto_projectile(_locked_target)


func _fire_auto_projectile(target: EnemyBase) -> void:
	if projectiles_parent == null:
		return
	var hero: HeroData = GameState.get_selected_hero()
	var dmg: float = (hero.base_auto_dmg + float(GameState.get_stat_level("auto_dmg")) * 2.5) * float(GameState.perk_mods.get("auto_dmg_mult", 1.0))
	var base_dir: Vector2 = (target.global_position - global_position).normalized() if (target != null and is_instance_valid(target)) else _last_facing
	var double_chance: float = float(GameState.perk_mods.get("double_shot_chance", 0.0))
	var extra_shot: bool = (double_chance > 0.0 and randf() < double_chance)
	if hero.id == &"frost_stalker":
		# Twin crystal darts with brief chill (+extra dart on double shot perk)
		var count: int = 3 if extra_shot else 2
		for i in range(count):
			var p := Projectile.new()
			var ang: float = (float(i) - float(count - 1) * 0.5) * 0.1
			p.setup(global_position, base_dir.rotated(ang), 255.0, dmg * 0.62, false, Color(0.54, 0.92, 1.0), self)
			p.chill_sec = 0.28
			p.on_player_hit_callback = _on_auto_hit
			projectiles_parent.add_child(p)
	elif hero.id == &"iron_paladin":
		# Wide piercing golden Holy Wave crescent
		var shots: int = 2 if extra_shot else 1
		for i in range(shots):
			var p := Projectile.new()
			var ang: float = 0.0 if shots == 1 else (-0.18 if i == 0 else 0.18)
			p.setup(global_position + base_dir * 6.0, base_dir.rotated(ang), 185.0, dmg * 1.05, false, Color(1.0, 0.84, 0.3), self)
			p.pierce_count = 2
			p.wave_visual = true
			p.lifetime = 0.42
			p.on_player_hit_callback = _on_auto_hit
			projectiles_parent.add_child(p)
	else:
		# Runebreaker: homing arcane bolt
		var shots: int = 2 if extra_shot else 1
		for i in range(shots):
			var p := Projectile.new()
			var ang: float = 0.0 if shots == 1 else (-0.12 if i == 0 else 0.12)
			p.setup(global_position, base_dir.rotated(ang), 225.0, dmg, false, hero.body_color, self)
			p.homing_strength = 4.6
			p.on_player_hit_callback = _on_auto_hit
			projectiles_parent.add_child(p)


func _on_auto_hit() -> void:
	var bonus: float = float(GameState.perk_mods.get("mana_on_hit_bonus", 0.0))
	add_mana(BASE_MANA_ON_HIT + bonus)


func _find_nearest_enemy(max_range: float) -> EnemyBase:
	var best: EnemyBase = null
	var best_dist: float = max_range
	for n in get_tree().get_nodes_in_group("enemies"):
		var e := n as EnemyBase
		if e == null or not is_instance_valid(e) or e.is_dead:
			continue
		var d: float = global_position.distance_to(e.global_position)
		if d <= best_dist:
			best_dist = d
			best = e
	return best


func activate_parry_window(duration: float, radius: float = 28.0, mana_gain: float = 25.0) -> void:
	_parry_timer = maxf(_parry_timer, duration)
	parry_radius = radius
	_parry_mana_gain = mana_gain
	queue_redraw()


func activate_oath_buff(duration: float, dr_pct: float) -> void:
	_oath_dr_timer = maxf(_oath_dr_timer, duration)
	_oath_dr_pct = maxf(_oath_dr_pct, dr_pct)
	queue_redraw()


func trigger_frost_haste(duration: float) -> void:
	if GameState.get_selected_hero().id == &"frost_stalker":
		_haste_timer = maxf(_haste_timer, duration)


func grant_dash_invuln(duration: float) -> void:
	_invuln_timer = maxf(_invuln_timer, duration)


func get_last_facing() -> Vector2:
	return _last_facing.normalized() if _last_facing.length() > 0.05 else Vector2.RIGHT


func is_parrying() -> bool:
	return _parry_timer > 0.0


func on_successful_parry(source_node: Node2D, counter_damage: float) -> void:
	add_mana(_parry_mana_gain)
	GameState.trigger_overcharge()
	var heal_pct: float = float(GameState.perk_mods.get("parry_heal_pct", 0.0))
	if heal_pct > 0.0:
		heal(max_hp * heal_pct)
	if source_node is EnemyBase and is_instance_valid(source_node):
		var e := source_node as EnemyBase
		e.status.apply_stun(1.8)
		if counter_damage > 0.0:
			e.take_damage(counter_damage, true, false)
	if vfx_parent != null:
		BoxVfx.spawn_text(vfx_parent, global_position + Vector2(0, -18), "PARRY! +%dMP" % int(round(_parry_mana_gain)), Color(1.0, 0.85, 0.28))
		BoxVfx.spawn_ring(vfx_parent, global_position, parry_radius + 8.0, Color(1.0, 0.85, 0.28), 0.22)
		SkillVfxPlayer.spawn(vfx_parent, "arcane__mana-burst", global_position, Color(0.5, 0.96, 1.0), 0.45, 0.0, true, 1.6)
	parry_succeeded.emit(source_node)


func spend_mana(amount: float) -> void:
	mana = maxf(0.0, mana - amount)
	EventBus.player_stats_changed.emit(hp, max_hp, mana, max_mana)


func add_mana(amount: float) -> void:
	mana = minf(max_mana, mana + amount)
	EventBus.player_stats_changed.emit(hp, max_hp, mana, max_mana)


func heal(amount: float) -> void:
	hp = minf(max_hp, hp + amount)
	if vfx_parent != null and amount >= 1.0:
		BoxVfx.spawn_text(vfx_parent, global_position + Vector2(0, -14), "+%d" % int(round(amount)), Color(0.45, 1.0, 0.6))
	EventBus.player_stats_changed.emit(hp, max_hp, mana, max_mana)


func take_damage(amount: float, source_node: Node2D = null) -> void:
	if _is_dead or _invuln_timer > 0.0:
		return
	if is_parrying():
		on_successful_parry(source_node, 25.0)
		return
	var final_dmg: float = amount
	# Iron Paladin passive: Ý Chí Cận Vệ (-12% dmg khi có quái trong tầm cận chiến)
	if GameState.get_selected_hero().id == &"iron_paladin" and _find_nearest_enemy(56.0) != null:
		final_dmg *= 0.88
	# Oath of Valor damage reduction buff
	if _oath_dr_timer > 0.0 and _oath_dr_pct > 0.0:
		final_dmg *= (1.0 - clampf(_oath_dr_pct, 0.0, 0.75))
	hp = maxf(0.0, hp - final_dmg)
	_invuln_timer = 0.45
	_flash_timer = 0.12
	if final_dmg >= max_hp * 0.15:
		GameState.lose_glyph_charge(1)
	if vfx_parent != null:
		BoxVfx.spawn_text(vfx_parent, global_position + Vector2(0, -14), "-%d" % int(round(final_dmg)), Color(1.0, 0.35, 0.42))
	damaged.emit(final_dmg)
	EventBus.player_stats_changed.emit(hp, max_hp, mana, max_mana)
	if hp <= 0.0:
		if GameState.consume_revive_potion():
			hp = max_hp * 0.45
			_invuln_timer = 1.6
			if vfx_parent != null:
				BoxVfx.spawn_text(vfx_parent, global_position + Vector2(0, -24), "HỒI SINH!", Color(0.45, 1.0, 0.65), 9)
				BoxVfx.spawn_ring(vfx_parent, global_position, 44.0, Color(0.45, 1.0, 0.65), 0.35)
			EventBus.player_stats_changed.emit(hp, max_hp, mana, max_mana)
			return
		_is_dead = true
		died.emit()


func _draw() -> void:
	draw_arc(Vector2.ZERO, AUTO_RANGE, 0.0, TAU, 36, Color(0.3, 0.88, 0.82, 0.12), 1.0)
	if _locked_target != null and is_instance_valid(_locked_target) and not _locked_target.is_dead:
		var rel: Vector2 = _locked_target.global_position - global_position
		draw_rect(Rect2(rel - Vector2(9, 9), Vector2(18, 18)), Color(0.3, 0.9, 0.85, 0.55), false, 1.0)
	draw_circle(Vector2(0, 7), 7.5, Color(0.0, 0.0, 0.0, 0.35))
	if _sprite == null or _sprite.sprite_frames == null:
		var hero: HeroData = GameState.get_selected_hero()
		var fill := Color.WHITE if _flash_timer > 0.0 else hero.body_color
		draw_rect(Rect2(Vector2(-8, -8), Vector2(16, 16)), Color(0.06, 0.05, 0.09, 1.0))
		draw_rect(Rect2(Vector2(-7, -7), Vector2(14, 14)), fill)
		draw_rect(Rect2(Vector2(-5, -5), Vector2(10, 4)), hero.trim_color)
	if _parry_timer > 0.0:
		draw_circle(Vector2.ZERO, parry_radius, Color(1.0, 0.84, 0.28, 0.18))
		draw_arc(Vector2.ZERO, parry_radius, 0.0, TAU, 28, Color(1.0, 0.84, 0.28, 0.95), 2.0)
	if _oath_dr_timer > 0.0:
		draw_arc(Vector2.ZERO, 16.0, 0.0, TAU, 24, Color(1.0, 0.92, 0.45, 0.85), 1.8)
	if _haste_timer > 0.0:
		draw_arc(Vector2.ZERO, 12.0, _orbit_angle, _orbit_angle + PI * 1.2, 16, Color(0.55, 0.94, 1.0, 0.85), 1.4)
	for i in range(GameState.MAX_GLYPH_CHARGES):
		var ang: float = _orbit_angle + i * (TAU / float(GameState.MAX_GLYPH_CHARGES))
		var gp := Vector2(cos(ang), sin(ang)) * 14.0
		var active: bool = i < GameState.glyph_charges
		var c := Color(1.0, 0.86, 0.28, 1.0) if active else Color(0.35, 0.4, 0.5, 0.28)
		draw_rect(Rect2(gp - Vector2(2, 2), Vector2(4, 4)), c)
