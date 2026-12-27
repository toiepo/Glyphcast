class_name StageRuleController
extends Node2D

const _SideBg := preload("res://scripts/combat/side_scroller_bg_drawer.gd")
const _Chap := preload("res://scripts/data/chapter_catalog.gd")
const _Mist := preload("res://scripts/combat/toxic_mist_hazard.gd")
const STAGE1_CFG := "res://resources/chapters/stage_01_bi_ngan_lam.json"

var rule_id: String = ""
var rule_name: String = ""
var accent_color: Color = Color(0.13, 0.83, 0.93)
var active: bool = false
var player: PlayerEntity = null
var projectiles_parent: Node2D = null
var vfx_parent: Node2D = null

var _timer: float = 0.0
var _dmg_tick: float = 0.0
var _mist_phase: int = 0 # 0=calm, 1=warn, 2=active
var _lit_plat_idx: int = 0
var _plat_glyph_acc: float = 0.0
var _rebound_counter: int = 0
var _mist_hazard: _Mist = null
var _bolt_xs: Array[float] = []
var _bolt_state: int = 0 # 0=idle, 1=warn, 2=flash
var _bolt_timer: float = 0.0


func _ready() -> void:
	z_index = 2
	_mist_hazard = _Mist.new()
	_mist_hazard.name = "ToxicMistHazard"
	add_child(_mist_hazard)
	EventBus.skill_cast_requested.connect(_on_skill_cast)


func _exit_tree() -> void:
	if EventBus.skill_cast_requested.is_connected(_on_skill_cast):
		EventBus.skill_cast_requested.disconnect(_on_skill_cast)


func configure_for_stage(stage_idx: int, is_training: bool = false) -> void:
	reset_state()
	if is_training:
		active = false
		rule_id = ""
		rule_name = ""
		if _mist_hazard != null:
			_mist_hazard.active = false
			_mist_hazard.reset_state()
		queue_redraw()
		return
	var ch: Dictionary = _Chap.get_chapter_for_stage(stage_idx)
	rule_id = String(ch.get("stage_rule_id", ""))
	rule_name = String(ch.get("stage_rule_name", ""))
	accent_color = _Chap.get_accent_color(ch)
	active = not rule_id.is_empty()
	if _mist_hazard != null:
		_mist_hazard.player = player
		_mist_hazard.vfx_parent = vfx_parent
		if rule_id == "poison_mist":
			var cfg := {}
			if FileAccess.file_exists(STAGE1_CFG):
				var p: Variant = JSON.parse_string(FileAccess.get_file_as_string(STAGE1_CFG))
				if typeof(p) == TYPE_DICTIONARY:
					cfg = (p as Dictionary).get("toxic_mist", {})
			_mist_hazard.configure(cfg)
		else:
			_mist_hazard.active = false
			_mist_hazard.reset_state()
	queue_redraw()


func reset_state() -> void:
	_timer = 0.0
	_dmg_tick = 0.0
	_mist_phase = 0
	_lit_plat_idx = 0
	_plat_glyph_acc = 0.0
	_rebound_counter = 0
	_bolt_xs.clear()
	_bolt_state = 0
	_bolt_timer = 0.0
	queue_redraw()


func get_lit_platform_index() -> int:
	return _lit_plat_idx if (active and rule_id == "glyph_platforms") else -1


func is_mist_active() -> bool:
	return _mist_hazard != null and _mist_hazard.is_active()


func trigger_mist_now() -> void:
	if _mist_hazard != null and _mist_hazard.active:
		_mist_hazard.trigger_now()


func set_mist_interval(sec: float) -> void:
	if _mist_hazard != null and _mist_hazard.active:
		_mist_hazard.set_interval(sec)


func get_mist_hazard() -> _Mist:
	return _mist_hazard


func _process(delta: float) -> void:
	if not active or player == null or not is_instance_valid(player) or not player.combat_active:
		return
	_timer += delta
	match rule_id:
		"glyph_platforms":
			_tick_glyph_platforms(delta)
		"heaven_lightning":
			_tick_heaven_lightning(delta)
	queue_redraw()


func _tick_poison_mist(delta: float) -> void:
	# 9.0s cycle: 0..3.3 calm, 3.3..5.5 warning, 5.5..9.0 active toxic mist
	var cyc: float = fmod(_timer, 9.0)
	_mist_phase = 0 if cyc < 3.3 else (1 if cyc < 5.5 else 2)
	if _mist_phase == 2:
		_dmg_tick -= delta
		if _dmg_tick <= 0.0:
			_dmg_tick = 0.65
			if player.global_position.y >= _SideBg.GROUND_Y - 26.0:
				player.take_damage(maxf(6.0, player.max_hp * 0.05), null)
	else:
		_dmg_tick = 0.2


