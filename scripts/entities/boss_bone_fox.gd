class_name BossBoneFox
extends EnemyBase

## Bạch Cốt Yêu Hồ 2-Phase Boss FSM (4x4 sheet: Idle / Move / Attack / Cast).
## Config loaded from res://resources/chapters/stage_01_bi_ngan_lam.json.

enum State {
	INTRO, IDLE_PROWL, REPOSITION,
	SKILL_POUNCE_SLASH, SKILL_GHOST_FIRE_FAN, SKILL_DOUBLE_CLAW,
	PHASE_TRANSITION, SKILL_GRAVE_FIRE_PILLARS, SKILL_SHADOW_DOUBLE_DASH,
	STAGGERED, DEAD
}

const _Chap := preload("res://scripts/data/chapter_catalog.gd")
const _Meta := preload("res://scripts/data/lobby_meta_service.gd")
const CFG_PATH := "res://resources/chapters/stage_01_bi_ngan_lam.json"
const SHEET_PATH := "res://assets/sprites/chibi/boss_bone_fox_sheet.png"
const BOSS_KEY := "boss_bone_fox"
const ACCENT := Color(0.545, 0.361, 0.965)
const GLYPH_ID := "glyph_phantom_step"

var current_phase: int = 1
var _state: State = State.IDLE_PROWL
var _state_timer: float = 0.0
var _facing: float = -1.0
var _last_skill: State = State.INTRO
var _cfg: Dictionary = {}
var _step_done: int = 0
var _pillar_xs: Array[float] = []
var _dlg_intro: String = "Kẻ xâm nhập rừng cổ... đều phải ở lại."
var _dlg_p2: String = "Đừng chạm vào mộ của người..."
var _dlg_def: String = "Chủ nhân... ta không giữ được nữa rồi..."


func setup(p_data: EnemyData, hp_mult: float, pos: Vector2, p_proj: Node2D, p_vfx: Node2D) -> void:
	_load_stage_cfg()
	super.setup(p_data, hp_mult, pos, p_proj, p_vfx)
	if not _cfg.is_empty():
		max_hp = float(_cfg.get("max_hp", max_hp)) * hp_mult
		hp = max_hp
	_apply_fox_sheet()
	EventBus.boss_hp_changed.emit(p_data.display_name, hp, max_hp, true)
	EventBus.boss_dialogue_changed.emit(_dlg_intro, ACCENT)


func _load_stage_cfg() -> void:
	if not FileAccess.file_exists(CFG_PATH): return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CFG_PATH))
	if typeof(parsed) != TYPE_DICTIONARY: return
	_cfg = (parsed as Dictionary).get("boss", {})
	var dlgs: Dictionary = _cfg.get("dialogues", {})
	_dlg_intro = String(dlgs.get("intro", _dlg_intro))
	_dlg_p2 = String(dlgs.get("phase2", _dlg_p2))
	_dlg_def = String(dlgs.get("defeat", _dlg_def))


func _ensure_sprite() -> void:
	super._ensure_sprite()
	_apply_fox_sheet()


func _apply_fox_sheet() -> void:
	if _sprite == null or not ResourceLoader.exists(SHEET_PATH): return
	var csf := SpriteSheetBuilder.build_grid_frames(SHEET_PATH, 160, 160, {
		"idle": [0, 0, 4, 6.0, true], "walk": [1, 0, 4, 9.0, true],
		"attack": [2, 0, 4, 11.0, false], "cast": [3, 0, 4, 8.0, false],
	})
	_sprite.sprite_frames = csf; _using_chibi_sheet = (csf != null)
	_base_scale = 0.54; _sprite.scale = Vector2(_base_scale, _base_scale); _sprite.position.y = -20.0
	if csf != null: _sprite.play(&"idle")


func get_fsm_state() -> int: return int(_state)


func _enter_state(next_st: State) -> void:
	_state = next_st; _state_timer = 0.0; _step_done = 0
	if _sprite == null or _sprite.sprite_frames == null: return
	match next_st:
		State.IDLE_PROWL, State.INTRO:
			if _sprite.sprite_frames.has_animation(&"idle"): _sprite.play(&"idle")
		State.REPOSITION, State.SKILL_POUNCE_SLASH, State.SKILL_SHADOW_DOUBLE_DASH:
			if _sprite.sprite_frames.has_animation(&"walk"): _sprite.play(&"walk")
		State.SKILL_DOUBLE_CLAW:
			if _sprite.sprite_frames.has_animation(&"attack"): _sprite.play(&"attack"); _sprite.frame = 0
		State.PHASE_TRANSITION, State.SKILL_GHOST_FIRE_FAN, State.SKILL_GRAVE_FIRE_PILLARS:
			if _sprite.sprite_frames.has_animation(&"cast"): _sprite.play(&"cast"); _sprite.frame = 0
		State.STAGGERED:
			_sprite.animation = &"idle"; _sprite.pause(); _sprite.frame = 0


