# Phase 01: ML Pipeline, Dataset & Huấn luyện Mô hình AI

## Context Links
- Overview: [plan.md](plan.md)
- Research: [researcher-01-on-device-ai-glyph-recognition.md](research/researcher-01-on-device-ai-glyph-recognition.md)
- Scout: [scout-current-codebase.md](reports/scout-current-codebase.md)

## Overview
- **Ưu tiên:** Cao (nền tảng bắt buộc cho Phase 02–03)
- **Trạng thái:** Complete (16 lớp Tiny CNN: `circle, triangle, square, diamond, moon, lightning, hurricane, boomerang, star, digit_3, digit_8, letter_s, letter_m, letter_w, letter_u, junk`; đã bỏ `leaf`)
- **Ước lượng:** 4–6 ngày
- **Mục tiêu:** Xây dựng pipeline Python/PyTorch offline tự tải **10 hình Quick, Draw!** + **sinh vector 1 nét cho 6 chữ/số không lẫn hình (`3, 8, S, M, W, U`)** + `line`/`squiggle` cho `junk` → **17 lớp**, huấn luyện mô hình MLP `264 → 96 → 48 → 17` có Temperature Scaling, và xuất `resources/ml/glyph_model.json` kèm `tools/ml/parity_vectors.json` (`85` mẫu).

## Key Insights
- Máy đã cài sẵn `Python 3.14.3` với `torch`, `numpy`, `sklearn` → không cần GPU/cloud hay tải SDK nặng.
- **Google Quick, Draw!** (CC BY 4.0) cung cấp sẵn hàng trăm nghìn nét tay thật trên cảm ứng/chuột → không cần tự vẽ & gán nhãn từ đầu. Chỉ cần lọc `recognized == true` và `len(drawing) == 1` (1 nét liền).
- **Chú ý 1-stroke ratio:** Một số hình như `crown` hoặc `mountain` có thể có tỷ lệ vẽ 1 nét thấp hơn `circle`; script tải cần đọc streaming tới khi đủ `2,000` mẫu 1-nét hợp lệ (hoặc log cảnh báo để augment nhẹ / đổi sang hình khác nếu quá ít).
- Phải khóa công thức trích xuất **264 đặc trưng** thật đơn giản để Phase 02 port 1:1 sang GDScript với sai số `< 1e-4`.

## Requirements
### Chức năng (Functional)
- Tự tải streaming **12 file `.ndjson`** từ `https://storage.googleapis.com/quickdraw_dataset/full/simplified/<cat>.ndjson`:
  - 10 hình dễ vẽ: `circle`, `triangle`, `square`, `diamond`, `moon`, `lightning`, `hurricane`, `boomerang`, `leaf`, `star`.
  - Lớp âm `junk`: `line`, `squiggle` (+ nét cắt cụt `25%–55%` cuối từ 16 ấn chú).
- Tạo `tools/ml/glyph_chars.py` sinh **`2,000` mẫu vector 1 nét biến thiên cao** cho mỗi ký tự không lẫn hình: `digit_3` (`3`), `digit_8` (`8`), `letter_s` (`S`), `letter_m` (`M`), `letter_w` (`W`), `letter_u` (`U`).
- Train PyTorch MLP `264 → 96 → 48 → 17` với `label_smoothing=0.05`, early stopping theo macro-F1, và tối ưu `temperature` `T`.
- Xuất JSON trọng số (`< 250 KB`) và bộ **`85` vector kiểm thử parity** (`5` mẫu/lớp trong `tools/ml/parity_vectors.json`).
- Giữ `scenes/tools/glyph_collector.tscn` ở mức **tùy chọn (optional fine-tune)** khi muốn tinh chỉnh thêm nét ngón cái sau playtest.

### Phi chức năng (Non-Functional)
- Toàn bộ script Python chạy xong trong `< 3 phút` trên CPU.
- Cố định `random seed` (`42`) để tái lập 100% kết quả train.

## Architecture
```text
tools/ml/
├── download_quickdraw.py  # Tải streaming 17 file .ndjson + lọc 1 nét liền (2,000 mẫu/lớp)
├── augment.py             # Xoay ±20°, shear nhẹ, đảo chiều, tạo junk cắt cụt
├── features.py            # Chuẩn hóa bbox + raster 16x16 soft brush + 8 geom features
├── generate_dataset.py    # Xuất data/dataset.npz (train/val/test stratified 70/15/15)
├── train_glyph_net.py     # PyTorch MLP 264→96→48→16 + Temperature Scaling
├── evaluate_model.py      # Confusion matrix 16x16, Junk FAR, cặp hình dễ nhầm
└── export_weights.py      # Xuất resources/ml/glyph_model.json + parity_vectors.json (80)
```

