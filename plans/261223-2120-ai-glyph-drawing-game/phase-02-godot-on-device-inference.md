# Phase 02: Engine Suy luận AI Thuần GDScript trong Godot 4

## Context Links
- Overview: [plan.md](plan.md)
- Phase trước: [phase-01-ml-pipeline-and-dataset.md](phase-01-ml-pipeline-and-dataset.md)
- Research: [researcher-01-on-device-ai-glyph-recognition.md](research/researcher-01-on-device-ai-glyph-recognition.md)

## Overview
- **Ưu tiên:** Cao
- **Trạng thái:** Complete (`PHASE 02 PASS`: `80/80`, `Max Diff 2.6e-6`, `avg 1.849 ms`, `p95 2.552 ms`, `Sanity OK: true`, đã thêm `include_filter="*.json"`)
- **Ước lượng:** 3–4 ngày
- **Mục tiêu:** Port chính xác 1:1 logic trích xuất đặc trưng và mạng MLP sang **GDScript thuần (`PackedFloat32Array`)**, không dùng plugin ngoài, đảm bảo parity `< 1e-4` so với PyTorch và tốc độ suy luận **`< 4ms`** cho **17 lớp**.

## Key Insights
- `PackedFloat32Array` và mảng phẳng (`row-major`) trong GDScript nhanh hơn gấp nhiều lần so với `Array` lồng nhau kiểu Python.
- Tách sạch 3 trách nhiệm (`feature_extractor`, `neural_net`, `recognizer`) giúp mỗi file `< 160 dòng` và giữ interface `GlyphRecognizer` dễ thay backend sau này.
- Phải có **bộ lọc vệ sinh nét vẽ (Stroke Sanity Filter)** chạy *trước* AI để loại tức thì cú chạm nhầm (chấm 1 điểm, quẹt quá ngắn) với chi phí `< 0.05ms`.

## Requirements
### Chức năng (Functional)
- Trích xuất đúng `264` đặc trưng (`256` raster + `8` hình học) từ `PackedVector2Array` của nét vẽ.
- Nạp trọng số từ `res://resources/ml/glyph_model.json` một lần duy nhất khi khởi động (`_ready()`).
- Thực thi forward pass `264 → 96 → 48 → 17` + Temperature-scaled Softmax (`30,768 MACs`).
- Trả về object kết quả gọn (`GlyphPrediction`): `predicted_label: StringName`, `confidence: float`, `target_prob: float`, `probabilities: Dictionary`, `inference_ms: float`, `rejected_reason: StringName` (`&""`, `&"too_short"`, `&"too_small"`, `&"junk"`).

### Phi chức năng (Non-Functional)
- Thời gian suy luận trung bình: `< 3ms` trên PC, `< 5ms` trên Android tầm trung.
- Không cấp phát bộ nhớ dư thừa trong vòng lặp nóng (tái sử dụng buffer `PackedFloat32Array`).
- Sai số tối đa giữa xác suất GDScript và PyTorch trên `parity_vectors.json`: **`< 1e-4`**.

## Architecture
```text
scripts/ml/
├── glyph_feature_extractor.gd   # Chuẩn hóa bbox + soft raster 16x16 + 8 geom features
├── glyph_neural_net.gd          # Nạp JSON, lưu layer weights phẳng, forward() + softmax
└── glyph_recognizer.gd          # Sanity filter + interface predict() + evaluate_for_target()

tools/ml/
└── test_godot_parity.gd         # SceneTree script chạy bằng --headless --script
```

### Luồng dữ liệu `GlyphRecognizer.evaluate_for_target(points, target_shape, min_conf, perfect_conf)`
1. **Sanity Filter:**
   - `points.size() < 8` → trả `&"too_short"` (coi là invalid, không chạy AI).
   - Tổng chiều dài nét `< 36.0 logical px` → `&"too_short"`.
   - `max(bbox.w, bbox.h) < 14.0 logical px` → `&"too_small"`.
2. **Feature Extraction:** gọi `GlyphFeatureExtractor.extract(points)` → `PackedFloat32Array(264)` (áp `geom_mean`/`geom_std` cho 8 phần tử cuối).
3. **Inference:** gọi `GlyphNeuralNet.predict_probs(features)` → `PackedFloat32Array(17)`.
4. **Decision:** trả xác suất cao nhất, `target_prob = probs[target_idx]`, và đánh giá sơ bộ `is_junk = (predicted_label == &"junk")`.

## Related Code Files
- **Tạo mới:**
  - `scripts/ml/glyph_feature_extractor.gd`
  - `scripts/ml/glyph_neural_net.gd`
  - `scripts/ml/glyph_recognizer.gd`
  - `tools/ml/test_godot_parity.gd`
- **Đọc:** `resources/ml/glyph_model.json`, `tools/ml/parity_vectors.json`.

