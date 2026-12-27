class_name CombatUIHelper
extends RefCounted

const _Prog := preload("res://scripts/data/progression_service.gd")


static func build_boss_intro(story_layer: CanvasLayer, on_closed: Callable) -> BossIntroPopup:
	var bi := BossIntroPopup.new()
	bi.process_mode = Node.PROCESS_MODE_ALWAYS
	story_layer.add_child(bi)
	bi.intro_closed.connect(on_closed)
	return bi


static func build_pause_panel(cc: CombatController) -> Dictionary:
	var panel := PanelContainer.new()
	PixelUiTheme.apply_to_tree(panel)
	panel.add_theme_stylebox_override("panel", PixelUiTheme.make_panel_box("gold"))
	panel.process_mode = Node.PROCESS_MODE_ALWAYS
	panel.visible = false; panel.position = Vector2(150, 56); panel.size = Vector2(180, 158)
	if cc.result_panel != null:
		PixelUiTheme.apply_to_tree(cc.result_panel)
		cc.result_panel.add_theme_stylebox_override("panel", PixelUiTheme.make_panel_box("gold"))
		if cc.result_label != null:
			cc.result_label.add_theme_constant_override("outline_size", 2)
			cc.result_label.add_theme_color_override("font_color", Color(1.0, 0.96, 0.88))
		if cc.endless_btn != null:
			cc.endless_btn.custom_minimum_size = Vector2(0, 24)
			PixelUiTheme.style_button(cc.endless_btn, "gold")
		var retry_btn := cc.result_panel.get_node_or_null("VBox/RetryBtn") as Button
		if retry_btn != null:
			retry_btn.custom_minimum_size = Vector2(0, 24)
			PixelUiTheme.style_button(retry_btn, "teal")
	var vbox := VBoxContainer.new(); vbox.add_theme_constant_override("separation", 5); panel.add_child(vbox)
	var lbl := Label.new(); lbl.text = "TẠM DỪNG"; lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 11); lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.34))
	lbl.add_theme_constant_override("outline_size", 2); vbox.add_child(lbl)
	for spec in [["TIẾP TỤC", cc.toggle_pause, "green"], ["CHƠI LẠI", func(): cc.start_fresh_run(GameState.start_in_endless), "teal"]]:
		var b := Button.new(); b.text = spec[0]; b.custom_minimum_size = Vector2(0, 23)
		b.add_theme_font_size_override("font_size", 8); PixelUiTheme.style_button(b, String(spec[2]))
		b.pressed.connect(spec[1]); vbox.add_child(b)
	var mute_btn := Button.new(); mute_btn.custom_minimum_size = Vector2(0, 23)
	mute_btn.add_theme_font_size_override("font_size", 8); PixelUiTheme.style_button(mute_btn, "normal")
	mute_btn.pressed.connect(func():
		GameState.toggle_sfx_muted(); if cc.bgm != null: cc.bgm.sync_mute(); refresh_pause_mute(mute_btn)
	)
	vbox.add_child(mute_btn)
	var home_btn := Button.new(); home_btn.text = "VỀ SẢNH CHÍNH"; home_btn.custom_minimum_size = Vector2(0, 23)
	home_btn.add_theme_font_size_override("font_size", 8); PixelUiTheme.style_button(home_btn, "crimson")
	home_btn.pressed.connect(cc.go_home); vbox.add_child(home_btn)
	cc.modal_layer.add_child(panel); refresh_pause_mute(mute_btn)
	return {"panel": panel, "mute_btn": mute_btn}


static func refresh_pause_mute(mute_btn: Button) -> void:
	if mute_btn != null: mute_btn.text = "ÂM THANH: TẮT" if GameState.is_sfx_muted() else "ÂM THANH: BẬT"


static func apply_stage_layout(cc: CombatController, stage_idx: int, is_endless: bool, wave: int) -> void:
	if not ResourceLoader.exists("res://scripts/data/map_layout_library.gd"): return
	var lib := load("res://scripts/data/map_layout_library.gd") as Script
	if lib == null: return
	var layout: Dictionary = lib.call("get_layout_for_stage", stage_idx, is_endless, wave)
	if cc.arena_obstacles != null and cc.arena_obstacles.has_method("setup_layout"):
		cc.arena_obstacles.call("setup_layout", layout, cc.arena_renderer.arena_bounds)
	if cc.arena_renderer != null and cc.arena_renderer.has_method("set_layout"):
		cc.arena_renderer.call("set_layout", layout)


