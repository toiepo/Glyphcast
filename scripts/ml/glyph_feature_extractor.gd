class_name GlyphFeatureExtractor
extends RefCounted

const GRID_SIZE: int = 16
const MARGIN: float = 0.12
const SIGMA: float = 0.85
const EPS: float = 0.000001
const RESAMPLE_N: int = 48
const CORNER_COS_THRESH: float = 0.70710678  # cos(45 deg)


static func resample_points(pts: PackedVector2Array, n: int = RESAMPLE_N) -> PackedVector2Array:
	var out := PackedVector2Array()
	var count: int = pts.size()
	if count == 0:
		out.resize(n)
		return out
	if count == 1:
		out.resize(n)
		for i in range(n):
			out[i] = pts[0]
		return out

	var seg_lens := PackedFloat32Array()
	seg_lens.resize(count - 1)
	var cum := PackedFloat32Array()
	cum.resize(count)
	cum[0] = 0.0
	var total: float = 0.0
	for i in range(count - 1):
		var d: float = pts[i].distance_to(pts[i + 1])
		seg_lens[i] = d
		total += d
		cum[i + 1] = total

	out.resize(n)
	if total < EPS:
		for i in range(n):
			out[i] = pts[0]
		return out

	var j: int = 0
	var denom: float = float(maxi(1, n - 1))
	for i in range(n):
		var target: float = total * (float(i) / denom)
		while j < count - 2 and cum[j + 1] < target:
			j += 1
		var d: float = seg_lens[j]
		var t: float = 0.0 if d < EPS else (target - cum[j]) / d
		out[i] = pts[j] + (pts[j + 1] - pts[j]) * t
	return out


static func _ccw(ax: float, ay: float, bx: float, by: float, cx: float, cy: float) -> bool:
	return (cy - ay) * (bx - ax) > (by - ay) * (cx - ax)