func _trigger_phase2() -> void:
	current_phase = 2
	_enter_state(State.PHASE_TRANSITION)
	EventBus.boss_dialogue_changed.emit(_dlg_p2, ACCENT)
	var tree := get_tree()
	if tree != null:
		var rules := tree.get_first_node_in_group("stage_rules")
		if rules != null and rules.has_method("set_mist_interval"):
			rules.call("set_mist_interval", 11.0)
	if vfx_parent != null:
		BoxVfx.spawn_light_pillar(vfx_parent, global_position.x, _SideBg.GROUND_Y, 54.0, ACCENT, 0.65)
		BoxVfx.spawn_text(vfx_parent, global_position + Vector2(0, -44), "U HỒN CUỒNG NỘ!", Color(0.82, 0.62, 1.0), 8)


func _tick_ai(delta: float, player: PlayerEntity, speed_mult: float) -> void:
	if is_dead: _state = State.DEAD; return
	if current_phase == 1 and hp <= max_hp * float(_cfg.get("phase2_hp_ratio", 0.5)):
		_trigger_phase2(); return
	_state_timer += delta
	var to_p: Vector2 = player.global_position - global_position
	var dist_x: float = absf(to_p.x)
	if _state == State.IDLE_PROWL or _state == State.REPOSITION:
		_facing = signf(to_p.x) if dist_x > 2.0 else _facing
	if _sprite != null: _sprite.flip_h = (_facing < 0.0)

	match _state:
		State.PHASE_TRANSITION:
			if _state_timer >= 1.5: _enter_state(State.SKILL_GRAVE_FIRE_PILLARS)
		State.STAGGERED:
			if _state_timer >= float(_cfg.get("stagger_sec", 1.2)): _enter_state(State.IDLE_PROWL)
		State.IDLE_PROWL:
			if dist_x > 72.0 and not status.is_rooted():
				global_position.x += _facing * data.move_speed * speed_mult * delta
			if _state_timer >= (0.85 if current_phase == 2 else 1.1):
				_pick_next_skill(dist_x)
		State.SKILL_POUNCE_SLASH:
			_tick_pounce(delta, player)
		State.SKILL_GHOST_FIRE_FAN:
			if _step_done == 0 and _state_timer >= 0.35:
				_step_done = 1; _fire_ghost_fan(player, int(_cfg.get("fire_fan_count", 3)))
			if _state_timer >= 1.0: _enter_state(State.IDLE_PROWL)
		State.SKILL_DOUBLE_CLAW:
			_tick_double_claw(player)
		State.SKILL_GRAVE_FIRE_PILLARS:
			_tick_fire_pillars(player)
		State.SKILL_SHADOW_DOUBLE_DASH:
			_tick_shadow_dash(delta, player)


func _pick_next_skill(dist_x: float) -> void:
	var pool: Array[State] = [State.SKILL_POUNCE_SLASH, State.SKILL_GHOST_FIRE_FAN]
	if dist_x <= 68.0: pool.append(State.SKILL_DOUBLE_CLAW)
	if current_phase == 2:
		pool.append(State.SKILL_GRAVE_FIRE_PILLARS)
		pool.append(State.SKILL_SHADOW_DOUBLE_DASH)
	pool.erase(_last_skill)
	var chosen: State = pool[randi() % pool.size()] if not pool.is_empty() else State.SKILL_POUNCE_SLASH
	_last_skill = chosen
	if chosen == State.SKILL_GRAVE_FIRE_PILLARS:
		_pillar_xs.clear()
		var p := get_tree().get_first_node_in_group("player") as PlayerEntity
		var cx: float = p.global_position.x if p != null else 240.0
		for ox in [-86.0, 0.0, 86.0]: _pillar_xs.append(clampf(cx + ox, 36.0, 444.0))
	_enter_state(chosen)


func _tick_pounce(delta: float, player: PlayerEntity) -> void:
	var tel: float = float(_cfg.get("pounce_telegraph_sec", 0.6))
	if _state_timer < tel: return
	if _step_done == 0:
		_step_done = 1
		if _sprite != null and _sprite.sprite_frames != null: _sprite.play(&"attack"); _sprite.frame = 1
	global_position.x = clampf(global_position.x + _facing * 230.0 * delta, arena_bounds.position.x + 24.0, arena_bounds.end.x - 24.0)
	if _step_done == 1 and absf(player.global_position.x - global_position.x) <= 36.0 and absf(player.global_position.y - global_position.y) <= 28.0:
		_step_done = 2
		if player.is_parrying():
			player.on_successful_parry(self, 45.0)
			if GameState.get_selected_hero().id == &"sword_master": GameState.add_glyph_charge(1)
			_enter_state(State.STAGGERED); return
		player.take_damage(float(_cfg.get("pounce_damage", 20.0)), self)
	if _state_timer >= tel + 0.55: _enter_state(State.IDLE_PROWL)


