# Glyphcast ML Pipeline (`tools/ml/`)

Pipeline Python/PyTorch offline huấn luyện **Tiny CNN 16 lớp** (`1×16×16 → Conv(10,3×3) → MaxPool2 → FC(490→48→17→16)`) chạy thuần GDScript trong Godot 4.8.

## Quy trình đang dùng (Active)
```powershell
python tools/ml/generate_unified_dataset.py   # Quick, Draw! (9 hình + junk) + MNIST (3, 8) + S/M/W/U + human_glyphs.json
python tools/ml/train_cnn.py                  # Huấn luyện Tiny CNN & xuất resources/ml/glyph_model.json + parity_vectors.json
```

## Kiểm thử parity & tốc độ trong Godot 4.8
```powershell
godot_console --headless --path . --script res://tools/ml/test_godot_parity.gd
```

## Test trực tiếp bằng cửa sổ vẽ (kèm nút Lưu mẫu & Ghost Stencil)
```powershell
.\tools\test-ai.ps1
```
Các nét lưu từ nút **`Lưu`** được ghi vào `tools/ml/data/human_glyphs.json` và tự động được ưu tiên `4×` trọng số khi chạy lại `generate_unified_dataset.py` + `train_cnn.py`.
