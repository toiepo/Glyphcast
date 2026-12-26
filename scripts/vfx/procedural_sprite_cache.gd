class_name ProceduralSpriteCache
extends RefCounted

const _HeroArt := preload("res://scripts/vfx/procedural_hero_art.gd")
const _EqCat := preload("res://scripts/data/equipment_catalog.gd")

static var _portraits: Dictionary = {}
static var _hero_frames: Dictionary = {}
static var _skill_icons: Dictionary = {}
static var _equip_icons: Dictionary = {}


static func get_portrait(hero_id: String) -> Texture2D:
	if _portraits.has(hero_id):
		return _portraits[hero_id] as Texture2D
	var path: String = "res://assets/portraits/portrait_%s.png" % hero_id
	var tex: Texture2D = load(path) as Texture2D if ResourceLoader.exists(path) else _HeroArt.build_portrait(hero_id)
	_portraits[hero_id] = tex
	return tex


static func get_hero_frames(hero_id: String) -> SpriteFrames:
	if _hero_frames.has(hero_id):
		return _hero_frames[hero_id] as SpriteFrames
	var chibi_path: String = "res://assets/sprites/chibi/hero_%s_sheet.png" % hero_id
	var legacy_path: String = "res://assets/sprites/sheets/hero_%s_sheet.png" % hero_id
	var sf: SpriteFrames = null
	if ResourceLoader.exists(chibi_path):
		sf = SpriteSheetBuilder.build_grid_frames(
			chibi_path, 128, 128,
			{
				"idle": [0, 0, 4, 6.0, true],
				"walk": [1, 0, 4, 10.0, true],
				"attack": [2, 0, 4, 14.0, false],
				"cast": [3, 0, 4, 12.0, false],
			}
		)
	elif ResourceLoader.exists(legacy_path):
		sf = SpriteSheetBuilder.build_frames(legacy_path, 32, 32, {"idle": [0, 4, 6.0, true], "walk": [4, 4, 10.0, true], "attack": [8, 3, 14.0, false]})
	else:
		sf = _HeroArt.build_sheet_frames(hero_id)
	_hero_frames[hero_id] = sf
	return sf


static func get_skill_icon(skill_id: String, accent: Color = Color.CYAN) -> Texture2D:
	if _skill_icons.has(skill_id):
		return _skill_icons[skill_id] as Texture2D
	var path: String = "res://assets/sprites/skill_%s.png" % skill_id
	var tex: Texture2D = load(path) as Texture2D if ResourceLoader.exists(path) else _paint_skill_icon(skill_id, accent)
	_skill_icons[skill_id] = tex
	return tex


static func get_equip_icon(slot_key: String, hero_class: String, rarity: int) -> Texture2D:
	var key := "%s_%s_%d" % [slot_key, hero_class, rarity]
	if _equip_icons.has(key):
		return _equip_icons[key] as Texture2D
	var col: Color = _EqCat.get_rarity_color(rarity)
	var path: String = "res://assets/sprites/equip_%s_%s.png" % [hero_class, slot_key]
	if ResourceLoader.exists(path):
		var src_tex := load(path) as Texture2D
		if src_tex != null:
			var src := src_tex.get_image()
			if src != null and not src.is_empty():
				var img := src.duplicate() as Image
				if img.is_compressed():
					img.decompress()
				if img.get_format() != Image.FORMAT_RGBA8:
					img.convert(Image.FORMAT_RGBA8)
				_draw_equip_bevel(img, col)
				var hd_tex := ImageTexture.create_from_image(img)
				_equip_icons[key] = hd_tex
				return hd_tex
	var img := Image.create(20, 20, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.06, 0.05, 0.10, 1.0))
	_draw_border(img, col)
	if slot_key == "weapon":
		if hero_class == "mage":
			_line(img, 5, 14, 14, 5, Color(0.68, 0.48, 0.28))
			_rect(img, 12, 3, 4, 4, col)
		elif hero_class == "ranger":
			_line(img, 6, 4, 14, 10, Color(0.65, 0.44, 0.24))
			_line(img, 14, 10, 6, 16, Color(0.65, 0.44, 0.24))
			_line(img, 6, 4, 6, 16, Color(0.85, 0.9, 0.95))
			_line(img, 5, 10, 15, 10, col)
		else:
			_line(img, 5, 14, 15, 4, col.lightened(0.25))
			_line(img, 6, 15, 14, 5, Color.WHITE)
			_rect(img, 5, 12, 4, 2, Color(0.88, 0.72, 0.3))
	elif slot_key == "armor":
		_rect(img, 5, 5, 10, 10, col.darkened(0.25))
		_rect(img, 6, 6, 8, 8, col)
		_rect(img, 8, 5, 4, 3, Color(0.06, 0.05, 0.10))
	else:
		_ring(img, 10, 10, 4, col)
		_rect(img, 9, 5, 2, 2, Color.WHITE)
	var tex := ImageTexture.create_from_image(img)
	_equip_icons[key] = tex
	return tex


