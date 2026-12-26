class_name LootDrop
extends Node2D

const _EqCat := preload("res://scripts/data/equipment_catalog.gd")
const _Equip := preload("res://scripts/data/equipment_service.gd")
const _Cache := preload("res://scripts/vfx/procedural_sprite_cache.gd")

const PICKUP_RADIUS: float = 22.0
const MAGNET_RADIUS: float = 54.0

var item_dict: Dictionary = {}
var player_ref: Node2D = null
var vfx_parent: Node2D = null
var _icon_tex: Texture2D = null
var _age: float = 0.0
var _collected: bool = false


func setup(p_item_dict: Dictionary, p_pos: Vector2, p_player_or_vfx: Node2D = null) -> void:
	item_dict = p_item_dict
	global_position = p_pos
	if p_player_or_vfx is PlayerEntity:
		player_ref = p_player_or_vfx
	elif p_player_or_vfx != null:
		vfx_parent = p_player_or_vfx
	var slot_k: String = String(item_dict.get("slot", "weapon"))
	var cls_k: String = String(item_dict.get("hero_class", "mage"))
	var rarity: int = clampi(int(item_dict.get("rarity", 0)), 0, 4)
	_icon_tex = _Cache.get_equip_icon(slot_k, cls_k, rarity)
	add_to_group("loot_drops")
	z_index = 5
	queue_redraw()


func _process(delta: float) -> void:
	if _collected:
		return
	_age += delta
	var player: PlayerEntity = player_ref as PlayerEntity
	if player == null or not is_instance_valid(player):
		if is_inside_tree():
			player = get_tree().get_first_node_in_group("player") as PlayerEntity
	if _age >= 0.35 and player != null and is_instance_valid(player):
		var d: float = global_position.distance_to(player.global_position)
		if d <= PICKUP_RADIUS:
			collect_now()
			return
		if d <= MAGNET_RADIUS:
			var dir: Vector2 = (player.global_position - global_position).normalized()
			global_position += dir * 92.0 * delta
	queue_redraw()


func collect_now() -> void:
	if _collected:
		return
	_collected = true
	var rarity: int = clampi(int(item_dict.get("rarity", 0)), 0, 4)
	var col: Color = _EqCat.get_rarity_color(rarity)
	var tpl: Dictionary = _EqCat.get_template(String(item_dict.get("template_id", "")))
	var item_name: String = String(tpl.get("name", "Trang Bị"))
	var added: bool = _Equip.add_to_inventory_or_salvage(item_dict)

	var vfx: Node2D = vfx_parent
	if (vfx == null or not is_instance_valid(vfx)) and is_inside_tree() and get_tree().current_scene != null:
		vfx = get_tree().current_scene.find_child("Vfx", true, false) as Node2D
	if vfx != null:
		if added:
			BoxVfx.spawn_text(vfx, global_position + Vector2(0, -14), "+%s" % item_name, col, 7)
			BoxVfx.spawn_ring(vfx, global_position, 18.0, col, 0.22)
		else:
			var val: int = _EqCat.get_salvage_value(item_dict)
			BoxVfx.spawn_text(vfx, global_position + Vector2(0, -14), "TÚI ĐẦY +%dV" % val, Color(1.0, 0.86, 0.3), 7)
	if is_inside_tree():
		var cc := get_tree().root.find_child("CombatController", true, false) as CombatController
		if cc != null and cc.sfx != null:
			cc.sfx.play("heal" if rarity >= 2 else "coin", 1.1)
	queue_free()


func _draw() -> void:
	var rarity: int = clampi(int(item_dict.get("rarity", 0)), 0, 4)
	var col: Color = _EqCat.get_rarity_color(rarity)
	var pulse: float = 0.82 + 0.18 * sin(_age * 5.2)
	var beam_h: float = (38.0 + float(rarity) * 10.0) * (0.94 + 0.06 * pulse)
	var beam_w: float = 6.0 + float(rarity) * 2.0
	var bob: float = sin(_age * 4.5) * 2.0

	# Pulsing ground halo
	draw_circle(Vector2(0, 4), (7.5 + float(rarity) * 1.4) * pulse, Color(col.r, col.g, col.b, 0.24))
	draw_arc(Vector2(0, 4), (7.5 + float(rarity) * 1.4) * pulse, 0.0, TAU, 20, Color(col.r, col.g, col.b, 0.82), 1.3)

	# Layered vertical light beam in rarity color
	draw_rect(Rect2(-beam_w * 0.5, 4.0 - beam_h, beam_w, beam_h), Color(col.r, col.g, col.b, 0.16 + float(rarity) * 0.03))
	draw_rect(Rect2(-beam_w * 0.28, 4.0 - beam_h * 0.88, beam_w * 0.56, beam_h * 0.88), Color(col.r, col.g, col.b, 0.36))
	draw_rect(Rect2(-1.0, 4.0 - beam_h * 0.78, 2.0, beam_h * 0.78), Color(1.0, 1.0, 1.0, 0.65 * pulse))

	# Procedural equipment icon
	if _icon_tex != null:
		draw_texture_rect(_icon_tex, Rect2(-7.0, -10.0 + bob, 14.0, 14.0), false)
	else:
		draw_rect(Rect2(-4.0, -6.0 + bob, 8.0, 8.0), col)
