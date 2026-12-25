# Research: AI On-Device Nhận Dạng Hình Vẽ trên Mobile (Godot 4)

## 1. Bối cảnh & Yêu cầu
- Game **Glyphcast** (Android, Godot 4.8, 9:16 chơi 1 tay) chuyển cơ chế tung chiêu sang **vẽ 1 nét hình Ấn chú đơn giản + chữ/số không lẫn hình** trong slow-mo (`Engine.time_scale = 0.15`), hỗ trợ **đa nhân vật (`HeroData`)** dùng chung kho **16 ấn chú** để thêm tướng mới không phải train lại AI.
- Bắt buộc **100% offline**, độ trễ **< 5ms** trên Android tầm trung, không đòi quyền mạng, không dùng Cloud API.
- Nhận diện tốt nét lệch/xoay/vẽ ngược chiều **và từ chối vẽ bậy (`junk`)**.

## 2. So sánh 3 phương án kiến trúc

| Tiêu chí | A. Pure-GDScript Tiny MLP + Geometric Invariants (**CHỌN**) | B. TFLite / LiteRT Plugin (C++/Gradle) | C. Thuật toán mẫu `$1` / `$P` Recognizer |
|---|---|---|---|
| **Có dùng AI/ML học từ dữ liệu thật?** | **Có** (PyTorch train + Temperature Scaling) | Có | Không (chỉ so khớp template cứng) |
| **Chống vẽ bậy (`junk` class)** | **Tốt** (học trực tiếp từ `line` + `squiggle` + nét cụt) | Tốt | Yếu (dễ nhận nhầm hình xấu) |
| **Độ trễ suy luận (Android)** | **~2–4ms** (`30,768 MACs`) | ~2–8ms (+ overhead JNI) | ~1–2ms |
| **Dung lượng model** | **~126 KB** (`resources/ml/glyph_model.json`) | ~500 KB–4 MB (+ binary `.so`) | ~10 KB |
| **Rủi ro build Godot 4.8 Android** | **Bằng 0** (0 plugin, 0 C++, 0 Gradle conflict) | Cao (khớp ABI Godot 4.8) | Bằng 0 |
| **Parity PC ↔ Android** | **Tuyệt đối** (cùng 1 code GDScript) | Có thể lệch ABI/quantization | Tuyệt đối |
| **Khả năng mở rộng** | Tốt cho **10–25 lớp hình 1 nét** | Tốt hơn khi >30–100 lớp | Kém khi >10 lớp gần giống |

**Quyết định:** Chọn **Phương án A**, bọc sau interface `GlyphRecognizer` để có thể thay backend ở bản sau mà không chạm code combat.

## 3. Thiết kế đầu vào 264 đặc trưng (Hybrid Features)

### 3.1. `16×16 = 256` Rasterized Soft Bitmap (Bất biến thứ tự nét)
1. **Resample & BBox Normalize:** Đưa `PackedVector2Array` của 1 nét vẽ về khung vuông lề `12%` (giữ tỷ lệ, căn giữa; `aspect_ratio` giữ riêng trong vector hình học).
2. **Anti-aliased Soft Brush:** Vẽ đoạn nối lên lưới `16×16` với kernel mềm (`σ ≈ 0.85`), clamp `[0.0, 1.0]`.
3. **Ưu điểm:** Bất biến hoàn toàn với điểm bắt đầu và chiều vẽ (thuận/ngược kim đồng hồ).

