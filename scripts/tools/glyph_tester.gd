extends Control

var _rec: GlyphRecognizer = GlyphRecognizer.new()
var _drawing: bool = false
var _points: PackedVector2Array = PackedVector2Array()
var _last_points: PackedVector2Array = PackedVector2Array()
var _last_target: String = "circle"

var _result_title: String = "Vẽ theo nét đứt mờ!"
var _result_sub: String = "Tự động đổi hình ngẫu nhiên sau khi vẽ"
var _result_color: Color = Color(0.85, 0.9, 0.98)
var _top_list: Array = []

var _label_picker: OptionButton = null
var _guide_btn: Button = null
var _auto_btn: Button = null
var _save_btn: Button = null
var _show_guide: bool = true
var _auto_random: bool = true
var _guide_phase: float = 0.0
var _pending_next_timer: float = -1.0
var _saved_count: int = 0
var _save_path: String = "res://tools/ml/data/human_glyphs.json"
var _pad_rect: Rect2 = Rect2(14, 82, 242, 274)

# Live accuracy stats
var _total_tries: int = 0
var _total_hits: int = 0
var _total_perfect: int = 0
var _streak: int = 0
var _best_streak: int = 0
var _per_shape: Dictionary = {}
var _shape_ids: Array[String] = []


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	randomize()
	if not _rec.load_default_model():
		_result_title = "LỖI: Không nạp được model!"
		_result_color = Color(1.0, 0.3, 0.35)
	for lbl in _rec.get_labels():
		var s: String = String(lbl)
		if s != "junk":
			_shape_ids.append(s)
	_build_feedback_bar()
	if not _shape_ids.is_empty():
		_pick_random_shape(false)
	queue_redraw()


func _process(delta: float) -> void:
	if _pending_next_timer >= 0.0:
		_pending_next_timer -= delta
		if _pending_next_timer <= 0.0 and not _drawing:
			_pending_next_timer = -1.0
			if _auto_random:
				_pick_random_shape(true)


func _build_feedback_bar() -> void:
	var bar := HBoxContainer.new()
	bar.position = Vector2(12, size.y - 42)
	bar.size = Vector2(size.x - 24, 22)
	bar.add_theme_constant_override("separation", 3)
	add_child(bar)

	_guide_btn = Button.new()
	_guide_btn.text = "Gợi ý"
	_guide_btn.add_theme_font_size_override("font_size", 7)
	_guide_btn.pressed.connect(func():
		_show_guide = not _show_guide
		_guide_btn.text = "Gợi ý" if _show_guide else "Ẩn"
		queue_redraw()
	)
	bar.add_child(_guide_btn)

	_auto_btn = Button.new()
	_auto_btn.text = "Rnd:ON"
	_auto_btn.add_theme_font_size_override("font_size", 7)
	_auto_btn.pressed.connect(func():
		_auto_random = not _auto_random
		_auto_btn.text = "Rnd:ON" if _auto_random else "Rnd:OFF"
		if not _auto_random:
			_pending_next_timer = -1.0
	)
	bar.add_child(_auto_btn)

	_label_picker = OptionButton.new()
	_label_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label_picker.add_theme_font_size_override("font_size", 7)
	for lbl in _rec.get_labels():
		_label_picker.add_item(String(lbl))
	_label_picker.item_selected.connect(func(_idx):
		_pending_next_timer = -1.0
		_last_points.clear()
		_guide_phase = 0.0
		queue_redraw()
	)
	bar.add_child(_label_picker)

	_save_btn = Button.new()
	_save_btn.text = "Lưu"
	_save_btn.add_theme_font_size_override("font_size", 7)
	_save_btn.pressed.connect(_on_save_sample)
	bar.add_child(_save_btn)


func _selected_label() -> String:
	if _label_picker == null or _label_picker.item_count == 0:
		return "circle"
	return _label_picker.get_item_text(_label_picker.selected)


func _pick_random_shape(clear_stroke: bool) -> void:
	if _shape_ids.is_empty():
		return
	var cur: String = _selected_label()
	var next_id: String = cur
	if _shape_ids.size() > 1:
		while next_id == cur:
			next_id = _shape_ids[randi() % _shape_ids.size()]
	else:
		next_id = _shape_ids[0]
	for i in range(_label_picker.item_count):
		if _label_picker.get_item_text(i) == next_id:
			_label_picker.select(i)
			break
	if clear_stroke:
		_last_points.clear()
	_guide_phase = 0.0
	queue_redraw()


