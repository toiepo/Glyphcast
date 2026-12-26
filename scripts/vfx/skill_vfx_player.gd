class_name SkillVfxPlayer
extends Node2D

# Two-buffer inspired pixelfx SpriteFrames player with caching and additive light blend.
const VFX_DIR: String = "res://assets/vfx/pixelfx/"

static var _cache: Dictionary = {}  # sheet_id -> { "frames": SpriteFrames, "pivot_offset": Vector2, "duration": float }

var _sprite: AnimatedSprite2D = null
var _life_timer: float = 0.0
var _max_life: float = 1.2


static func spawn(
	parent: Node2D,
	sheet_id: String,
	world_pos: Vector2,
	tint: Color = Color.WHITE,
	scale_factor: float = 0.55,
	rot_rad: float = 0.0,
	additive: bool = true,
	speed_scale: float = 1.35,
	z_layer: int = 12
) -> SkillVfxPlayer:
	if parent == null or sheet_id.is_empty():
		return null
	var entry: Dictionary = _get_or_load_sheet(sheet_id)
	if entry.is_empty():
		return null

	var node := SkillVfxPlayer.new()
	node.global_position = world_pos
	node.rotation = rot_rad
	node.scale = Vector2(scale_factor, scale_factor)
	node.z_index = z_layer

	var spr := AnimatedSprite2D.new()
	spr.sprite_frames = entry["frames"] as SpriteFrames
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.modulate = tint
	spr.speed_scale = speed_scale
	spr.position = entry["pivot_offset"] as Vector2
	if additive:
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		spr.material = mat
	node._sprite = spr
	node._max_life = maxf(0.22, float(entry["duration"]) / maxf(0.2, speed_scale) + 0.06)
	node.add_child(spr)
	parent.add_child(node)
	spr.play(&"fx")
	spr.animation_finished.connect(node.queue_free)
	return node


static func spawn_timed(
	parent: Node2D,
	sheet_id: String,
	world_pos: Vector2,
	tint: Color,
	scale_factor: float,
	target_duration_sec: float,
	rot_rad: float = 0.0,
	additive: bool = true,
	z_layer: int = 12
) -> SkillVfxPlayer:
	if parent == null or sheet_id.is_empty():
		return null
	var entry: Dictionary = _get_or_load_sheet(sheet_id)
	if entry.is_empty():
		return null
	var raw_dur: float = maxf(0.15, float(entry.get("duration", 0.5)))
	var spd: float = clampf(raw_dur / maxf(0.16, target_duration_sec), 0.75, 10.0)
	return spawn(parent, sheet_id, world_pos, tint, scale_factor, rot_rad, additive, spd, z_layer)


static func spawn_cast_anticipation(
	parent: Node2D,
	world_pos: Vector2,
	accent_color: Color,
	windup_sec: float,
	scale_factor: float = 0.34
) -> void:
	if parent == null or parent.get_child_count() > 28:
		return
	var dur: float = clampf(windup_sec, 0.10, 0.35)
	BoxVfx.spawn_ring(parent, world_pos, 16.0 * (scale_factor / 0.34), accent_color.lightened(0.2), dur)
	spawn_timed(parent, "arcane__mana-burst", world_pos, accent_color.lightened(0.15), scale_factor, dur + 0.12, 0.0, true, 11)


func _process(delta: float) -> void:
	_life_timer += delta
	if _life_timer >= _max_life:
		queue_free()


static func _get_or_load_sheet(sheet_id: String) -> Dictionary:
	if _cache.has(sheet_id):
		return _cache[sheet_id] as Dictionary

	var png_path: String = VFX_DIR + sheet_id + ".png"
	var json_path: String = VFX_DIR + sheet_id + ".json"
	if not ResourceLoader.exists(png_path) or not FileAccess.file_exists(json_path):
		_cache[sheet_id] = {}
		return {}

	var tex := load(png_path) as Texture2D
	if tex == null:
		_cache[sheet_id] = {}
		return {}

	var raw_json: String = FileAccess.get_file_as_string(json_path)
	var parsed: Variant = JSON.parse_string(raw_json)
	if typeof(parsed) != TYPE_DICTIONARY:
		_cache[sheet_id] = {}
		return {}

	var meta: Dictionary = (parsed as Dictionary).get("meta", {})
	var px_meta: Dictionary = meta.get("pixelfx", {})
	var frame_count: int = maxi(1, int(px_meta.get("frames", 1)))
	var cols: int = maxi(1, int(px_meta.get("columns", frame_count)))
	var fps: float = maxf(1.0, float(px_meta.get("fps", 18.0)))

	var fsize_v: Variant = px_meta.get("frameSize", [64, 64])
	var fw: int = 64
	var fh: int = 64
	if typeof(fsize_v) == TYPE_ARRAY and (fsize_v as Array).size() >= 2:
		fw = int(fsize_v[0])
		fh = int(fsize_v[1])
	else:
		fw = maxi(1, int(tex.get_width() / cols))
		var rows_est: int = maxi(1, int(ceil(float(frame_count) / float(cols))))
		fh = maxi(1, int(tex.get_height() / rows_est))

	var pivot_v: Variant = px_meta.get("pivot", [fw * 0.5, fh * 0.5])
	var pv_x: float = fw * 0.5
	var pv_y: float = fh * 0.5
	if typeof(pivot_v) == TYPE_ARRAY and (pivot_v as Array).size() >= 2:
		pv_x = float(pivot_v[0])
		pv_y = float(pivot_v[1])

	var sf := SpriteFrames.new()
	if sf.has_animation(&"default"):
		sf.remove_animation(&"default")
	sf.add_animation(&"fx")
	sf.set_animation_loop(&"fx", false)

	var raw_duration: float = float(frame_count) / fps
	var target_frames: int = mini(frame_count, 36)
	var play_fps: float = maxf(6.0, float(target_frames) / maxf(0.15, raw_duration))
	sf.set_animation_speed(&"fx", play_fps)

	var added: int = 0
	for k in range(target_frames):
		var src_idx: int = int(floor(float(k) * float(frame_count) / float(target_frames)))
		var col: int = src_idx % cols
		var row: int = src_idx / cols
		var rx: int = col * fw
		var ry: int = row * fh
		if rx + fw > tex.get_width() or ry + fh > tex.get_height():
			break
		var atlas := AtlasTexture.new()
		atlas.atlas = tex
		atlas.region = Rect2(rx, ry, fw, fh)
		sf.add_frame(&"fx", atlas)
		added += 1

	var entry := {
		"frames": sf,
		"pivot_offset": Vector2(fw * 0.5 - pv_x, fh * 0.5 - pv_y),
		"duration": float(maxi(1, added)) / play_fps,
	}
	_cache[sheet_id] = entry
	return entry
