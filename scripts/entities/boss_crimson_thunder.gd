class_name BossCrimsonThunder
extends EnemyBase

const _Chap := preload("res://scripts/data/chapter_catalog.gd")
const BOSS_KEY := "boss_crimson_thunder"
const ACCENT := Color(0.937, 0.267, 0.267)
const GLYPH_ID := "glyph_thunder_word"

var _smash_cd: float = 3.0
var _bolt_cd: float = 3.8
var _phase2: bool = false
var _anim_t: float = 0.0
var _facing: float = -1.0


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
	_anim_t += delta * (5.2 if _phase2 else 3.4)
	if not _phase2 and hp <= max_hp * 0.5:
		_phase2 = true
		EventBus.boss_dialogue_changed.emit(_Chap.get_dialogue(BOSS_KEY, "phase2"), ACCENT)
		if vfx_parent != null:
			BoxVfx.spawn_light_pillar(vfx_parent, global_position.x, _SideBg.GROUND_Y, 64.0, ACCENT, 0.65)
			BoxVfx.spawn_text(vfx_parent, global_position + Vector2(0, -56), "THIÊN LÔI HÓA THÂN!", Color(1.0, 0.54, 0.48), 8)

	var to_p: Vector2 = player.global_position - global_position
	var dist_x: float = absf(to_p.x)
	_facing = signf(to_p.x) if dist_x > 2.0 else _facing

	_bolt_cd -= delta
	if _bolt_cd <= 0.0:
		_bolt_cd = 2.5 if _phase2 else 3.8
		var count: int = 3 if _phase2 else 2
		for i in range(count):
			var tx: float = clampf(player.global_position.x + (float(i) - float(count - 1) * 0.5) * 62.0, 36.0, 444.0)
			if vfx_parent != null:
				BoxVfx.spawn_light_pillar(vfx_parent, tx, _SideBg.GROUND_Y, 26.0, Color(1.0, 0.34, 0.30), 0.38)
			if absf(player.global_position.x - tx) <= 18.0:
				player.take_damage(data.contact_damage * 0.72, self)
		return

	_smash_cd -= delta
	if _smash_cd <= 0.0:
		_smash_cd = 2.6 if _phase2 else 3.6
		if vfx_parent != null:
			BoxVfx.spawn_shockwave_vfx(vfx_parent, Vector2(global_position.x, _SideBg.GROUND_Y), ACCENT, 0.34)
		if projectiles_parent != null:
			for sx in [-1.0, 1.0]:
				var w := Projectile.new()
				w.setup(Vector2(global_position.x, _SideBg.GROUND_Y - 11.0), Vector2(sx, 0.0), 178.0 if _phase2 else 148.0, data.contact_damage * 0.72, true, ACCENT, self)
				projectiles_parent.add_child(w)
		return

	if dist_x > 46.0 and not status.is_rooted():
		global_position.x += _facing * data.move_speed * (1.2 if _phase2 else 1.0) * speed_mult * delta
	elif dist_x <= 50.0 and _attack_cd <= 0.0:
		_attack_cd = 1.25 if _phase2 else 1.6
		if absf(player.global_position.y - global_position.y) <= 38.0:
			player.take_damage(data.contact_damage, self)


func take_damage(amount: float, is_skill: bool = false, is_basic: bool = true) -> void:
	super.take_damage(amount, is_skill, is_basic)
	if is_dead:
		_Chap.unlock_glyph(GLYPH_ID)
		EventBus.boss_dialogue_changed.emit(_Chap.get_dialogue(BOSS_KEY, "defeat"), ACCENT)
		EventBus.boss_hp_changed.emit("", 0.0, max_hp, false)
	else:
		EventBus.boss_hp_changed.emit(data.display_name, hp, max_hp, true)


func _draw() -> void:
	var f: float = _facing
	var bob: float = sin(_anim_t) * 2.0
	var armor := Color(0.32, 0.09, 0.11) if _flash_timer <= 0.0 else Color.WHITE
	var trim := Color(1.0, 0.72, 0.30)

	# Blood-moon thunder halo
	draw_circle(Vector2(0, -10), 34.0, Color(ACCENT.r, ACCENT.g, ACCENT.b, 0.14 if not _phase2 else 0.28))
	draw_arc(Vector2(0, -10), 32.0, 0.0, TAU, 24, Color(ACCENT.r, ACCENT.g, ACCENT.b, 0.65), 1.6)
	# Heavy armored titan legs & torso
	draw_rect(Rect2(Vector2(-12, 6), Vector2(9, 17)), Color(0.18, 0.07, 0.09))
	draw_rect(Rect2(Vector2(3, 6), Vector2(9, 17)), Color(0.18, 0.07, 0.09))
	draw_colored_polygon(PackedVector2Array([
		Vector2(-20, -18 + bob), Vector2(20, -18 + bob), Vector2(14, 10 + bob), Vector2(-14, 10 + bob),
	]), armor)
	draw_rect(Rect2(Vector2(-22, -20 + bob), Vector2(10, 12)), armor.lightened(0.15))
	draw_rect(Rect2(Vector2(12, -20 + bob), Vector2(10, 12)), armor.lightened(0.15))
	draw_rect(Rect2(Vector2(-20, -18 + bob), Vector2(40, 2)), trim)

	# Horned thunder crown helm
	draw_rect(Rect2(Vector2(-9, -30 + bob), Vector2(18, 13)), armor.darkened(0.15))
	draw_colored_polygon(PackedVector2Array([Vector2(-9, -28 + bob), Vector2(-17, -40 + bob), Vector2(-5, -30 + bob)]), trim)
	draw_colored_polygon(PackedVector2Array([Vector2(9, -28 + bob), Vector2(17, -40 + bob), Vector2(5, -30 + bob)]), trim)
	draw_rect(Rect2(Vector2(-5, -24 + bob), Vector2(4, 2.5)), Color(1.0, 0.92, 0.4))
	draw_rect(Rect2(Vector2(1, -24 + bob), Vector2(4, 2.5)), Color(1.0, 0.92, 0.4))

	# Giant lightning halberd
	var h_bot := Vector2(f * 16.0, 18.0 + bob)
	var h_top := Vector2(f * 26.0, -34.0 + bob)
	draw_line(h_bot, h_top, Color(0.95, 0.85, 0.72), 2.8)
	draw_colored_polygon(PackedVector2Array([
		h_top, h_top + Vector2(f * 10, 6), h_top + Vector2(f * 6, 16), h_top + Vector2(-f * 2, 10),
	]), ACCENT)
	var r_hp: float = clampf(hp / maxf(1.0, max_hp), 0.0, 1.0)
	draw_rect(Rect2(Vector2(-22, -45), Vector2(44, 3.0)), Color(0.08, 0.05, 0.08))
	draw_rect(Rect2(Vector2(-22, -45), Vector2(44 * r_hp, 3.0)), ACCENT)