static func _segments_intersect(a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> bool:
	return (
		_ccw(a.x, a.y, c.x, c.y, d.x, d.y) != _ccw(b.x, b.y, c.x, c.y, d.x, d.y)
		and _ccw(a.x, a.y, b.x, b.y, c.x, c.y) != _ccw(a.x, a.y, b.x, b.y, d.x, d.y)
	)


static func _point_to_seg_dist2(px: float, py: float, ax: float, ay: float, bx: float, by: float) -> float:
	var vx: float = bx - ax
	var vy: float = by - ay
	var l2: float = vx * vx + vy * vy
	if l2 < EPS:
		var dx0: float = px - ax
		var dy0: float = py - ay
		return dx0 * dx0 + dy0 * dy0
	var t: float = clampf(((px - ax) * vx + (py - ay) * vy) / l2, 0.0, 1.0)
	var dx: float = px - (ax + t * vx)
	var dy: float = py - (ay + t * vy)
	return dx * dx + dy * dy


static func extract_raster_256(raw_pts: PackedVector2Array) -> PackedFloat32Array:
	var grid := PackedFloat32Array()
	grid.resize(256)
	if raw_pts.size() < 2:
		return grid

	var pts: PackedVector2Array = resample_points(raw_pts, RESAMPLE_N)
	var min_x: float = pts[0].x
	var max_x: float = pts[0].x
	var min_y: float = pts[0].y
	var max_y: float = pts[0].y
	for i in range(1, RESAMPLE_N):
		var p: Vector2 = pts[i]
		if p.x < min_x: min_x = p.x
		if p.x > max_x: max_x = p.x
		if p.y < min_y: min_y = p.y
		if p.y > max_y: max_y = p.y

	var w: float = max_x - min_x
	var h: float = max_y - min_y
	var max_dim: float = maxf(maxf(w, h), EPS)
	var usable: float = 1.0 - 2.0 * MARGIN
	var ox: float = (max_dim - w) * 0.5
	var oy: float = (max_dim - h) * 0.5
	var grid_scale: float = float(GRID_SIZE - 1)
	var gpts := PackedVector2Array()
	gpts.resize(RESAMPLE_N)
	for i in range(RESAMPLE_N):
		var nx: float = MARGIN + ((pts[i].x - min_x + ox) / max_dim) * usable
		var ny: float = MARGIN + ((pts[i].y - min_y + oy) / max_dim) * usable
		gpts[i] = Vector2(nx * grid_scale, ny * grid_scale)

	var inv_2sig2: float = 1.0 / (2.0 * SIGMA * SIGMA)
	for k in range(RESAMPLE_N - 1):
		var a: Vector2 = gpts[k]
		var b: Vector2 = gpts[k + 1]
		var x0: int = maxi(0, int(floor(minf(a.x, b.x) - 2.0)))
		var x1: int = mini(GRID_SIZE - 1, int(ceil(maxf(a.x, b.x) + 2.0)))
		var y0: int = maxi(0, int(floor(minf(a.y, b.y) - 2.0)))
		var y1: int = mini(GRID_SIZE - 1, int(ceil(maxf(a.y, b.y) + 2.0)))
		for gy in range(y0, y1 + 1):
			var row_off: int = gy * GRID_SIZE
			var fgy: float = float(gy)
			for gx in range(x0, x1 + 1):
				var d2: float = _point_to_seg_dist2(float(gx), fgy, a.x, a.y, b.x, b.y)
				var v: float = exp(-d2 * inv_2sig2)
				if v > grid[row_off + gx]:
					grid[row_off + gx] = v
	return grid


static func extract(raw_pts: PackedVector2Array) -> PackedFloat32Array:
	var feat := PackedFloat32Array()
	feat.resize(264)
	if raw_pts.size() < 2:
		return feat

	var pts: PackedVector2Array = resample_points(raw_pts, RESAMPLE_N)
	var min_x: float = pts[0].x
	var max_x: float = pts[0].x
	var min_y: float = pts[0].y
	var max_y: float = pts[0].y
	for i in range(1, RESAMPLE_N):
		var p: Vector2 = pts[i]
		if p.x < min_x: min_x = p.x
		if p.x > max_x: max_x = p.x
		if p.y < min_y: min_y = p.y
		if p.y > max_y: max_y = p.y

	var w: float = max_x - min_x
	var h: float = max_y - min_y
	var max_dim: float = maxf(maxf(w, h), EPS)
	var diag: float = sqrt(w * w + h * h) + EPS

	var usable: float = 1.0 - 2.0 * MARGIN
	var ox: float = (max_dim - w) * 0.5
	var oy: float = (max_dim - h) * 0.5
	var grid_scale: float = float(GRID_SIZE - 1)
	var gpts := PackedVector2Array()
	gpts.resize(RESAMPLE_N)
	for i in range(RESAMPLE_N):
		var nx: float = MARGIN + ((pts[i].x - min_x + ox) / max_dim) * usable
		var ny: float = MARGIN + ((pts[i].y - min_y + oy) / max_dim) * usable
		gpts[i] = Vector2(nx * grid_scale, ny * grid_scale)

	var inv_2sig2: float = 1.0 / (2.0 * SIGMA * SIGMA)
	for k in range(RESAMPLE_N - 1):
		var a: Vector2 = gpts[k]
		var b: Vector2 = gpts[k + 1]
		var x0: int = maxi(0, int(floor(minf(a.x, b.x) - 2.0)))
		var x1: int = mini(GRID_SIZE - 1, int(ceil(maxf(a.x, b.x) + 2.0)))
		var y0: int = maxi(0, int(floor(minf(a.y, b.y) - 2.0)))
		var y1: int = mini(GRID_SIZE - 1, int(ceil(maxf(a.y, b.y) + 2.0)))
		for gy in range(y0, y1 + 1):
			var row_off: int = gy * GRID_SIZE
			var fgy: float = float(gy)
			for gx in range(x0, x1 + 1):
				var d2: float = _point_to_seg_dist2(float(gx), fgy, a.x, a.y, b.x, b.y)
				var v: float = exp(-d2 * inv_2sig2)
				if v > feat[row_off + gx]:
					feat[row_off + gx] = v

	var grid_sum: float = 0.0
	for idx in range(256):
		grid_sum += feat[idx]

	var path_len: float = 0.0
	var corners: int = 0
	var turning_sum: float = 0.0
	var seg_dx := PackedFloat32Array()
	var seg_dy := PackedFloat32Array()
	var seg_len := PackedFloat32Array()
	seg_dx.resize(RESAMPLE_N - 1)
	seg_dy.resize(RESAMPLE_N - 1)
	seg_len.resize(RESAMPLE_N - 1)

	for i in range(RESAMPLE_N - 1):
		var dx: float = pts[i + 1].x - pts[i].x
		var dy: float = pts[i + 1].y - pts[i].y
		var sl: float = sqrt(dx * dx + dy * dy)
		seg_dx[i] = dx
		seg_dy[i] = dy
		seg_len[i] = sl
		path_len += sl

	for i in range(RESAMPLE_N - 2):
		var l1: float = seg_len[i]
		var l2: float = seg_len[i + 1]
		if l1 < EPS or l2 < EPS:
			continue
		var dot: float = clampf((seg_dx[i] * seg_dx[i + 1] + seg_dy[i] * seg_dy[i + 1]) / (l1 * l2), -1.0, 1.0)
		turning_sum += acos(dot)
		if dot < CORNER_COS_THRESH:
			corners += 1

	var intersections: int = 0
	var n_seg: int = RESAMPLE_N - 1
	for i in range(0, n_seg, 2):
		for j in range(i + 4, n_seg, 2):
			if _segments_intersect(pts[i], pts[i + 1], pts[j], pts[j + 1]):
				intersections += 1

	var end_dist: float = pts[0].distance_to(pts[RESAMPLE_N - 1])
	feat[256] = minf(1.0, w / max_dim)
	feat[257] = minf(2.0, end_dist / diag)
	feat[258] = minf(8.0, path_len / diag)
	feat[259] = grid_sum / 256.0
	feat[260] = minf(4.0, float(corners) / 10.0)
	feat[261] = minf(6.0, turning_sum / TAU)
	feat[262] = minf(1.0, minf(w, h) / max_dim)
	feat[263] = minf(5.0, float(intersections) / 5.0)
	return feat