func _tick_double_claw(player: PlayerEntity) -> void:
	var dmg: float = float(_cfg.get("claw_damage", 15.0))
	if _step_done == 0 and _state_timer >= 0.25:
		_step_done = 1
		if absf(player.global_position.x - global_position.x) <= 44.0: player.take_damage(dmg, self)
	elif _step_done == 1 and _state_timer >= 0.58:
		_step_done = 2
		if absf(player.global_position.x - global_position.x) <= 46.0:
			if player.is_parrying():
				player.on_successful_parry(self, 40.0); _enter_state(State.STAGGERED); return
			player.take_damage(dmg * 1.15, self)
	if _state_timer >= 1.35: _enter_state(State.IDLE_PROWL)


func _tick_fire_pillars(player: PlayerEntity) -> void:
	var tel: float = float(_cfg.get("pillar_telegraph_sec", 1.0))
	if _step_done == 0 and _state_timer >= tel:
		_step_done = 1
		var dmg: float = float(_cfg.get("pillar_damage", 18.0))
		for px in _pillar_xs:
			if vfx_parent != null: BoxVfx.spawn_light_pillar(vfx_parent, px, _SideBg.GROUND_Y, 28.0, ACCENT, 0.58)
			if absf(player.global_position.x - px) <= 18.0: player.take_damage(dmg, self)
	if _state_timer >= tel + float(_cfg.get("pillar_duration_sec", 0.6)): _enter_state(State.IDLE_PROWL)


func _tick_shadow_dash(delta: float, player: PlayerEntity) -> void:
	if _state_timer >= 0.42 and _state_timer < 0.72:
		global_position.x = clampf(global_position.x + _facing * 240.0 * delta, arena_bounds.position.x + 24.0, arena_bounds.end.x - 24.0)
	elif _state_timer >= 1.12 and _step_done == 0:
		_step_done = 1
		if absf(player.global_position.x - global_position.x) <= 46.0:
			if player.is_parrying(): player.on_successful_parry(self, 52.0); _enter_state(State.STAGGERED); return
			player.take_damage(22.0, self)
	if _state_timer >= 2.0: _enter_state(State.IDLE_PROWL)


func _fire_ghost_fan(player: PlayerEntity, count: int) -> void:
	if projectiles_parent == null or player == null or not is_instance_valid(player): return
	var base_dir: Vector2 = (player.global_position - global_position).normalized()
	for i in range(count):
		var spread: float = (float(i) - float(count - 1) * 0.5) * 0.24
		var p := Projectile.new()
		p.setup(global_position + Vector2(_facing * 18.0, -10.0), base_dir.rotated(spread), 124.0, float(_cfg.get("fire_fan_damage", 14.0)), true, Color(0.72, 0.42, 1.0), self)
		projectiles_parent.add_child(p)


func take_damage(amount: float, is_skill: bool = false, is_basic: bool = true) -> void:
	if is_dead: return
	if _state == State.PHASE_TRANSITION and amount < max_hp: return
	var adj: float = amount * (float(_cfg.get("stagger_dmg_mult", 1.25)) if _state == State.STAGGERED else 1.0)
	if current_phase == 1 and amount < max_hp and hp - adj <= max_hp * 0.5:
		hp = max_hp * 0.5; _trigger_phase2()
		EventBus.boss_hp_changed.emit(data.display_name, hp, max_hp, true); return
	super.take_damage(adj, is_skill, is_basic)
	if is_dead:
		_Chap.unlock_glyph(GLYPH_ID)
		if not bool(SaveManager.data.get("ch1_first_clear", false)):
			SaveManager.data["ch1_first_clear"] = true
			GameState.add_gold(600); _Meta.add_hero_shards(&"sylvan_ranger", 10); SaveManager.save_now()
		EventBus.boss_dialogue_changed.emit(_dlg_def, ACCENT)
		EventBus.boss_hp_changed.emit("", 0.0, max_hp, false)
	else:
		EventBus.boss_hp_changed.emit(data.display_name, hp, max_hp, true)


func _draw() -> void:
	if _state == State.SKILL_POUNCE_SLASH and _state_timer < float(_cfg.get("pounce_telegraph_sec", 0.6)):
		draw_line(Vector2.ZERO, Vector2(_facing * 120.0, 0.0), Color(0.84, 0.48, 1.0, 0.72), 2.4)
	if _state == State.SKILL_GRAVE_FIRE_PILLARS and _step_done == 0:
		for px in _pillar_xs:
			var lx: float = px - global_position.x
			draw_arc(Vector2(lx, _SideBg.GROUND_Y - global_position.y - 2.0), 18.0, 0.0, TAU, 18, Color(0.84, 0.48, 1.0, 0.85), 1.8)
	super._draw()
	if current_phase == 2:
		draw_arc(Vector2(0, -14), 34.0, 0.0, TAU, 24, Color(ACCENT.r, ACCENT.g, ACCENT.b, 0.40), 1.4)
