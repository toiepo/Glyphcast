class_name SpriteSheetBuilder
extends RefCounted

# Builds and caches SpriteFrames from horizontal strip PNG sprite sheets.
# Safely merges missing animations when the same sheet is requested with different subsets.
static var _cache: Dictionary = {}


static func build_frames(tex_path: String, fw: int, fh: int, anims: Dictionary) -> SpriteFrames:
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
		var start_idx: int = int(spec[0])
		var count: int = int(spec[1])
		var fps: float = float(spec[2])
		var loop_flag: bool = bool(spec[3])

		sf.add_animation(an)
		sf.set_animation_speed(an, fps)
		sf.set_animation_loop(an, loop_flag)

		for i in range(count):
			var rx: int = (start_idx + i) * fw
			if rx + fw > tex.get_width():
				break
			var atlas := AtlasTexture.new()
			atlas.atlas = tex
			atlas.region = Rect2(rx, 0, fw, fh)
			sf.add_frame(an, atlas)

	return sf