## Implementation Steps
1. **Viết `glyph_feature_extractor.gd` (~140 dòng):**
   - Port từng dòng công thức từ `tools/ml/features.py` (cùng hằng số `MARGIN = 0.12`, `SIGMA = 0.85`, `EPS = 1e-6`, `CORNER_DEG = 45.0`).
   - Đảm bảo xử lý an toàn mọi edge case: nét toàn điểm trùng nhau (`max_dim == 0`), nét thẳng đứng (`w == 0`), nét nằm ngang (`h == 0`).
   - Gắn hàm cắt kiểm tra giao cắt đoạn thẳng 2D (CCW segment intersection) cho `self_intersection_hint` — dùng stride bước hợp lý để tránh `O(N²)` quá chậm khi người chơi vẽ nét rất dài (`> 120` điểm thì resample đều xuống `48` điểm trước khi tính!).
2. **Viết `glyph_neural_net.gd` (~110 dòng):**
   - Parse `res://resources/ml/glyph_model.json` bằng `FileAccess` + `JSON.parse_string()`.
   - Duỗi thẳng ma trận `weights[out][in]` thành `PackedFloat32Array` kích thước `out * in` lúc nạp để nhân ma trận–vector cực nhanh.
   - Áp `ReLU` giữa các lớp ẩn, chia `logits[k] / temperature`, trừ `max_logit` trước khi `exp()` (numerical stability chống NaN/Inf).
3. **Viết `glyph_recognizer.gd` (~115 dòng):**
   - Cung cấp API sạch cho `CastOverlay` & `CombatController`:
     - `load_default_model() -> bool`
     - `predict(points: PackedVector2Array) -> Dictionary`
     - `evaluate_target(points: PackedVector2Array, target_id: StringName, min_conf: float) -> Dictionary`
   - Đo thời gian bằng `Time.get_ticks_usec()` để theo dõi chính xác tới micro-giây.
4. **Viết `tools/ml/test_godot_parity.gd` (~85 dòng):**
   - Kế thừa `SceneTree` (chạy không cần mở GUI: `godot_console --headless --path . --script tools/ml/test_godot_parity.gd`).
   - Duyệt toàn bộ **`85` mẫu** (5 mẫu/lớp cho 17 lớp) trong `parity_vectors.json`, kiểm tra `max_abs_diff < 1e-4` cho cả 17 lớp xác suất và `top1_match == 100%`.
   - In `avg_ms`, `p95_ms`, `max_ms` sau 200 lần lặp benchmark; trả exit code `1` nếu có bất kỳ mẫu nào sai lệch.

## Todo List
- [ ] Triển khai `glyph_feature_extractor.gd` (kèm resample 48 điểm & guard `EPS`)
- [ ] Triển khai `glyph_neural_net.gd` (weights phẳng + stable softmax)
- [ ] Triển khai `glyph_recognizer.gd` (sanity filter + API đánh giá)
- [ ] Viết và chạy `tools/ml/test_godot_parity.gd` qua Godot 4.8 headless
- [ ] Xác nhận parity `< 1e-4` và benchmark `< 5ms`

## Success Criteria
- `test_godot_parity.gd` thoát với **exit code `0`**.
- `max_abs_diff` giữa GDScript và PyTorch **`< 1e-4`** trên toàn bộ 50 vector.
- `top1_match = 85/85`.
- Thời gian suy luận trung bình trên PC `< 1.5ms` (dự trù Android tầm trung `< 4ms`).
- Mọi script trong `scripts/ml/` đều `< 200 dòng` và 0 cảnh báo parser Godot 4.8.

## Risk Assessment
| Rủi ro | Khả năng | Giảm thiểu |
|---|---|---|
| Lệch feature nhỏ giữa Python (`float64`) và GDScript (`float32`) | Trung bình | In so sánh từng index `0..263` trong `test_godot_parity.gd` khi phát hiện `diff > 1e-4` để bắt đúng dòng lệch |
| Android touch phát rất nhiều điểm làm lag `self_intersection_hint` | Trung bình | Luôn **resample tối đa 48 điểm** trước khi tính giao cắt và raster |
| File `glyph_model.json` không được đóng gói khi export APK | Cao (bẫy phổ biến!) | Thêm `*.json` vào `include_filter` trong `export_presets.cfg` hoặc kiểm chứng trực tiếp bằng APK Phase 03 |

## Security & Performance Considerations
- Xử lý graceful nếu file JSON lỗi/thiếu: log `push_error`, trả `rejected_reason = &"model_missing"` thay vì crash game.
- Không đọc đĩa mỗi lần dự đoán — chỉ nạp 1 lần lúc khởi tạo game.
- Chặn đầu vào tối đa `MAX_POINTS = 256` để tránh tình huống giữ ngón tay vẽ vòng tròn vô hạn gây tốn RAM/CPU.

## Next Steps
- Đạt Gate 2 (`exit=0`, parity `< 1e-4`, latency `< 5ms`) → chuyển sang [Phase 03](phase-03-drawing-cast-ux-and-combat-integration.md) để tích hợp vào màn chiến đấu và test thực tế trên điện thoại Android.