static func clear_arena_nodes(cc: CombatController) -> void:
	for root_n in [cc.projectiles_root, cc.pickups_root, cc.vfx_root]:
		if root_n != null:
			for child in root_n.get_children():
				child.queue_free()
	var tree := cc.get_tree()
	if tree != null:
		for grp in ["loot_drops", "pickups"]:
			for n in tree.get_nodes_in_group(grp):
				if is_instance_valid(n):
					n.queue_free()


static func finish_victory(cc: CombatController, stage_idx: int, gold_reward: int) -> void:
	var greed: float = _Prog.get_greed_mult()
	var adj_gold: int = int(round(float(gold_reward) * greed))
	GameState.record_stage_clear(stage_idx, adj_gold)
	_Prog.add_player_xp(int(round(60.0 * float(stage_idx) * greed)))
	_Prog.add_hero_xp(GameState.get_selected_hero().id, int(round(45.0 * float(stage_idx) * greed)))
	var line: Dictionary = StoryData.get_victory_line(stage_idx, GameState.get_selected_hero().id)
	cc.story_banner.show_line(line["speaker"], line["text"], line["color"], false)
	cc.result_label.text = "THÔNG TẦNG %d!\n+%d Vàng (Tổng: %d)" % [stage_idx, adj_gold, GameState.gold]
	cc.endless_btn.visible = (stage_idx >= 10); cc.result_panel.visible = true


static func handle_boss_hp(cc: CombatController, boss_name: String, hp: float, vis: bool, shown_map: Dictionary) -> void:
	if not vis or hp <= 0.0 or cc.boss_intro == null or shown_map.has(boss_name): return
	var bkey := ""; var sub := ""; var quote := ""; var acc := Color(1.0, 0.35, 0.42)
	var hid: StringName = GameState.get_selected_hero().id
	if boss_name.contains("Tôn Giả") or boss_name.contains("Sword Saint"):
		bkey = "sword_saint"; sub = "Chương II • Huyền Tịch — Boss"; acc = Color(0.133, 0.827, 0.933)
		quote = "\"Mười năm thủ kiếm, đổi lại một chữ phản đồ...\""
	elif boss_name.contains("Yêu Hồ") or boss_name.contains("Bone Fox"):
		bkey = "bone_fox"; sub = "Chương I • Bỉ Ngạn Lâm — Boss"; acc = Color(0.545, 0.361, 0.965)
		quote = "\"Đừng chạm vào mộ của người...\""
	elif boss_name.contains("Tế Tự") or boss_name.contains("Tomb Priest"):
		bkey = "tomb_priest"; sub = "Chương III • Cổ Ấn Mộ — Boss"; acc = Color(0.961, 0.620, 0.043)
		quote = "\"Ngươi mở phong ấn, tức là hủy cả cõi này!\""
	elif boss_name.contains("Xích Lôi") or boss_name.contains("Crimson Thunder"):
		bkey = "crimson_thunder"; sub = "Chương IV • Huyết Nguyệt Đỉnh — Boss"; acc = Color(0.937, 0.267, 0.267)
		quote = "\"Thiên đạo không dung, ta tự lập đạo!\""
	elif boss_name.contains("Warden"):
		bkey = "iron_warden"; sub = "Cai Ngục Sắt — Boss Tầng 5"; acc = Color(0.95, 0.34, 0.4)
		quote = "\"Con trai... Lớp giáp này không còn biết đến tình phụ tử!\"" if hid == &"iron_paladin" else "\"Ta khóa linh hồn nơi đây để không ai đánh thức tầng đáy!\""
	elif boss_name.contains("Malakor") or boss_name.contains("Archlich"):
		bkey = "archlich"; sub = "Chúa Tể Ấn Cổ — Boss Tầng 10"; acc = Color(0.76, 0.44, 1.0)
		quote = "\"Linh hồn Cổng Bắc đang nuôi ta đấy!\"" if hid == &"frost_stalker" else ("\"Cha ngươi đã chọn sai phe rồi!\"" if hid == &"iron_paladin" else "\"Học trò của ta... ngươi vẫn chưa hiểu sao?\"")
	if bkey.is_empty(): return
	shown_map[boss_name] = true
	if cc.sfx != null: cc.sfx.play("boss_warn", 1.0)
	if cc.bgm != null: cc.bgm.play_track("boss")
	if cc.state == CombatController.State.NORMAL:
		cc.state = CombatController.State.STORY; cc.get_tree().paused = true
		cc.joystick.enabled = false; cc.joystick.force_release(); cc.skill_bar.input_enabled = false; cc.skill_bar.force_release_attack()
	cc.boss_intro.show_boss(bkey, boss_name.to_upper(), sub, quote, acc)
