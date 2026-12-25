extends Node

const OUT_DIR := "res://build/review_snapshots"


func _ready() -> void:
	var abs_dir: String = ProjectSettings.globalize_path(OUT_DIR)
	DirAccess.make_dir_recursive_absolute(abs_dir)

	var menu_scene := load("res://scenes/main/main_menu.tscn") as PackedScene
	if menu_scene == null:
		push_error("Cannot load main_menu.tscn")
		get_tree().quit(1)
		return

	var menu: Node = menu_scene.instantiate()
	add_child(menu)
	await _wait_frames(10)
	await _save_shot(abs_dir.path_join("01_hall.png"))

	var modals: Variant = menu.get("hall_modals")
	if modals == null:
		push_error("main_menu.hall_modals is null")
		get_tree().quit(1)
		return

	modals.call("open_heroes")
	await _wait_frames(5)
	await _save_shot(abs_dir.path_join("02_modal_heroes.png"))

	modals.call("open_shop")
	await _wait_frames(5)
	await _save_shot(abs_dir.path_join("03_modal_shop.png"))

	modals.call("open_gate")
	await _wait_frames(5)
	await _save_shot(abs_dir.path_join("04_modal_gate.png"))

	menu.queue_free()
	await _wait_frames(2)

	GameState.selected_stage_idx = 1
	GameState.start_in_endless = false
	var combat_scene := load("res://scenes/main/combat_scene.tscn") as PackedScene
	if combat_scene == null:
		push_error("Cannot load combat_scene.tscn")
		get_tree().quit(1)
		return

	var combat: Node = combat_scene.instantiate()
	add_child(combat)
	await _wait_frames(35)
	for n in combat.find_children("*", "", true, false):
		var sc: Script = n.get_script()
		if sc != null and String(sc.resource_path).ends_with("story_banner.gd"):
			n.visible = false
	await _wait_frames(2)
	await _save_shot(abs_dir.path_join("05_combat.png"))

	print("CAPTURE_DONE: 5 snapshots saved")
	get_tree().quit(0)


func _wait_frames(count: int) -> void:
	for i in range(count):
		await get_tree().process_frame


func _save_shot(abs_path: String) -> void:
	await RenderingServer.frame_post_draw
	var tex: ViewportTexture = get_viewport().get_texture()
	if tex == null:
		push_error("Viewport texture is null for %s" % abs_path)
		return
	var img: Image = tex.get_image()
	if img == null or img.is_empty():
		push_error("Captured image is empty for %s" % abs_path)
		return
	var err: Error = img.save_png(abs_path)
	if err != OK:
		push_error("save_png failed (%d) for %s" % [err, abs_path])
	else:
		print("SAVED: %s (%dx%d)" % [abs_path, img.get_width(), img.get_height()])