### 3.2. `8` Đặc trưng Hình học Bất biến
| # | Tên đặc trưng | Mục đích phân biệt |
|---|---|---|
| 0 | `aspect_ratio` (`w / max(w, h)`) | Tách `hourglass` (dọc) vs `bowtie` (ngang) vs `circle` (tròn) |
| 1 | `closed_loop_dist` (khoảng cách đầu–cuối / đường chéo) | Tách hình khép (`○`, `△`, `□`, `◇`, `☆`) vs hình hở (`☾`, `⚡`, `⛰`) |
| 2 | `path_length_ratio` (tổng dài nét / đường chéo) | Tách `hurricane` / `star` (rất dài) vs `boomerang` / nét thẳng (ngắn) |
| 3 | `fill_density` (tổng pixel sáng / `256`) | Phát hiện nguệch ngoạc tô đặc (`junk`) |
| 4 | `corner_count_norm` (số góc ngoặt > 45° / 10) | Tách `crown`, `star`, `lightning`, `mountain` khỏi `circle`, `moon` |
| 5 | `turning_angle_sum` (tổng `|Δθ|` chuẩn hóa) | Tách `hurricane` / `star` khỏi nét thẳng (`≈ 0`) |
| 6 | `bbox_area_ratio` (cạnh ngắn / cạnh dài) | Nhận diện đường gạch siêu dẹt (`line` → `junk`) |
| 7 | `self_intersection_hint` (số giao cắt đoạn chuẩn hóa) | Tách `hourglass` / `bowtie` (1 cắt), `star` (5 cắt) khỏi hình không cắt |

> **Z-score** chỉ áp cho 8 đặc trưng hình học (lưu `geom_mean[8]`, `geom_std[8]` trong JSON). 256 pixel giữ `[0, 1]`.

## 4. Kiến trúc mạng & Calibration (17 lớp)
- **MLP:** `Linear(264 → 96) → ReLU → Dropout(0.15) → Linear(96 → 48) → ReLU → Linear(48 → 17) → Logits`
- **Số phép tính & tham số:**
  - `264×96 + 96×48 + 48×17 = 25,344 + 4,608 + 816 = 30,768 MACs`
  - Tổng tham số (gồm bias): `30,929` float32 (**~126 KB** JSON/binary nhẹ).
- **Loss & Huấn luyện:** `CrossEntropyLoss(label_smoothing=0.05)` + AdamW (`lr=2e-3`, cosine decay), early stopping theo validation macro-F1.
- **Temperature Scaling (`T`):** tối ưu `T > 0` trên tập validation để `softmax(logits / T)` phản ánh đúng xác suất thực tế.

## 5. Nguồn dữ liệu: Quick, Draw! + Vector 1 nét chữ/số
- **10 hình từ Google Quick, Draw! (CC BY 4.0, HTTP 200):** `circle`, `triangle`, `square`, `diamond`, `moon`, `lightning`, `hurricane`, `boomerang`, `leaf`, `star`. Lọc `recognized == true` & `len(drawing) == 1` (`2,000` mẫu/lớp).
- **6 chữ/số 1 nét không lẫn hình:** `digit_3` (`3`), `digit_8` (`8`), `letter_s` (`S`), `letter_m` (`M`), `letter_w` (`W`), `letter_u` (`U`). Sinh dưới dạng **đường vector 1 nét biến thiên cao** (thay vì bitmap EMNIST) để khớp 100% với **8 đặc trưng hình học vector** ở runtime!
- **Lớp âm `junk`:** `line.ndjson` + `squiggle.ndjson` + nét cắt cụt `25%–55%` cuối từ 16 ấn chú.
- **Loại trừ rõ ràng:** `O, 0, Q, D` (lẫn `circle`), `C` (lẫn `moon`), `Z, 2, 7` (lẫn `lightning`/`boomerang`), `V, L` (lẫn `boomerang`), `A, 4` (lẫn `triangle`/`diamond`), `I, l, 1` (lẫn `junk`), `6, 9, e, a, G` (lẫn `hurricane`).
- **Fine-tune tay thật (tùy chọn):** bổ sung 20–30 nét cho `3, 8, S, M, W, U` qua `glyph_collector.tscn` nếu playtest Android thấy cần tăng độ nhạy.

## 6. Bộ chỉ số KPI nghiệm thu AI (17 lớp)
| Chỉ số | Mục tiêu MVP | Mục tiêu Production |
|---|---|---|
| Top-1 Accuracy (test holdout 17 lớp) | `≥ 95.5%` | `≥ 97.5%` |
| Human Thumb Recall (chơi trên Android) | `≥ 93%` | `≥ 96.5%` |
| **Junk False Accept Rate (vẽ bậy vẫn ăn)** | `< 3%` | `< 2%` |
| Parity xác suất `PyTorch vs GDScript` | `< 1e-4` | `< 1e-4` |
| Latency suy luận trung bình (Android) | `< 4 ms` | `< 2.5 ms` |
