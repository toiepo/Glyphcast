class_name GlyphGuideLibrary
extends RefCounted

const DISPLAY_NAMES := {
	"circle": "○ Tròn (Khiên)",
	"triangle": "△ Tam giác (Lửa)",
	"square": "□ Vuông (Tường)",
	"diamond": "◇ Thoi (Phá Giáp)",
	"moon": "☾ Trăng liềm (Băng)",
	"lightning": "⚡ Sét (Chuỗi Sét)",
	"hurricane": "@ Xoắn (Lốc Xoáy)",
	"boomerang": "🪃 Boomerang",
	"star": "☆ Sao (CLASH!)",
	"digit_3": "3 (Liên hoàn 3)",
	"digit_8": "8 (Vô cực)",
	"letter_s": "S (Sóng âm)",
	"letter_m": "M (Khiên/M)",
	"letter_w": "W (Sóng nước)",
	"letter_u": "U (Hút quái)",
	"junk": "✗ Nhiễu (Từ chối)",
}


static func get_guide_points(shape_id: String, rect: Rect2) -> PackedVector2Array:
	var norm: PackedVector2Array = _get_normalized_points(shape_id)
	var out := PackedVector2Array()
	out.resize(norm.size())
	var side: float = minf(rect.size.x, rect.size.y) * 0.72
	var center: Vector2 = rect.get_center()
	for i in range(norm.size()):
		out[i] = center + (norm[i] - Vector2(0.5, 0.5)) * side
	return out


static func _get_normalized_points(shape_id: String) -> PackedVector2Array:
	var pts := PackedVector2Array()
	match shape_id:
		"circle":
			for i in range(33):
				var a: float = -PI * 0.5 + TAU * (float(i) / 32.0)
				pts.append(Vector2(0.5 + 0.42 * cos(a), 0.5 + 0.42 * sin(a)))
		"triangle":
			pts = PackedVector2Array([Vector2(0.5, 0.10), Vector2(0.90, 0.85), Vector2(0.10, 0.85), Vector2(0.5, 0.10)])
		"square":
			pts = PackedVector2Array([Vector2(0.14, 0.14), Vector2(0.86, 0.14), Vector2(0.86, 0.86), Vector2(0.14, 0.86), Vector2(0.14, 0.14)])
		"diamond":
			pts = PackedVector2Array([Vector2(0.5, 0.08), Vector2(0.86, 0.5), Vector2(0.5, 0.92), Vector2(0.14, 0.5), Vector2(0.5, 0.08)])
		"moon":
			for i in range(25):
				var a: float = -PI * 0.68 + (PI * 1.36) * (float(i) / 24.0)
				pts.append(Vector2(0.55 - 0.36 * cos(a), 0.5 + 0.42 * sin(a)))
		"lightning":
			pts = PackedVector2Array([Vector2(0.62, 0.08), Vector2(0.24, 0.50), Vector2(0.68, 0.50), Vector2(0.32, 0.92)])
		"hurricane":
			for i in range(41):
				var t: float = float(i) / 40.0
				var a: float = -PI * 0.5 + t * TAU * 2.0
				var r: float = 0.06 + t * 0.38
				pts.append(Vector2(0.5 + r * cos(a), 0.5 + r * sin(a)))
		"boomerang":
			pts = PackedVector2Array([Vector2(0.12, 0.28), Vector2(0.50, 0.78), Vector2(0.88, 0.28)])
		"star":
			pts = PackedVector2Array([
				Vector2(0.50, 0.08), Vector2(0.76, 0.88), Vector2(0.10, 0.38),
				Vector2(0.90, 0.38), Vector2(0.24, 0.88), Vector2(0.50, 0.08),
			])
		"digit_3":
			pts.append(Vector2(0.26, 0.16))
			pts.append(Vector2(0.70, 0.16))
			pts.append(Vector2(0.46, 0.46))
			for i in range(15):
				var a: float = -PI * 0.45 + (PI * 1.35) * (float(i) / 14.0)
				pts.append(Vector2(0.48 + 0.24 * cos(a), 0.68 + 0.22 * sin(a)))
		"digit_8":
			for i in range(37):
				var t: float = TAU * (float(i) / 36.0)
				pts.append(Vector2(0.5 + 0.26 * sin(2.0 * t), 0.5 - 0.40 * cos(t)))
		"letter_s":
			for i in range(15):
				var a: float = PI * 0.15 + (PI * 1.35) * (float(i) / 14.0)
				pts.append(Vector2(0.5 + 0.22 * cos(a), 0.30 - 0.18 * sin(a)))
			for i in range(15):
				var a: float = PI * 0.5 - (PI * 1.35) * (float(i) / 14.0)
				pts.append(Vector2(0.5 + 0.22 * cos(a), 0.68 - 0.20 * sin(a)))
		"letter_m":
			pts = PackedVector2Array([Vector2(0.14, 0.86), Vector2(0.20, 0.14), Vector2(0.50, 0.56), Vector2(0.80, 0.14), Vector2(0.86, 0.86)])
		"letter_w":
			pts = PackedVector2Array([Vector2(0.12, 0.16), Vector2(0.30, 0.84), Vector2(0.50, 0.44), Vector2(0.70, 0.84), Vector2(0.88, 0.16)])
		"letter_u":
			pts.append(Vector2(0.22, 0.14))
			for i in range(19):
				var a: float = PI - PI * (float(i) / 18.0)
				pts.append(Vector2(0.5 + 0.28 * cos(a), 0.56 + 0.30 * sin(a)))
			pts.append(Vector2(0.78, 0.14))
	return pts


static func draw_dashed_guide(
	canvas: CanvasItem,
	pts: PackedVector2Array,
	line_color: Color,
	_dot_phase: float = 0.0,
	dash_len: float = 7.0,
	gap_len: float = 5.0,
	width: float = 2.6
) -> void:
	if pts.size() < 2:
		return
	for i in range(pts.size() - 1):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var seg_len: float = a.distance_to(b)
		if seg_len < 0.1:
			continue
		var dir: Vector2 = (b - a) / seg_len
		var pos: float = 0.0
		while pos < seg_len:
			var end_d: float = minf(pos + dash_len, seg_len)
			canvas.draw_line(a + dir * pos, a + dir * end_d, line_color, width, true)
			pos += dash_len + gap_len
