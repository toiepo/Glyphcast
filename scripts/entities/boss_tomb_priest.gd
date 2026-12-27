class_name BossTombPriest
extends EnemyBase

const _Chap := preload("res://scripts/data/chapter_catalog.gd")
const BOSS_KEY := "boss_tomb_priest"
const ACCENT := Color(0.961, 0.620, 0.043)
const GLYPH_ID := "glyph_seal_suppress"

var _obelisk_angle: float = 0.0
var _volley_cd: float = 2.8
var _hover_t: float = 0.0
var _phase2: bool = false


func setup(p_data: EnemyData, hp_mult: float, pos: Vector2, p_proj: Node2D, p_vfx: Node2D) -> void:
	super.setup(p_data, hp_mult, pos, p_proj, p_vfx)
	if _sprite != null:
		_sprite.visible = false
	EventBus.boss_hp_changed.emit(p_data.display_name, hp, max_hp, true)
	EventBus.boss_dialogue_changed.emit(_Chap.get_dialogue(BOSS_KEY, "intro"), ACCENT)


func _ensure_sprite() -> void:
	super._ensure_sprite()
	if _sprite != null:
		_sprite.visible = false


func _tick_ai(delta: float, player: PlayerEntity, speed_mult: float) -> void:
	_hover_t += delta * 2.4
	_obelisk_angle += delta * (2.6 if _phase2 else 1.5)
	if not _phase2 and hp <= max_hp * 0.5:
		_phase2 = true
		EventBus.boss_dialogue_changed.emit(_Chap.get_dialogue(BOSS_KEY, "phase2"), ACCENT)
		if vfx_parent != null:
			BoxVfx.spawn_light_pillar(vfx_parent, global_position.x, _SideBg.GROUND_Y, 54.0, ACCENT, 0.6)
			BoxVfx.spawn_text(vfx_parent, global_position + Vector2(0, -44), "CỔ ẤN PHONG THIÊN!", Color(1.0, 0.86, 0.36), 8)
		_fire_rune_beams(player, 6)

	# Hover gracefully over the upper arena
	var target_x: float = clampf(310.0 + sin(_hover_t * 0.65) * 95.0, arena_bounds.position.x + 60.0, arena_bounds.end.x - 42.0)
	var target_y: float = 104.0 + sin(_hover_t * 1.4) * 14.0
	if not status.is_rooted():
		global_position.x = move_toward(global_position.x, target_x, data.move_speed * speed_mult * delta)
		global_position.y = move_toward(global_position.y, target_y, data.move_speed * 0.8 * speed_mult * delta)

	_volley_cd -= delta
	if _volley_cd <= 0.0:
		_volley_cd = 2.1 if _phase2 else 3.0
		_fire_rune_beams(player, 4 if _phase2 else 3)


func _fire_rune_beams(player: PlayerEntity, count: int) -> void:
	if projectiles_parent == null or player == null or not is_instance_valid(player):
		return
	for i in range(count):
		var a: float = _obelisk_angle + float(i) * (TAU / float(count))
		var origin := global_position + Vector2(cos(a) * 32.0, sin(a) * 24.0)
		var dir: Vector2 = (player.global_position - origin).normalized()
		var p := Projectile.new()
		p.setup(origin, dir, 152.0 if _phase2 else 128.0, data.contact_damage * 0.62, true, Color(1.0, 0.78, 0.24), self)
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
	var robe := Color(0.24, 0.17, 0.11) if _flash_timer <= 0.0 else Color.WHITE
	var gold := ACCENT
	# Floating golden glyph halo behind priest
	draw_arc(Vector2(0, -4), 28.0, 0.0, TAU, 28, Color(gold.r, gold.g, gold.b, 0.42 if not _phase2 else 0.76), 1.4)
	# Tattered priest robe silhouette
	draw_colored_polygon(PackedVector2Array([
		Vector2(0, -22), Vector2(12, -10), Vector2(16, 18), Vector2(6, 14),
		Vector2(0, 22), Vector2(-6, 14), Vector2(-16, 18), Vector2(-12, -10),
	]), robe)
	# Gold stole & ancient mask
	draw_rect(Rect2(Vector2(-3, -10), Vector2(6, 22)), Color(gold.r, gold.g, gold.b, 0.82))
	draw_colored_polygon(PackedVector2Array([Vector2(0, -24), Vector2(7, -14), Vector2(0, -6), Vector2(-7, -14)]), Color(0.95, 0.86, 0.62))
	draw_circle(Vector2(-2.5, -14), 1.4, gold)
	draw_circle(Vector2(2.5, -14), 1.4, gold)
	# 4 orbiting ancient stone rune obelisks
	for i in range(4):
		var a: float = _obelisk_angle + float(i) * (TAU * 0.25)
		var op := Vector2(cos(a) * 34.0, sin(a) * 22.0 - 4.0)
		draw_rect(Rect2(op - Vector2(4, 7), Vector2(8, 14)), Color(0.26, 0.22, 0.18))
		draw_rect(Rect2(op - Vector2(4, 7), Vector2(8, 14)), gold, false, 1.2)
		draw_line(op + Vector2(0, -4), op + Vector2(0, 4), Color(1.0, 0.92, 0.55), 1.4)
	var r_hp: float = clampf(hp / maxf(1.0, max_hp), 0.0, 1.0)
	draw_rect(Rect2(Vector2(-18, -32), Vector2(36, 2.5)), Color(0.08, 0.06, 0.12))
	draw_rect(Rect2(Vector2(-18, -32), Vector2(36 * r_hp, 2.5)), gold)
