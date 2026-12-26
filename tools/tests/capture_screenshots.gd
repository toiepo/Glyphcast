extends Node

const OUT_DIR := "res://build/review_snapshots"
const _Equip := preload("res://scripts/data/equipment_service.gd")

var _save_backup_exists: bool = false
var _save_backup_raw: String = ""


func _ready() -> void:
	var abs_dir: String = ProjectSettings.globalize_path(OUT_DIR)
	DirAccess.make_dir_recursive_absolute(abs_dir)
	_backup_save()
	_seed_demo_state()

	var menu_scene := load("res://scenes/main/main_menu.tscn") as PackedScene
	if menu_scene == null:
		push_error("Cannot load main_menu.tscn")
		_restore_save()
		get_tree().quit(1)
		return

	var menu: Node = menu_scene.instantiate()
	add_child(menu)
	await _wait_frames(10)
	await _save_shot(abs_dir.path_join("01_hall.png"))

	var modals: Variant = menu.get("hall_modals")
	if modals == null:
		push_error("main_menu.hall_modals is null")
		_restore_save()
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

	modals.call("open_quests")
	await _wait_frames(5)
	await _save_shot(abs_dir.path_join("06_modal_quests.png"))

	modals.call("open_inventory")
	await _wait_frames(5)
	await _save_shot(abs_dir.path_join("07_modal_inventory.png"))

	menu.queue_free()
	await _wait_frames(2)

	GameState.selected_stage_idx = 1
	GameState.start_in_endless = false
	var combat_scene := load("res://scenes/main/combat_scene.tscn") as PackedScene
	if combat_scene == null:
		push_error("Cannot load combat_scene.tscn")
		_restore_save()
		get_tree().quit(1)
		return

	var combat: Node = combat_scene.instantiate()
	add_child(combat)
	await _wait_frames(4)
	var cc := combat.get_node_or_null("CombatController") as CombatController
	if cc != null and cc.story_banner != null:
		cc.story_banner.close_now()
	await _wait_frames(45)
	await _save_shot(abs_dir.path_join("05_combat.png"))

	if cc != null and cc.perk_picker != null:
		cc.perk_picker.open_random_choices()
		await _wait_frames(4)
		await _save_shot(abs_dir.path_join("08_perk_picker.png"))
		cc.perk_picker.visible = false

	if cc != null and cc.boss_intro != null:
		cc.boss_intro.show_boss("iron_warden", "IRON WARDEN", "Cai Ngục Sắt — Boss Tầng 5", "\"Ta khóa linh hồn nơi đây để không ai đánh thức tầng đáy!\"", Color(0.95, 0.34, 0.4))
		await _wait_frames(15)
		await _save_shot(abs_dir.path_join("09_boss_intro.png"))
		cc.boss_intro.close_now()

	_restore_save()
	print("CAPTURE_DONE: 9 snapshots saved")
	get_tree().quit(0)


func _seed_demo_state() -> void:
	SaveManager.load_save()
	SaveManager.data["gold"] = 1800
	GameState.gold = 1800
	SaveManager.data["player_level"] = 5
	SaveManager.data["player_xp"] = 120
	SaveManager.data["protection_charms"] = 2
	SaveManager.data["unlocked_heroes"] = ["runebreaker", "iron_paladin", "frost_stalker", "sword_master", "sylvan_ranger"]
	SaveManager.data["hero_levels"]["sword_master"] = 5
	SaveManager.data["hidden_skills_unlocked"]["runebreaker"] = true
	SaveManager.data["hidden_skills_unlocked"]["sword_master"] = true
	SaveManager.data["quest_progress"] = {"kills": 15, "max_combo": 10}
	SaveManager.data["inventory"] = []
	for hid in SaveManager.data["equipped_gear"].keys():
		SaveManager.data["equipped_gear"][hid] = {"weapon": "", "armor": "", "accessory": ""}
	GameState.select_hero(&"sword_master")

	var blade: Dictionary = _Equip.create_item_instance("swordmaster", "weapon", 3)
	blade["enhance_level"] = 5
	_Equip.add_to_inventory_or_salvage(blade)
	_Equip.equip_item(&"sword_master", String(blade["uid"]))

	var staff: Dictionary = _Equip.create_item_instance("mage", "weapon", 2)
	staff["enhance_level"] = 10
	_Equip.add_to_inventory_or_salvage(staff)

	var robe: Dictionary = _Equip.create_item_instance("mage", "armor", 1)
	robe["enhance_level"] = 3
	_Equip.add_to_inventory_or_salvage(robe)

	var quiver: Dictionary = _Equip.create_item_instance("ranger", "accessory", 4)
	_Equip.add_to_inventory_or_salvage(quiver)

	var plate: Dictionary = _Equip.create_item_instance("paladin", "armor", 2)
	_Equip.add_to_inventory_or_salvage(plate)

	var kunai: Dictionary = _Equip.create_item_instance("assassin", "weapon", 1)
	_Equip.add_to_inventory_or_salvage(kunai)


func _backup_save() -> void:
	if FileAccess.file_exists(SaveManager.SAVE_PATH):
		_save_backup_exists = true
		_save_backup_raw = FileAccess.get_file_as_string(SaveManager.SAVE_PATH)
	else:
		_save_backup_exists = false


func _restore_save() -> void:
	if _save_backup_exists:
		var f := FileAccess.open(SaveManager.SAVE_PATH, FileAccess.WRITE)
		if f != null:
			f.store_string(_save_backup_raw)
			f.close()
	else:
		var dir := DirAccess.open("user://")
		if dir != null and dir.file_exists("save_v1.json"):
			dir.remove("save_v1.json")
	SaveManager.load_save()
	GameState.gold = int(SaveManager.data["gold"])


func _wait_frames(count: int) -> void:
	for _i in range(count):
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