func _on_save_sample() -> void:
	if _last_points.size() < 6:
		return
	var chosen: String = _last_target if _last_target != "" else _selected_label()
	var arr: Array = []
	if FileAccess.file_exists(_save_path):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(_save_path))
		if typeof(parsed) == TYPE_ARRAY:
			arr = parsed
	var pts_out: Array = []
	for p in _last_points:
		pts_out.append([snappedf(p.x, 0.1), snappedf(p.y, 0.1)])
	arr.append({"label": chosen, "points": pts_out})
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_save_path.get_base_dir()))
	var f := FileAccess.open(_save_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(arr))
		f.close()
		_saved_count += 1
		_save_btn.text = "Lưu(%d)" % _saved_count
		_result_sub = "Đã lưu mẫu '%s'!" % chosen
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed and t.position.y < size.y - 48.0:
			_pending_next_timer = -1.0
			_drawing = true
			_points.clear()
			_points.append(t.position)
		elif _drawing:
			_drawing = false
			_evaluate_stroke()
		queue_redraw()
	elif event is InputEventScreenDrag and _drawing:
		var d := event as InputEventScreenDrag
		if _points.is_empty() or _points[_points.size() - 1].distance_to(d.position) >= 2.0:
			_points.append(d.position)
			queue_redraw()


func _evaluate_stroke() -> void:
	_last_points = _points.duplicate()
	var target: String = _selected_label()
	_last_target = target
	var res: Dictionary = _rec.predict(_points, true)
	var lbl: String = String(res["label"])
	var conf: float = float(res["confidence"])
	var ms: float = float(res["ms"])
	var pretty: String = GlyphGuideLibrary.DISPLAY_NAMES.get(lbl, lbl)

	if res["rejected"] == &"too_short" or res["rejected"] == &"too_small":
		_result_title = "Nét quá ngắn/nhỏ!"
		_result_sub = "Vẽ theo nét đứt mờ (%.2f ms)" % ms
		_result_color = Color(0.75, 0.78, 0.85)
		_top_list = []
		return

	_top_list = _rec.get_top_k(res["probs"], 3)
	var is_hit: bool = (lbl == target and conf >= 0.68)
	var is_perfect: bool = (is_hit and conf >= 0.88)

	if target != "junk":
		_total_tries += 1
		if not _per_shape.has(target):
			_per_shape[target] = {"ok": 0, "total": 0}
		_per_shape[target]["total"] += 1
		if is_hit:
			_total_hits += 1
			_per_shape[target]["ok"] += 1
			_streak += 1
			_best_streak = maxi(_best_streak, _streak)
			if is_perfect:
				_total_perfect += 1
		else:
			_streak = 0

	if lbl == "junk":
		_result_title = "✗ JUNK (%.0f%%)" % (conf * 100.0)
		_result_sub = "Lệch / bị từ chối | %.2f ms" % ms
		_result_color = Color(1.0, 0.38, 0.44)
	elif is_perfect:
		_result_title = "★ %s  %.1f%%" % [pretty, conf * 100.0]
		_result_sub = "PERFECT! Đổi hình... | %.2f ms" % ms
		_result_color = Color(1.0, 0.86, 0.28)
	elif is_hit:
		_result_title = "✓ %s  %.1f%%" % [pretty, conf * 100.0]
		_result_sub = "ĐÚNG MẪU! Đổi hình... | %.2f ms" % ms
		_result_color = Color(0.36, 0.92, 0.82)
	else:
		_result_title = "✗ Ra: %s %.0f%%" % [pretty, conf * 100.0]
		_result_sub = "Cần: %s | %.2f ms" % [target, ms]
		_result_color = Color(1.0, 0.46, 0.28)

	if _auto_random and target != "junk":
		_pending_next_timer = 0.75
	queue_redraw()


