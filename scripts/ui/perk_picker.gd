class_name PerkPicker
extends Control

var _pool: Array[PerkData] = []
var _buttons: Array[Button] = []
var _current_choices: Array[PerkData] = []


func _ready() -> void:
	PixelUiTheme.apply_to_tree(self)
	visible = false
	_init_pool()
	_build_ui()


func _init_pool() -> void:
	_pool = [
		# 6 Common
		PerkData.make(&"rapid", "Cung Bật Nhanh", PerkData.Rarity.COMMON, "+25% tốc độ đánh thường", &"auto_rate_mult", 0.25),
		PerkData.make(&"sharp", "Đạn Sắc Bén", PerkData.Rarity.COMMON, "+25% sát thương đánh thường", &"auto_dmg_mult", 0.25),
		PerkData.make(&"spring", "Suối Mana", PerkData.Rarity.COMMON, "+2.0 Mana/s hồi nền", &"mana_regen_bonus", 2.0),
		PerkData.make(&"mana_hit", "Chạm Hồi Lực", PerkData.Rarity.COMMON, "+1.5 Mana mỗi đòn trúng", &"mana_on_hit_bonus", 1.5),
		PerkData.make(&"wind", "Bước Gió", PerkData.Rarity.COMMON, "+18% tốc độ di chuyển", &"move_speed_mult", 0.18),
		PerkData.make(&"arcane_raw", "Ấn Lực Sơ Khai", PerkData.Rarity.COMMON, "+18% sát thương mọi chiêu", &"skill_dmg_mult", 0.18),
		# 6 Rare
		PerkData.make(&"double_shot", "Tia Đôi", PerkData.Rarity.RARE, "+28% cơ hội bắn 2 tia", &"double_shot_chance", 0.28),
		PerkData.make(&"cinder_big", "Lửa Tràn Bờ", PerkData.Rarity.RARE, "Cầu Lửa +25% bán kính nổ", &"cinder_radius_mult", 0.25),
		PerkData.make(&"frost_big", "Mùa Đông Dài", PerkData.Rarity.RARE, "Sóng Băng +22% bán kính", &"frost_radius_mult", 0.22),
		PerkData.make(&"parry_heal", "Phản Kích Trị Liệu", PerkData.Rarity.RARE, "Parry thành công hồi 12% HP", &"parry_heal_pct", 0.12),
		PerkData.make(&"arcane_surge", "Ấn Chú Mãnh Liệt", PerkData.Rarity.RARE, "+28% sát thương mọi chiêu", &"skill_dmg_mult", 0.28),
		PerkData.make(&"mana_flow", "Dòng Chảy Mana", PerkData.Rarity.RARE, "+3.0 Mana/s hồi nền", &"mana_regen_bonus", 3.0),
		# 6 Epic / Synergy
		PerkData.make(&"shatter_plus", "Vỡ Băng Cường Hóa", PerkData.Rarity.EPIC, "SHATTER +60% sát thương nổ", &"shatter_mult", 0.6),
		PerkData.make(&"overcharge_free", "Hỏa Khiên Liên Hoàn", PerkData.Rarity.EPIC, "OVERCHARGE miễn Mana Cầu Lửa", &"overcharge_free_mana", 1.0),
		PerkData.make(&"siphon_kill", "Hút Hồn Ấn Chú", PerkData.Rarity.EPIC, "Hạ quái bằng chiêu hồi +4 HP", &"siphon_on_kill", 4.0),
		PerkData.make(&"twin_storm", "Song Xạ Thần Tốc", PerkData.Rarity.EPIC, "+40% cơ hội bắn 2 tia", &"double_shot_chance", 0.4),
		PerkData.make(&"elder_power", "Thánh Ấn Cổ Đại", PerkData.Rarity.EPIC, "+40% sát thương mọi chiêu", &"skill_dmg_mult", 0.4),
		PerkData.make(&"wind_blade", "Thân Pháp Vô Ảnh", PerkData.Rarity.EPIC, "+30% tốc độ di chuyển", &"move_speed_mult", 0.3),
	]


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.03, 0.06, 0.82)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var vbox := VBoxContainer.new()
	vbox.position = Vector2(36, 56)
	vbox.size = Vector2(408, 160)
	vbox.add_theme_constant_override("separation", 8)
	add_child(vbox)

	var title := Label.new()
	title.text = "LỜI THỀ BIA ĐÁ — CHỌN 1"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 11)
	title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.34))
	title.add_theme_constant_override("outline_size", 2)
	vbox.add_child(title)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(row)

	for i in range(3):
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(128, 104)
		btn.add_theme_font_size_override("font_size", 8)
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.pressed.connect(_on_choice_pressed.bind(i))
		row.add_child(btn)
		_buttons.append(btn)


func open_random_choices() -> void:
	var shuffled := _pool.duplicate()
	shuffled.shuffle()
	_current_choices.clear()
	for i in range(3):
		var p: PerkData = shuffled[i]
		_current_choices.append(p)
		_buttons[i].text = "[%s]\n\n%s" % [p.title, p.effect_text]
		match p.rarity:
			PerkData.Rarity.EPIC:
				PixelUiTheme.style_framed_button(_buttons[i], Color(1.0, 0.78, 0.28), Color(0.16, 0.11, 0.08, 0.96), 2)
			PerkData.Rarity.RARE:
				PixelUiTheme.style_framed_button(_buttons[i], Color(0.45, 0.88, 1.0), Color(0.08, 0.13, 0.20, 0.96), 2)
			_:
				PixelUiTheme.style_framed_button(_buttons[i], Color(0.68, 0.72, 0.86), Color(0.09, 0.09, 0.15, 0.96), 1)
	visible = true


func _on_choice_pressed(idx: int) -> void:
	if idx < _current_choices.size():
		EventBus.perk_selected.emit(_current_choices[idx])
