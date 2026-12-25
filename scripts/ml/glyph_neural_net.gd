class_name GlyphNeuralNet
extends RefCounted

var loaded: bool = false
var model_type: String = "mlp"
var input_dim: int = 256
var labels: PackedStringArray = PackedStringArray()
var geom_mean: PackedFloat32Array = PackedFloat32Array()
var geom_std: PackedFloat32Array = PackedFloat32Array()
var temperature: float = 1.0

var _conv_out: int = 0
var _conv_k: int = 3
var _conv_w: Array[PackedFloat32Array] = []
var _conv_b: PackedFloat32Array = PackedFloat32Array()

var _layer_in: PackedInt32Array = PackedInt32Array()
var _layer_out: PackedInt32Array = PackedInt32Array()
var _layer_w: Array[PackedFloat32Array] = []
var _layer_b: Array[PackedFloat32Array] = []


func load_from_json(path: String) -> bool:
	loaded = false
	if not FileAccess.file_exists(path):
		push_error("GlyphNeuralNet: missing model file " + path)
		return false
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("GlyphNeuralNet: invalid JSON in " + path)
		return false
	var obj := parsed as Dictionary
	model_type = String(obj.get("type", "mlp"))
	input_dim = int(obj.get("input_dim", 256))
	labels = PackedStringArray(obj.get("labels", []))
	temperature = maxf(0.1, float(obj.get("temperature", 1.0)))

	geom_mean.clear()
	for v in obj.get("geom_mean", []):
		geom_mean.append(float(v))
	geom_std.clear()
	for v in obj.get("geom_std", []):
		geom_std.append(maxf(0.0001, float(v)))

	_conv_w.clear()
	_conv_b.clear()
	if model_type == "cnn" and obj.has("conv1"):
		var cobj := obj["conv1"] as Dictionary
		_conv_out = int(cobj["out_ch"])
		_conv_k = int(cobj["k"])
		var w_list: Array = cobj["weights"]
		for ch in range(_conv_out):
			var ker := PackedFloat32Array()
			var src: Array = w_list[ch]
			ker.resize(src.size())
			for i in range(src.size()):
				ker[i] = float(src[i])
			_conv_w.append(ker)
		var b_list: Array = cobj["bias"]
		_conv_b.resize(_conv_out)
		for ch in range(_conv_out):
			_conv_b[ch] = float(b_list[ch])

	_layer_in.clear()
	_layer_out.clear()
	_layer_w.clear()
	_layer_b.clear()
	for lobj in obj.get("layers", []):
		var d := lobj as Dictionary
		var n_in: int = int(d["in"])
		var n_out: int = int(d["out"])
		_layer_in.append(n_in)
		_layer_out.append(n_out)
		var flat := PackedFloat32Array()
		flat.resize(n_in * n_out)
		var rows: Array = d["weights"]
		for r in range(n_out):
			var row: Array = rows[r]
			var off: int = r * n_in
			for c in range(n_in):
				flat[off + c] = float(row[c])
		_layer_w.append(flat)
		var bias := PackedFloat32Array()
		bias.resize(n_out)
		var barr: Array = d["bias"]
		for r in range(n_out):
			bias[r] = float(barr[r])
		_layer_b.append(bias)

	loaded = labels.size() > 0 and _layer_w.size() > 0
	return loaded


func normalize_geom_inplace(feat: PackedFloat32Array) -> void:
	var count: int = mini(8, geom_mean.size())
	for i in range(count):
		feat[256 + i] = (feat[256 + i] - geom_mean[i]) / geom_std[i]


func predict_probs(features: PackedFloat32Array) -> PackedFloat32Array:
	var probs := PackedFloat32Array()
	if not loaded:
		return probs

	var x: PackedFloat32Array = features
	if model_type == "cnn":
		x = _forward_conv_pool(features)

	var n_layers: int = _layer_w.size()
	for li in range(n_layers):
		var n_in: int = _layer_in[li]
		var n_out: int = _layer_out[li]
		var w: PackedFloat32Array = _layer_w[li]
		var b: PackedFloat32Array = _layer_b[li]
		var y := PackedFloat32Array()
		y.resize(n_out)
		var apply_relu: bool = (li < n_layers - 1)
		for r in range(n_out):
			var acc: float = b[r]
			var off: int = r * n_in
			for c in range(n_in):
				acc += w[off + c] * x[c]
			if apply_relu and acc < 0.0:
				acc = 0.0
			y[r] = acc
		x = y

	var n_cls: int = x.size()
	var inv_t: float = 1.0 / temperature
	var max_l: float = x[0] * inv_t
	for i in range(1, n_cls):
		var lv: float = x[i] * inv_t
		if lv > max_l:
			max_l = lv
	probs.resize(n_cls)
	var sum_exp: float = 0.0
	for i in range(n_cls):
		var e: float = exp(x[i] * inv_t - max_l)
		probs[i] = e
		sum_exp += e
	var inv_sum: float = 1.0 / maxf(sum_exp, 0.0000001)
	for i in range(n_cls):
		probs[i] *= inv_sum
	return probs


func _forward_conv_pool(img: PackedFloat32Array) -> PackedFloat32Array:
	# Conv2d 1->10 (3x3 valid) => 14x14, ReLU, MaxPool 2x2 => 7x7 (490)
	var out := PackedFloat32Array()
	out.resize(_conv_out * 49)
	for ch in range(_conv_out):
		var ker: PackedFloat32Array = _conv_w[ch]
		var bias: float = _conv_b[ch]
		var ch_off: int = ch * 49
		for py in range(7):
			var by: int = py * 2
			for px in range(7):
				var bx: int = px * 2
				var mx: float = 0.0
				for dy in range(2):
					var oy: int = by + dy
					var r0: int = oy * 16
					var r1: int = (oy + 1) * 16
					var r2: int = (oy + 2) * 16
					for dx in range(2):
						var ox: int = bx + dx
						var s: float = bias
						s += img[r0 + ox] * ker[0] + img[r0 + ox + 1] * ker[1] + img[r0 + ox + 2] * ker[2]
						s += img[r1 + ox] * ker[3] + img[r1 + ox + 1] * ker[4] + img[r1 + ox + 2] * ker[5]
						s += img[r2 + ox] * ker[6] + img[r2 + ox + 1] * ker[7] + img[r2 + ox + 2] * ker[8]
						if s > mx:
							mx = s
				out[ch_off + py * 7 + px] = mx
	return out