### Schema `resources/ml/glyph_model.json`
```json
{
  "version": 4,
  "labels": [
    "circle", "triangle", "square", "diamond", "moon",
    "lightning", "hurricane", "boomerang", "leaf", "star",
    "digit_3", "digit_8", "letter_s", "letter_m", "letter_w", "letter_u", "junk"
  ],
  "input_dim": 264,
  "grid_size": 16,
  "geom_mean": [0.0, "... (8 floats)"],
  "geom_std":  [1.0, "... (8 floats)"],
  "temperature": 1.12,
  "layers": [
    { "in": 264, "out": 96, "weights": [[...]], "bias": [...] },
    { "in": 96,  "out": 48, "weights": [[...]], "bias": [...] },
    { "in": 48,  "out": 17, "weights": [[...]], "bias": [...] }
  ]
}
```

## Related Code Files
- **Tạo mới:** `tools/ml/*.py`, `scenes/tools/glyph_collector.tscn`, `scripts/tools/glyph_collector.gd`, `resources/ml/glyph_model.json`, `tools/ml/parity_vectors.json`.
- **Không sửa code gameplay** ở phase này (giữ ổn định Greybox hiện tại).
- Lưu ý: `tools/.gdignore` đã tồn tại nên Godot tự bỏ qua các file Python & dataset nặng trong `tools/ml/data/`.

## Implementation Steps
1. **Viết `tools/ml/shapes.py`:** định nghĩa đường cơ sở chuẩn hóa `[-1, 1]` cho đủ 7 hình:
   - `circle`: ellipse kín 36 điểm (`start_angle` ngẫu nhiên, độ lệch khép vòng `±15%`).
   - `triangle`: 3 đỉnh có thể bắt đầu từ bất kỳ đỉnh nào, bo nhẹ góc vẽ tay.
   - `v_shape`: chữ `∨` góc mở `45°–105°`, hai cánh lệch chiều dài `±20%`.
   - `s_curve`: đường cong chữ `S` (cubic Bezier / ghép 2 cung ngược dấu).
   - `lightning_z`: hình chữ `Z` 3 đoạn gãy góc nhọn rõ.
   - `infinity`: đường cong Lemniscate `∞` (`x = sin(t), y = sin(t)cos(t)`), biến thiên biên độ.
   - `star_5`: ngôi sao 5 cánh vẽ **1 nét liền** (6 đỉnh nối `0→2→4→1→3→0`), dung sai góc lệch nhẹ.
2. **Viết `tools/ml/augment.py`:**
   - Transform affine: xoay ngẫu nhiên `[-25°, +25°]`, shear `[-0.2, 0.2]`, scale X/Y độc lập `[0.75, 1.3]`.
   - Nhiễu vẽ tay: cộng sóng sin tần số thấp (mô phỏng cong tay) + Gaussian nhỏ theo từng điểm.
   - Đảo chiều điểm `pts[::-1]` với xác suất `50%` và resample `48–96` điểm giống tần số touch Android.
   - Bộ sinh `junk`: (a) đường thẳng/cung nhẹ, (b) cắt mất `25%–55%` cuối của 1 hình thật, (c) random walk/xoắn ốc nguệch ngoạc, (d) chữ `L`/`C`/`U`/`X` dễ nhầm.
3. **Viết `tools/ml/features.py`:**
   - Chuẩn hóa điểm về hộp `[0, 1]` có lề `12%` (giữ tỷ lệ `max_dim`).
   - Soft-brush raster `16×16`: mỗi đoạn `A→B` lấy mẫu mịn, cộng đóng góp `exp(-d² / (2*σ²))` với `σ = 0.85` (clamp `1.0`).
   - Tính đúng 8 đặc trưng hình học (dùng phép tính số học cơ bản để GDScript khớp tuyệt đối — ghi rõ hằng số epsilon `1e-6`).
4. **Tạo `scenes/tools/glyph_collector.tscn` + `scripts/tools/glyph_collector.gd`:**
   - Hiển thị tên hình cần vẽ + khung vuông giữa màn; lưu từng nét `[[x,y],...]` theo nhãn vào `user://human_glyphs.json`.
   - Tự thu tối thiểu **25–30 nét thật/lớp** (kể cả vẽ vội bằng ngón cái trên điện thoại và vẽ bậy `junk`), chép file về `tools/ml/data/human_glyphs.json`.
