class_name SpriteSheetBuilder
extends RefCounted

# Builds and caches SpriteFrames from 1D strip or 2D grid PNG sprite sheets.
# Safely merges missing animations when the same sheet is requested with different subsets.
static var _cache: Dictionary = {}


static func build_frames(tex_path: String, fw: int, fh: int, anims: Dictionary) -> SpriteFrames:
	var grid_anims: Dictionary = {}
	for anim_name in anims.keys():
		var spec: Array = anims[anim_name]
		grid_anims[anim_name] = [0, int(spec[0]), int(spec[1]), float(spec[2]), bool(spec[3])]
	return build_grid_frames(tex_path, fw, fh, grid_anims)


static func build_grid_frames(tex_path: String, fw: int, fh: int, anims: Dictionary) -> SpriteFrames:
	if not ResourceLoader.exists(tex_path):
		return null
	var tex := load(tex_path) as Texture2D
	if tex == null:
		return null

	var sf: SpriteFrames = null
	if _cache.has(tex_path):
		sf = _cache[tex_path] as SpriteFrames
	else:
		sf = SpriteFrames.new()
		if sf.has_animation(&"default"):
			sf.remove_animation(&"default")
		_cache[tex_path] = sf

	for anim_name in anims.keys():
		var an := StringName(anim_name)
		if sf.has_animation(an):
			continue
		var spec: Array = anims[anim_name]
		var row_idx: int = int(spec[0]) if spec.size() >= 5 else 0
		var start_col: int = int(spec[1]) if spec.size() >= 5 else int(spec[0])
		var count: int = int(spec[2]) if spec.size() >= 5 else int(spec[1])
		var fps: float = float(spec[3]) if spec.size() >= 5 else float(spec[2])
		var loop_flag: bool = bool(spec[4]) if spec.size() >= 5 else bool(spec[3])

		sf.add_animation(an)
		sf.set_animation_speed(an, fps)
		sf.set_animation_loop(an, loop_flag)

		var ry: int = row_idx * fh
		if ry + fh > tex.get_height():
			continue
		for i in range(count):
			var rx: int = (start_col + i) * fw
			if rx + fw > tex.get_width():
				break
			var atlas := AtlasTexture.new()
			atlas.atlas = tex
			atlas.region = Rect2(rx, ry, fw, fh)
			sf.add_frame(an, atlas)

	return sf
