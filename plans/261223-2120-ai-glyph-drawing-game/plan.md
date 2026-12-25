---
title: "Glyphcast — Kế hoạch Vẽ Hình, Chữ & Số + AI On-Device (17 Lớp)"
description: "10 hình dễ vẽ (Quick, Draw!) + 6 chữ/số 1 nét không lẫn hình + lớp junk, AI offline GDScript"
status: planned
priority: high
effort: "8 tuần (solo dev ngoài giờ)"
branch: main
tags: [godot4, android, ai-ml, quickdraw, multi-hero, glyph-drawing]
created: 2026-12-23
---

# Glyphcast — Plan Xây Dựng (10 Hình + 6 Chữ/Số + Đa Nhân Vật)

## Mục tiêu & Quyết định kiến trúc
- **Nguyên tắc:** Hình đơn giản vẽ 1 nét (`0.5–1.2s`), **gắn trực quan với chiêu thức**; bổ sung chữ/số **1 nét đã lọc bỏ toàn bộ ký tự dễ lẫn hình**.
- **AI On-Device (100% offline):** MLP thuần GDScript **`264 → 96 → 48 → 17`** (~126 KB, `30,768 MACs`, `< 4ms`, `0` plugin C++/Gradle). Huấn luyện PyTorch từ **Google Quick, Draw!** (10 hình + `junk`) + **vector 1 nét biến thiên cao** (6 chữ/số). Xem [researcher-01](research/researcher-01-on-device-ai-glyph-recognition.md) & [scout-current-codebase](reports/scout-current-codebase.md).
- **Đa Nhân Vật (`HeroData` `.tres`):** Mỗi tướng chọn chiêu từ kho **16 ấn chú AI sẵn có** → thêm tướng mới **không cần train lại AI**.
- **Luật thưởng–phạt:** `PERFECT!` (`conf ≥ 0.88`, `> 50%` giờ, `0` lỗi → `+20%` hiệu quả & `+1 Ngọc Ấn`), `SUCCESS` (`conf ≥ 0.68`), **1 lần Nứt Ấn** (`-0.4s`) cho chiêu mạnh (`lightning`, `hurricane`, `star`, `8`, `M`, `W`), `FIZZLE` (`50% CD`, hoàn `50% Mana`).

## Kho 16 Ấn chú (10 hình + 6 chữ/số) + `junk` (17 lớp)
| Nhóm | Ký hiệu / File nguồn | Gợi ý chiêu thức |
|---|---|---|
| **10 Hình (Quick, Draw! HTTP 200)** | `circle` (`○`), `triangle` (`△`), `square` (`□`), `diamond` (`◇`), `moon` (`☾`), `lightning` (`⚡`), `hurricane` (`@`), `boomerang` (`🪃`), `leaf` (`🍃`), `star` (`☆`) | Khiên, Cầu Lửa, Tường Đá, Búa Phá Giáp, Trảm Nguyệt, Chuỗi Sét, Lốc Xoáy, Phi Tiêu, Hồi Máu, `GLYPH CLASH!` |
| **2 Số (vector 1 nét)** | **`3`** (`digit_3`), **`8`** (`digit_8`) | Liên Hoàn 3 Đòn, Vô Cực / Hồi Năng Lượng |
| **4 Chữ (vector 1 nét)** | **`S`** (`letter_s`), **`M`** (`letter_m`), **`W`** (`letter_w`), **`U`** (`letter_u`) | Sóng Âm/Rắn Độc, Khiên Phản (`M`/Shield), Sóng Nước/Gió (`W`), Hút Quái/Tụ Lực (`U`) |
| **Lớp âm (`junk`)** | `line` + `squiggle` + nét cắt cụt | Từ chối vẽ bậy (`FAR < 2%`) |

> **Đã loại bỏ để tránh nhầm lẫn:** `O, 0, Q, D` (lẫn `○`), `C` (lẫn `☾`), `Z, 2, 7` (lẫn `⚡`/`🪃`), `V, L` (lẫn `🪃`), `A, 4` (lẫn `△`/`◇`), `I, l, 1` (lẫn nét gạch `junk`), `6, 9, e, a, G` (lẫn `@`), và chữ đa nét (`E, F, H, K, T, X`).

## Lộ trình 6 Phase
| Phase | Nội dung chính | Thời lượng | Trạng thái |
|---|---|---|---|
| [Phase 01](phase-01-ml-pipeline-and-dataset.md) | Quick, Draw! + MNIST (`3, 8`) + `S/M/W/U`, train Tiny CNN `16` lớp, xuất `glyph_model.json` (`178.3 KB`) | 3–5 ngày | Complete |
| [Phase 02](phase-02-godot-on-device-inference.md) | Engine suy luận Tiny CNN thuần GDScript, parity `80/80` (`2.6e-6`), `avg 1.85 ms`, `evaluate_target()` | 3 ngày | Complete |
| [Phase 03](phase-03-drawing-cast-ux-and-combat-integration.md) | `SkillData`, `GlyphDrawCanvas`, Ghost Stencil, build APK (`glyph_model.json` verified) | 5–6 ngày | Ready to Playtest |
| [Phase 04](phase-04-content-10-stages-and-meta-progression.md) | 10 màn, Boss cuối, 18 thẻ, **`HeroData` 3 tướng**, Sảnh nâng cấp, SaveManager, Story 10 tầng | 1.5–2 tuần | Complete |
| [Phase 05](phase-05-pixel-art-16x16-audio-and-juice.md) | Pixel Art `16×16` (22 PNG), shader `hit_flash`, sàn đá + đuốc, icon app, APK `53.28 MB` | 1.5–2 tuần | Complete |
| [Phase 06](phase-06-monetization-android-testing-and-launch.md) | Billing/Ads (Gradle), Closed Test 12 testers/14 ngày, retrain AI v2, ASO & Release `.aab` | 2 tuần | Planned |

## Cổng kiểm chứng (Go/No-Go Gates)
1. **Sau Phase 01:** `Top-1 ≥ 95.5%` (17 lớp), `Junk FAR < 3%`, kiểm tra riêng confusion `S vs lightning`, `U vs moon`, `3 vs moon`.
2. **Sau Phase 02:** Sai số GDScript vs PyTorch `< 1e-4`, suy luận `< 4ms`.
3. **Sau Phase 03 (quan trọng nhất):** Test ngón cái trên Android thật đạt **`≥ 93%`** trước khi mở rộng 10 màn, đa tướng & Pixel Art.
