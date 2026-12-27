class_name ArenaRenderer
extends Node2D

const _SideBg := preload("res://scripts/combat/side_scroller_bg_drawer.gd")

@export var arena_bounds: Rect2 = Rect2(10, 32, 460, 228)

var _torch_tex: Texture2D = null
var _temple_bg_tex: Texture2D = null
var _embers: Array[Dictionary] = []
var _layout_id: String = "courtyard_ruins"
var _flicker_time: float = 0.0
var biome_id: int = 0
var parallax_theme: String = "sword_ruins"
var theme_accent: Color = Color(0.133, 0.827, 0.933)
var _player_x: float = 120.0
var _boss_active: bool = false


func set_biome_for_stage(stage_idx: int, is_endless: bool) -> void:
	biome_id = 2 if (is_endless or stage_idx >= 8) else (1 if stage_idx >= 5 else 0)
	if is_endless or stage_idx >= 10:
		parallax_theme = "blood_moon_peak"
		theme_accent = Color(0.937, 0.267, 0.267)
	elif stage_idx >= 5:
		parallax_theme = "ancient_tomb"
		theme_accent = Color(0.961, 0.620, 0.043)
	elif stage_idx >= 2:
		parallax_theme = "sword_ruins"
		theme_accent = Color(0.133, 0.827, 0.933)
	else:
		parallax_theme = "bamboo_mist"
		theme_accent = Color(0.545, 0.361, 0.965)
	queue_redraw()


func set_theme(theme_id: String, accent: Color = Color(0.133, 0.827, 0.933)) -> void:
	parallax_theme = theme_id
	theme_accent = accent
	biome_id = 1 if theme_id == "blood_moon_peak" else (2 if theme_id == "ancient_tomb" else 0)
	queue_redraw()


func set_layout(layout: Dictionary) -> void:
	_layout_id = String(layout.get("id", "courtyard_ruins"))
	biome_id = clampi(int(layout.get("biome", biome_id)), 0, 2)
	queue_redraw()


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_torch_tex = load("res://assets/sprites/torch.png") as Texture2D
	if ResourceLoader.exists("res://assets/maps/combat_xianxia_temple.png"):
		_temple_bg_tex = load("res://assets/maps/combat_xianxia_temple.png") as Texture2D
	for _i in range(20):
		_embers.append({
			"pos": Vector2(randf_range(12.0, 468.0), randf_range(38.0, _SideBg.GROUND_Y - 4.0)),
			"spd": randf_range(9.0, 22.0),
			"phase": randf_range(0.0, TAU),
			"size": randf_range(0.9, 1.9),
		})


func _process(delta: float) -> void:
	_flicker_time += delta
	var tree := get_tree()
	if tree != null:
		var p := tree.get_first_node_in_group("player") as Node2D
		if p != null and is_instance_valid(p):
			_player_x = p.global_position.x
		_boss_active = false
		for n in tree.get_nodes_in_group("enemies"):
			if n is EnemyBase and (n as EnemyBase).data != null and (n as EnemyBase).data.is_boss:
				_boss_active = true
				break

	for em in _embers:
		var p_pos: Vector2 = em["pos"]
		p_pos.y -= float(em["spd"]) * delta
		p_pos.x += sin(_flicker_time * 1.8 + float(em["phase"])) * 7.0 * delta
		if p_pos.y < 32.0:
			p_pos.y = _SideBg.GROUND_Y - 4.0
			p_pos.x = randf_range(12.0, 468.0)
		em["pos"] = p_pos
	queue_redraw()


func set_aim_preview(_pos: Vector2, _radius: float, _color: Color) -> void: pass
func clear_aim_preview() -> void: pass


func _draw() -> void:
	_SideBg.draw_scene(self, {
		"biome_id": biome_id,
		"theme": parallax_theme,
		"accent": theme_accent,
		"t": _flicker_time,
		"parallax_x": (_player_x - 240.0),
		"boss_active": _boss_active,
		"embers": _embers,
		"torch_tex": _torch_tex,
		"temple_bg_tex": _temple_bg_tex,
	})