func _draw() -> void:
	var font := ThemeDB.fallback_font
	_pad_rect = Rect2(14, 82, size.x - 28, 274)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.07, 0.065, 0.11, 1.0))

	# Thanh thống kê gọn ngay đầu màn
	var acc_pct: float = (float(_total_hits) / float(_total_tries) * 100.0) if _total_tries > 0 else 0.0
	draw_rect(Rect2(10, 6, size.x - 20, 18), Color(0.13, 0.12, 0.2, 1.0))
	var stats_txt: String = "Đúng: %d/%d (%.0f%%)  ★%d  Chuỗi:%d (Max:%d)" % [_total_hits, _total_tries, acc_pct, _total_perfect, _streak, _best_streak]
	draw_string(font, Vector2(12, 18), stats_txt, HORIZONTAL_ALIGNMENT_CENTER, size.x - 24, 7, Color(0.75, 0.92, 1.0))

	# Khung vẽ
	draw_rect(_pad_rect, Color(0.11, 0.1, 0.16, 1.0))
	draw_rect(_pad_rect, Color(0.32, 0.35, 0.5, 0.9), false, 1.5)
	draw_line(Vector2(_pad_rect.position.x, _pad_rect.get_center().y), Vector2(_pad_rect.end.x, _pad_rect.get_center().y), Color(0.2, 0.2, 0.3, 0.3), 1.0)
	draw_line(Vector2(_pad_rect.get_center().x, _pad_rect.position.y), Vector2(_pad_rect.get_center().x, _pad_rect.end.y), Color(0.2, 0.2, 0.3, 0.3), 1.0)

	# Nét đứt mờ hướng dẫn (Ghost Stencil)
	var cur_target: String = _selected_label()
	if _show_guide and cur_target != "junk":
		var guide_pts: PackedVector2Array = GlyphGuideLibrary.get_guide_points(cur_target, _pad_rect)
		GlyphGuideLibrary.draw_dashed_guide(self, guide_pts, Color(0.75, 0.86, 1.0, 0.34), _guide_phase)

	# Header kết quả
	draw_string(font, Vector2(10, 40), _result_title, HORIZONTAL_ALIGNMENT_CENTER, size.x - 20, 11, _result_color)
	draw_string(font, Vector2(10, 56), _result_sub, HORIZONTAL_ALIGNMENT_CENTER, size.x - 20, 8, Color(0.82, 0.86, 0.94))
	var target_name: String = GlyphGuideLibrary.DISPLAY_NAMES.get(cur_target, cur_target)
	draw_string(font, Vector2(10, 74), "Vẽ: %s" % target_name, HORIZONTAL_ALIGNMENT_CENTER, size.x - 20, 9, Color(1.0, 0.92, 0.5))

	# Nét đang vẽ / vừa vẽ
	var pts: PackedVector2Array = _points if _drawing else _last_points
	if pts.size() >= 2:
		var line_col := Color(0.36, 0.94, 0.88, 1.0) if _drawing else Color(_result_color.r, _result_color.g, _result_color.b, 0.9)
		draw_polyline(pts, line_col, 4.0, true)
		draw_polyline(pts, Color.WHITE, 1.5, true)
		draw_circle(pts[0], 3.5, Color(0.4, 1.0, 0.55))

	# Top-3 bên trái + thống kê riêng hình vừa vẽ bên phải
	var bar_w: float = size.x - 98.0
	var y: float = 368.0
	for i in range(_top_list.size()):
		var item: Dictionary = _top_list[i]
		var name_txt: String = GlyphGuideLibrary.DISPLAY_NAMES.get(String(item["label"]), String(item["label"]))
		var p: float = float(item["prob"])
		draw_rect(Rect2(12, y, bar_w, 14), Color(0.14, 0.14, 0.2, 1.0))
		var bar_col := _result_color if i == 0 else Color(0.45, 0.52, 0.7, 0.85)
		draw_rect(Rect2(12, y, bar_w * clampf(p, 0.0, 1.0), 14), Color(bar_col.r, bar_col.g, bar_col.b, 0.45))
		draw_string(font, Vector2(16, y + 10), name_txt, HORIZONTAL_ALIGNMENT_LEFT, bar_w - 42, 7, Color.WHITE)
		draw_string(font, Vector2(12 + bar_w - 38, y + 10), "%.0f%%" % (p * 100.0), HORIZONTAL_ALIGNMENT_RIGHT, 34, 7, Color.WHITE)
		y += 18.0

	# Ô thống kê riêng mẫu vừa vẽ (cạnh phải Top-3)
	var stat_rect := Rect2(12 + bar_w + 6, 368, 70, 50)
	draw_rect(stat_rect, Color(0.12, 0.12, 0.19, 1.0))
	draw_rect(stat_rect, Color(0.32, 0.36, 0.52, 0.8), false, 1.0)
	var ps: Dictionary = _per_shape.get(_last_target, {"ok": 0, "total": 0})
	var s_ok: int = int(ps["ok"])
	var s_tot: int = int(ps["total"])
	var s_pct: float = (float(s_ok) / float(s_tot) * 100.0) if s_tot > 0 else 0.0
	draw_string(font, Vector2(stat_rect.position.x + 2, 381), _last_target, HORIZONTAL_ALIGNMENT_CENTER, stat_rect.size.x - 4, 7, Color(1.0, 0.9, 0.48))
	draw_string(font, Vector2(stat_rect.position.x + 2, 396), "%d/%d" % [s_ok, s_tot], HORIZONTAL_ALIGNMENT_CENTER, stat_rect.size.x - 4, 9, Color.WHITE)
	draw_string(font, Vector2(stat_rect.position.x + 2, 410), "%.0f%%" % s_pct, HORIZONTAL_ALIGNMENT_CENTER, stat_rect.size.x - 4, 8, Color(0.36, 0.92, 0.82))

	draw_string(font, Vector2(10, size.y - 6), "Vẽ theo nét đứt mờ | Tự đổi hình sau 0.75s", HORIZONTAL_ALIGNMENT_CENTER, size.x - 20, 7, Color(0.55, 0.62, 0.74))