5. **Viết `generate_dataset.py`:** chia tập **stratified** (`70% train / 15% val / 15% test`); dữ liệu tay thật ưu tiên giữ riêng 1 phần làm `human_holdout` (không cho rò vào train) và phần còn lại nhân bản vừa phải (`5×`) để fine-tune.
6. **Viết `train_glyph_net.py`:**
   - Lưu `geom_mean`/`geom_std` tính **chỉ từ tập train** (tránh data leakage).
   - Huấn luyện MLP `264→64→32→8`, AdamW (`lr=2e-3`, `weight_decay=1e-4`), CosineAnnealingLR, 45–60 epochs, chọn checkpoint có `val_macro_f1` cao nhất.
   - Tối ưu `temperature` `T` bằng L-BFGS/grid search tối thiểu hóa NLL trên tập val.
7. **Viết `evaluate_model.py` & `export_weights.py`:**
   - In bảng confusion matrix, xác định cặp hình hay nhầm nhất (ví dụ `s_curve` vs `lightning_z`).
   - Round trọng số 5 chữ số thập phân (giảm dung lượng JSON mà giữ sai số `< 1e-4`).
   - Lưu `50` mẫu raw points + expected probabilities vào `tools/ml/parity_vectors.json` (gồm ít nhất 5 mẫu/lớp).

## Todo List
- [ ] Viết `tools/ml/download_quickdraw.py` tải streaming 12 file `.ndjson` & lọc 1-stroke
- [ ] Kiểm tra số lượng mẫu 1-nét thật đạt `≥ 1,500`/lớp
- [ ] Viết `tools/ml/glyph_chars.py` sinh vector 1 nét cho `3, 8, S, M, W, U`
- [ ] Tạo `tools/ml/features.py` (256 pixel + 8 geometric features) & `augment.py`
- [ ] Chạy `generate_dataset.py` + `train_glyph_net.py` (`264→96→48→17`) + calibration `T`
- [ ] Chạy `evaluate_model.py` đạt KPI & xuất `glyph_model.json` + `parity_vectors.json` (`85` vector)
- [ ] *(Tùy chọn)* Tạo `scenes/tools/glyph_collector.tscn` nếu cần fine-tune riêng nét vẽ ngón cái

## Success Criteria
- `test_accuracy >= 95.5%` trên 17 lớp holdout.
- `junk_false_accept_rate < 3%` tại ngưỡng `0.68`.
- `resources/ml/glyph_model.json` tồn tại, dung lượng `< 250 KB`, parse JSON hợp lệ.
- `tools/ml/parity_vectors.json` có đủ **`85`** vector kiểm thử (`5` mẫu/lớp).

## Risk Assessment
| Rủi ro | Khả năng | Giảm thiểu |
|---|---|---|
| `s_curve` (`S`) và `lightning_z` (`Z`) dễ nhầm nhau khi vẽ vội | Cao | Dựa mạnh vào `corner_count_norm` và độ mượt góc ngoặt; tăng thêm mẫu khó (hard negative mining) giữa 2 lớp này |
| Domain gap: train ảnh tổng hợp đẹp nhưng ngón cái vẽ méo | Cao | Bắt buộc trộn `human_glyphs.json` vào fine-tune & tiếp tục thu thêm ở Phase 06 |
| `star_5` vẽ không khép kín góc bị phân loại thành `junk` | Trung bình | Cho phép độ hở khép vòng tối đa `25%` đường chéo bbox khi augment `star_5` |
| File `tools/ml/data/` lỡ commit vào Git | Thấp | Thêm `tools/ml/data/` và `*.pt`/`*.npz` vào `.gitignore` |

## Security & Performance Considerations
- Không lưu dữ liệu cá nhân trong `human_glyphs.json` (chỉ chứa tọa độ `[x,y]` và tên lớp hình).
- Chỉ export `glyph_model.json` vào `.apk`, tuyệt đối không đóng gói Python script hay file dataset vào build Android.
- Trọng số MLP `< 100 KB` nén thêm trong APK hầu như không ảnh hưởng kích thước app (`~53 MB`).

## Next Steps
- Sau khi hoàn thành & vượt Gate 1 (`evaluate_model.py`), chuyển sang [Phase 02](phase-02-godot-on-device-inference.md) để viết engine suy luận thuần GDScript và đối chiếu parity `< 1e-4`.