func _tick_glyph_platforms(delta: float) -> void:
	_lit_plat_idx = int(_timer / 6.0) % _SideBg.PLATFORMS.size()
	var plat: Rect2 = _SideBg.PLATFORMS[_lit_plat_idx]
	var on_lit: bool = (
		player.global_position.x >= plat.position.x - 4.0
		and player.global_position.x <= plat.end.x + 4.0
		and absf((player.global_position.y + 8.0) - plat.position.y) <= 8.0
	)
	if on_lit:
		player.add_mana(14.0 * delta)
		_plat_glyph_acc += delta
		if _plat_glyph_acc >= 2.2:
			_plat_glyph_acc = 0.0
			GameState.add_glyph_charge(1)


func _tick_heaven_lightning(delta: float) -> void:
	_bolt_timer += delta
	if _bolt_state == 0 and _bolt_timer >= 4.2:
		_bolt_state = 1
		_bolt_timer = 0.0
		_bolt_xs.clear()
		var x1: float = clampf(player.global_position.x + randf_range(-18.0, 18.0), 42.0, 438.0)
		var x2: float = clampf(480.0 - x1 + randf_range(-36.0, 36.0), 42.0, 438.0)
		if absf(x2 - x1) < 58.0:
			x2 = clampf(x1 + 92.0, 42.0, 438.0)
		_bolt_xs.append(x1)
		_bolt_xs.append(x2)
	elif _bolt_state == 1 and _bolt_timer >= 1.2:
		_bolt_state = 2
		_bolt_timer = 0.0
		for bx in _bolt_xs:
			if vfx_parent != null:
				BoxVfx.spawn_light_pillar(vfx_parent, bx, _SideBg.GROUND_Y, 26.0, Color(1.0, 0.36, 0.30), 0.36)
			if absf(player.global_position.x - bx) <= 18.0:
				player.take_damage(maxf(10.0, player.max_hp * 0.09), null)
	elif _bolt_state == 2 and _bolt_timer >= 0.35:
		_bolt_state = 0
		_bolt_timer = 0.0
		_bolt_xs.clear()


func _on_skill_cast(_skill: SkillData) -> void:
	if not active or rule_id != "sword_rebound" or projectiles_parent == null or player == null or not is_instance_valid(player):
		return
	var dir_x: float = 1.0 if player.get_last_facing().x >= 0.0 else -1.0
	var sp := Projectile.new()
	sp.setup(player.global_position + Vector2(dir_x * 14.0, -8.0), Vector2(dir_x, 0.0), 215.0, 26.0, false, accent_color, player)
	projectiles_parent.add_child(sp)
	# If Sword Saint Boss is <= 50% HP, every 2nd player skill triggers a rebounded cyan sword
	var tree := get_tree()
	if tree == null:
		return
	for n in tree.get_nodes_in_group("enemies"):
		if n is BossSwordSaint and is_instance_valid(n):
			var boss := n as BossSwordSaint
			if boss.hp <= boss.max_hp * 0.5:
				_rebound_counter += 1
				if _rebound_counter % 2 == 0:
					var rdir: Vector2 = (player.global_position - boss.global_position).normalized()
					var rp := Projectile.new()
					rp.setup(boss.global_position + Vector2(0, -16), rdir, 170.0, 14.0, true, Color(0.95, 0.45, 1.0), boss)
					projectiles_parent.add_child(rp)
			break


func _draw() -> void:
	if not active:
		return
	if rule_id == "poison_mist" and _mist_phase > 0:
		var h: float = 10.0 if _mist_phase == 1 else 26.0
		var alpha: float = (0.28 + 0.16 * absf(sin(_timer * 10.0))) if _mist_phase == 1 else 0.48
		draw_rect(Rect2(0.0, _SideBg.GROUND_Y - h, 480.0, h + 2.0), Color(0.55, 0.25, 0.92, alpha))
		draw_line(Vector2(0.0, _SideBg.GROUND_Y - h), Vector2(480.0, _SideBg.GROUND_Y - h), Color(0.84, 0.62, 1.0, 0.85), 1.4)
	elif rule_id == "glyph_platforms":
		var plat: Rect2 = _SideBg.PLATFORMS[_lit_plat_idx]
		var pulse: float = 0.55 + 0.35 * absf(sin(_timer * 5.0))
		draw_rect(plat.grow(2.0), Color(0.96, 0.62, 0.04, 0.26 * pulse))
		draw_rect(plat.grow(2.0), Color(1.0, 0.86, 0.34, 0.92 * pulse), false, 1.6)
	elif rule_id == "heaven_lightning" and _bolt_state == 1:
		var blink: float = 0.35 + 0.45 * absf(sin(_timer * 18.0))
		for bx in _bolt_xs:
			draw_rect(Rect2(bx - 11.0, 28.0, 22.0, _SideBg.GROUND_Y - 28.0), Color(1.0, 0.22, 0.24, 0.16 * blink))
			draw_line(Vector2(bx, 28.0), Vector2(bx, _SideBg.GROUND_Y), Color(1.0, 0.82, 0.36, 0.85 * blink), 1.4)
