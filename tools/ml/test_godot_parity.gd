extends SceneTree


func _init() -> void:
	var rec := GlyphRecognizer.new()
	if not rec.load_default_model():
		push_error("Failed to load glyph_model.json")
		quit(1)
		return

	var parity_path: String = "res://tools/ml/parity_vectors.json"
	if not FileAccess.file_exists(parity_path):
		push_error("Missing " + parity_path)
		quit(1)
		return

	var arr: Array = JSON.parse_string(FileAccess.get_file_as_string(parity_path))
	var max_diff: float = 0.0
	var top1_ok: int = 0
	var worst_info: String = ""
	var times_ms: PackedFloat32Array = PackedFloat32Array()

	for idx in range(arr.size()):
		var item: Dictionary = arr[idx]
		var pts := PackedVector2Array()
		for pair in item["points"]:
			pts.append(Vector2(float(pair[0]), float(pair[1])))
		var expected: Array = item["expected_probs"]
		var res: Dictionary = rec.predict(pts, false)
		var got: PackedFloat32Array = res["probs"]
		times_ms.append(float(res["ms"]))

		var exp_best: int = 0
		var got_best: int = 0
		for c in range(expected.size()):
			var d: float = absf(got[c] - float(expected[c]))
			if d > max_diff:
				max_diff = d
				worst_info = "idx=%d label=%s cls=%d got=%.6f exp=%.6f" % [idx, item["label"], c, got[c], float(expected[c])]
			if float(expected[c]) > float(expected[exp_best]):
				exp_best = c
			if got[c] > got[got_best]:
				got_best = c
		if exp_best == got_best:
			top1_ok += 1

	# Sanity filter check (too_short / too_small)
	var tiny_res: Dictionary = rec.evaluate_target(PackedVector2Array([Vector2(0, 0), Vector2(2, 2)]), &"circle", 0.68, 0.88)
	var sanity_ok: bool = (tiny_res["rejected"] == &"too_short" and not bool(tiny_res["is_match"]))

	# 200-iteration latency benchmark on first vector
	var sample_pts := PackedVector2Array()
	for pair in arr[0]["points"]:
		sample_pts.append(Vector2(float(pair[0]), float(pair[1])))
	var bench_ms: Array[float] = []
	for _i in range(200):
		var br: Dictionary = rec.evaluate_target(sample_pts, StringName(arr[0]["label"]), 0.68, 0.88)
		bench_ms.append(float(br["ms"]))
	bench_ms.sort()
	var sum_ms: float = 0.0
	for v in bench_ms:
		sum_ms += v
	var avg_ms: float = sum_ms / float(bench_ms.size())
	var p95_ms: float = bench_ms[int(bench_ms.size() * 0.95)]
	var max_ms: float = bench_ms[bench_ms.size() - 1]

	print("=== GODOT PARITY & BENCHMARK ===")
	print("Classes   : %d (%s)" % [rec.get_labels().size(), "cnn"])
	print("Samples   : %d" % arr.size())
	print("Top1 Match: %d/%d" % [top1_ok, arr.size()])
	print("Max Diff  : %.7f (%s)" % [max_diff, worst_info])
	print("Sanity OK : %s" % str(sanity_ok))
	print("Bench 200x: avg=%.3f ms | p95=%.3f ms | max=%.3f ms" % [avg_ms, p95_ms, max_ms])

	if top1_ok == arr.size() and max_diff < 0.0001 and sanity_ok and avg_ms < 4.0:
		print("PHASE 02 PASS")
		quit(0)
	else:
		print("PHASE 02 FAIL")
		quit(1)
