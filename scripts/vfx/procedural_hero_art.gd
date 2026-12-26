class_name ProceduralHeroArt
extends RefCounted

static func build_portrait(hero_id: String) -> ImageTexture:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.06, 0.05, 0.11, 1.0))
	var is_sword: bool = (hero_id == "sword_master")
	var pri: Color = Color(0.95, 0.50, 0.26) if is_sword else Color(0.32, 0.86, 0.46)
	var sec: Color = Color(0.98, 0.84, 0.44) if is_sword else Color(0.76, 0.96, 0.54)
	var hair_c: Color = Color(0.16, 0.14, 0.22) if is_sword else Color(0.24, 0.18, 0.12)
	var skin: Color = Color(0.94, 0.80, 0.68)
	var out_c: Color = Color(0.05, 0.04, 0.09)

	_fill_rect(img, 3, 3, 26, 26, Color(0.10, 0.09, 0.16))
	# Shoulders & cloak
	_fill_rect(img, 6, 20, 20, 10, pri.darkened(0.3))
	_fill_rect(img, 8, 19, 16, 11, pri)
	_fill_rect(img, 12, 20, 8, 9, sec.darkened(0.2))
	# Head & hood/hair
	_fill_rect(img, 10, 7, 12, 12, out_c)
	_fill_rect(img, 11, 8, 10, 10, skin)
	if is_sword:
		_fill_rect(img, 9, 5, 14, 5, hair_c)
		_fill_rect(img, 10, 9, 12, 2, pri) # headband
		_fill_rect(img, 23, 6, 2, 16, Color(0.84, 0.90, 0.98)) # katana behind shoulder
		_fill_rect(img, 22, 17, 4, 2, sec)
	else:
		_fill_rect(img, 8, 5, 16, 6, pri.darkened(0.25)) # ranger hood
		_fill_rect(img, 9, 7, 2, 10, pri)
		_fill_rect(img, 21, 7, 2, 10, pri)
		_fill_rect(img, 23, 7, 2, 16, Color(0.58, 0.40, 0.22)) # bow stave
	# Eyes
	img.set_pixel(13, 13, Color(0.12, 0.12, 0.2) if is_sword else sec)
	img.set_pixel(17, 13, Color(0.12, 0.12, 0.2) if is_sword else sec)
	return ImageTexture.create_from_image(img)


static func build_sheet_frames(hero_id: String) -> SpriteFrames:
	var img := Image.create(352, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var is_sword: bool = (hero_id == "sword_master")
	for i in range(11):
		_paint_char_frame(img, i * 32, i, is_sword)
	var tex := ImageTexture.create_from_image(img)
	var sf := SpriteFrames.new()
	if sf.has_animation(&"default"):
		sf.remove_animation(&"default")
	var specs := {"idle": [0, 4, 6.0, true], "walk": [4, 4, 10.0, true], "attack": [8, 3, 14.0, false]}
	for aname in specs.keys():
		var sp: Array = specs[aname]
		sf.add_animation(StringName(aname))
		sf.set_animation_speed(StringName(aname), float(sp[2]))
		sf.set_animation_loop(StringName(aname), bool(sp[3]))
		for k in range(int(sp[1])):
			var atlas := AtlasTexture.new()
			atlas.atlas = tex
			atlas.region = Rect2((int(sp[0]) + k) * 32, 0, 32, 32)
			sf.add_frame(StringName(aname), atlas)
	return sf


static func _paint_char_frame(img: Image, ox: int, frame_idx: int, is_sword: bool) -> void:
	var pri: Color = Color(0.95, 0.50, 0.26) if is_sword else Color(0.32, 0.86, 0.46)
	var sec: Color = Color(0.98, 0.84, 0.44) if is_sword else Color(0.76, 0.96, 0.54)
	var skin: Color = Color(0.94, 0.80, 0.68)
	var dark: Color = Color(0.08, 0.07, 0.13)
	var bob: int = 1 if (frame_idx % 2 == 1 and frame_idx < 8) else 0
	var leg_dx: int = 1 if (frame_idx >= 4 and frame_idx < 8 and frame_idx % 2 == 0) else 0
	var is_atk: bool = (frame_idx >= 8)
	var atk_step: int = frame_idx - 8

	# Shadow
	_fill_rect(img, ox + 10, 27, 12, 2, Color(0.0, 0.0, 0.0, 0.45))
	# Legs
	_fill_rect(img, ox + 12 - leg_dx, 22, 3, 6, dark)
	_fill_rect(img, ox + 17 + leg_dx, 22, 3, 6, dark)
	# Torso & cloak
	_fill_rect(img, ox + 10, 14 + bob, 12, 9, dark)
	_fill_rect(img, ox + 11, 15 + bob, 10, 7, pri)
	_fill_rect(img, ox + 14, 15 + bob, 4, 7, sec.darkened(0.15))
	# Head
	_fill_rect(img, ox + 11, 6 + bob, 10, 8, dark)
	_fill_rect(img, ox + 12, 7 + bob, 8, 6, skin)
	if is_sword:
		_fill_rect(img, ox + 11, 5 + bob, 10, 3, Color(0.16, 0.14, 0.22))
		_fill_rect(img, ox + 11, 8 + bob, 10, 1, pri)
		# Katana blade
		if is_atk:
			var bx: int = ox + 20 + atk_step * 2
			_fill_rect(img, bx, 12, 8, 2, Color(0.92, 0.96, 1.0))
			_fill_rect(img, bx + 2, 10 - atk_step, 6, 1, sec)
		else:
			_fill_rect(img, ox + 20, 12 + bob, 2, 10, Color(0.86, 0.92, 0.98))
			_fill_rect(img, ox + 19, 17 + bob, 4, 1, sec)
	else:
		_fill_rect(img, ox + 10, 5 + bob, 12, 4, pri.darkened(0.2))
		_fill_rect(img, ox + 20, 10 + bob, 2, 12, Color(0.62, 0.42, 0.22))
		if is_atk:
			_fill_rect(img, ox + 22, 14, 7 + atk_step * 2, 1, sec)
			img.set_pixel(ox + 28 + atk_step, 13, Color.WHITE)
			img.set_pixel(ox + 28 + atk_step, 15, Color.WHITE)
	img.set_pixel(ox + 17, 10 + bob, dark if is_sword else sec)


static func _fill_rect(img: Image, rx: int, ry: int, rw: int, rh: int, col: Color) -> void:
	for y in range(maxi(0, ry), mini(img.get_height(), ry + rh)):
		for x in range(maxi(0, rx), mini(img.get_width(), rx + rw)):
			img.set_pixel(x, y, col)