static func _paint_skill_icon(skill_id: String, accent: Color) -> ImageTexture:
	var img := Image.create(24, 24, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.06, 0.05, 0.11, 1.0))
	_ring(img, 12, 12, 10, accent.darkened(0.35))
	var hi: Color = accent.lightened(0.35)
	if skill_id.contains("slash") or skill_id.contains("cleave") or skill_id.contains("parry") or skill_id.contains("iaido") or skill_id.contains("whirlwind"):
		_line(img, 5, 17, 18, 5, Color.WHITE)
		_line(img, 6, 18, 19, 6, accent)
		if skill_id.contains("whirlwind") or skill_id.contains("nine"):
			_ring(img, 12, 12, 6, hi)
	elif skill_id.contains("arrow") or skill_id.contains("skyfall") or skill_id.contains("thorn") or skill_id.contains("wind"):
		_line(img, 5, 16, 18, 6, hi)
		_line(img, 14, 6, 18, 6, Color.WHITE)
		_line(img, 18, 6, 18, 10, Color.WHITE)
	else:
		_ring(img, 12, 12, 6, accent)
		_line(img, 12, 4, 12, 19, hi)
		_line(img, 4, 12, 19, 12, hi)
	return ImageTexture.create_from_image(img)


static func _draw_equip_bevel(img: Image, col: Color) -> void:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var hi: Color = col.lightened(0.42)
	for x in range(w):
		for d in [0, 1, h - 2, h - 1]:
			img.set_pixel(x, d, col)
	for y in range(h):
		for d in [0, 1, w - 2, w - 1]:
			img.set_pixel(d, y, col)
	for x in range(2, w - 2):
		img.set_pixel(x, 2, hi); img.set_pixel(x, h - 3, hi)
	for y in range(2, h - 2):
		img.set_pixel(2, y, hi); img.set_pixel(w - 3, y, hi)
	for rv in [Vector2i(1, 1), Vector2i(w - 3, 1), Vector2i(1, h - 3), Vector2i(w - 3, h - 3)]:
		_rect(img, rv.x, rv.y, 2, 2, hi)


static func _draw_border(img: Image, col: Color) -> void:
	var w: int = img.get_width()
	var h: int = img.get_height()
	for x in range(w):
		img.set_pixel(x, 0, col); img.set_pixel(x, h - 1, col)
	for y in range(h):
		img.set_pixel(0, y, col); img.set_pixel(w - 1, y, col)


static func _rect(img: Image, rx: int, ry: int, rw: int, rh: int, col: Color) -> void:
	for y in range(maxi(0, ry), mini(img.get_height(), ry + rh)):
		for x in range(maxi(0, rx), mini(img.get_width(), rx + rw)):
			img.set_pixel(x, y, col)


static func _line(img: Image, x0: int, y0: int, x1: int, y1: int, col: Color) -> void:
	var steps: int = maxi(1, maxi(absi(x1 - x0), absi(y1 - y0)))
	for i in range(steps + 1):
		var t: float = float(i) / float(steps)
		var px: int = clampi(int(round(lerpf(float(x0), float(x1), t))), 0, img.get_width() - 1)
		var py: int = clampi(int(round(lerpf(float(y0), float(y1), t))), 0, img.get_height() - 1)
		img.set_pixel(px, py, col)


static func _ring(img: Image, cx: int, cy: int, rad: int, col: Color) -> void:
	for a in range(36):
		var ang: float = float(a) * TAU / 36.0
		var px: int = clampi(cx + int(round(cos(ang) * float(rad))), 0, img.get_width() - 1)
		var py: int = clampi(cy + int(round(sin(ang) * float(rad))), 0, img.get_height() - 1)
		img.set_pixel(px, py, col)
