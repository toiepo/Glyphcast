class_name GlyphRecognizer
extends RefCounted

const DEFAULT_MODEL_PATH: String = "res://resources/ml/glyph_model.json"
const MIN_POINTS: int = 8
const MIN_PATH_LEN: float = 36.0
const MIN_BBOX_DIM: float = 14.0
const MAX_POINTS: int = 256

var _net: GlyphNeuralNet = GlyphNeuralNet.new()


func load_default_model() -> bool:
	return _net.load_from_json(DEFAULT_MODEL_PATH)


func is_loaded() -> bool:
	return _net.loaded


func get_labels() -> PackedStringArray:
	return _net.labels


func predict(raw_pts: PackedVector2Array, apply_sanity_filter: bool = true) -> Dictionary:
	var t0_usec: int = Time.get_ticks_usec()
	if not _net.loaded:
		return {"label": &"junk", "confidence": 0.0, "probs": PackedFloat32Array(), "ms": 0.0, "rejected": &"model_missing"}

	if apply_sanity_filter:
		var reason: StringName = _check_sanity(raw_pts)
		if reason != &"":
			return {"label": &"junk", "confidence": 0.0, "probs": PackedFloat32Array(), "ms": float(Time.get_ticks_usec() - t0_usec) / 1000.0, "rejected": reason}

	var pts: PackedVector2Array = raw_pts
	if pts.size() > MAX_POINTS:
		pts = GlyphFeatureExtractor.resample_points(pts, MAX_POINTS)

	var feat: PackedFloat32Array
	if _net.input_dim == 256:
		feat = GlyphFeatureExtractor.extract_raster_256(pts)
	else:
		feat = GlyphFeatureExtractor.extract(pts)
		_net.normalize_geom_inplace(feat)
	var probs: PackedFloat32Array = _net.predict_probs(feat)

	var best_idx: int = 0
	var best_p: float = probs[0]
	for i in range(1, probs.size()):
		if probs[i] > best_p:
			best_p = probs[i]
			best_idx = i

	var elapsed_ms: float = float(Time.get_ticks_usec() - t0_usec) / 1000.0
	var best_label := StringName(_net.labels[best_idx])
	return {
		"label": best_label,
		"confidence": best_p,
		"probs": probs,
		"ms": elapsed_ms,
		"rejected": &"junk" if best_label == &"junk" else &"",
	}


func evaluate_target(
	raw_pts: PackedVector2Array,
	target_id: StringName,
	min_conf: float = 0.68,
	perfect_conf: float = 0.88
) -> Dictionary:
	var res: Dictionary = predict(raw_pts, true)
	var probs: PackedFloat32Array = res["probs"]
	var target_idx: int = _net.labels.find(String(target_id))
	var target_prob: float = probs[target_idx] if (target_idx >= 0 and target_idx < probs.size()) else 0.0
	var is_match: bool = (res["rejected"] == &"" and res["label"] == target_id and float(res["confidence"]) >= min_conf)
	var is_perfect: bool = (is_match and float(res["confidence"]) >= perfect_conf)
	res["target_prob"] = target_prob
	res["is_match"] = is_match
	res["is_perfect"] = is_perfect
	return res


func get_top_k(probs: PackedFloat32Array, k: int = 3) -> Array:
	var items: Array = []
	for i in range(probs.size()):
		items.append({"label": _net.labels[i], "prob": probs[i]})
	items.sort_custom(func(a, b): return a["prob"] > b["prob"])
	return items.slice(0, mini(k, items.size()))


func _check_sanity(pts: PackedVector2Array) -> StringName:
	if pts.size() < MIN_POINTS:
		return &"too_short"
	var min_x: float = pts[0].x
	var max_x: float = pts[0].x
	var min_y: float = pts[0].y
	var max_y: float = pts[0].y
	var total_len: float = 0.0
	for i in range(1, pts.size()):
		var p: Vector2 = pts[i]
		total_len += pts[i - 1].distance_to(p)
		if p.x < min_x: min_x = p.x
		if p.x > max_x: max_x = p.x
		if p.y < min_y: min_y = p.y
		if p.y > max_y: max_y = p.y
	if total_len < MIN_PATH_LEN:
		return &"too_short"
	if maxf(max_x - min_x, max_y - min_y) < MIN_BBOX_DIM:
		return &"too_small"
	return &""
