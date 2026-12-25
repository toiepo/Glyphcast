# Phase 03: Trải nghiệm Vẽ Chiêu (Drawing Cast UX) & Tích hợp Combat

## Context Links
- Overview: [plan.md](plan.md)
- Phase trước: [phase-02-godot-on-device-inference.md](phase-02-godot-on-device-inference.md)
- Scout: [scout-current-codebase.md](reports/scout-current-codebase.md)

## Overview
- **Ưu tiên:** Cao (**Cổng Go/No-Go quan trọng nhất toàn dự án**)
- **Trạng thái:** Ready to Playtest (Code + Smoke Test + APK `53.11 MB` hoàn tất; đã xác nhận `assets/resources/ml/glyph_model.json` 182,581 bytes nằm trong APK)
- **Ước lượng:** 5–7 ngày
- **Mục tiêu:** Thay thế hoàn toàn cơ chế vuốt mũi tên bằng **vẽ 1 nét hình Ấn chú** trong slow-mo, hiển thị bóng mờ nét đứt (Ghost Stencil) + `%` độ tin cậy AI + Nứt Ấn vẽ lại (`-0.4s`), rồi **build APK test bằng ngón cái trên điện thoại Android thật** (vẫn giữ đồ họa Greybox hình hộp).

## Key Insights
- Đừng ép người chơi tự đoán hình cần vẽ khi đang gấp: **Ghost Stencil** (bóng mờ nét đứt + chấm sáng trượt theo hướng vẽ gợi ý) giúp giảm 80% tỷ lệ vẽ sai ở 10 phút đầu mà vẫn giữ nguyên cảm giác "vẽ bùa tung chiêu".
- Đánh giá AI **ngay khi người chơi nhấc ngón tay** (`touch.pressed == false`) tạo nhịp phản hồi tức thì cực đã (không phải chờ hết giờ).
- **Chốt `OVERCHARGE` mới:** Parry thành công → trong `3.5s`, `Cầu Lửa (△)` được **nới ngưỡng AI `-0.15`** (tức `0.53` thay vì `0.68`, vẽ vội méo vẫn nổ!) + **`+30%` bán kính** + **`+20%` sát thương**.

## Requirements
### Chức năng (Functional)
- `SkillData` chuyển từ `combo: PackedInt32Array` sang `shape_id`, `guide_points: PackedVector2Array`, `min_confidence`, `perfect_confidence`, `allow_grace_retry`.
- `GlyphDrawCanvas` bắt 1 nét vẽ liên tục, né biên `16 logical px` hai bên (chống Android Back gesture), khóa đa điểm (`touch_id`), giới hạn `256` điểm, vẽ vệt mực phát sáng theo màu nguyên tố.
- Hỗ trợ đủ 4 kết quả chấm điểm của AI:
  - **`PERFECT!`:** đúng `shape_id`, `target_prob >= perfect_confidence`, thời gian còn `> 50%`, `errors_used == 0` → `+20%` hiệu quả & `+1 Ngọc Ấn`.
  - **`SUCCESS`:** đúng `shape_id`, `target_prob >= effective_min_conf` → `100%` hiệu quả.
  - **`GRACE CRACK` (Nứt Ấn — chỉ cho `Z`, `∞`, `☆`):** vẽ sai lần 1 khi `grace_left > 0` → xóa nét vẽ sai, trừ `0.4s`, rung cảnh báo, hiện *"LỆCH HÌNH! VẼ LẠI (-0.4s)"* và cho vẽ lại 1 lần (mất quyền `PERFECT!`).
  - **`FIZZLE` (Xịt chiêu):** vẽ sai khi hết Nứt Ấn hoặc hết giờ → thoát tối ngay, **`50% CD`**, **hoàn `50% Mana`**, mất 1 Ngọc Ấn.
- `BossWarden` ở `< 50% HP` kích hoạt **`GLYPH CLASH!`** với hình **`star_5` (`☆`)**, `2.8s`, 1 lần Nứt Ấn.
- Giữ nguyên **100%** safety guard `exit_cast_mode()` (chống kẹt `Engine.time_scale` khi bấm Home / cuộc gọi / chết).

### Phi chức năng (Non-Functional)
- Giữ mọi file `.gd` chỉnh sửa **`< 200 dòng`** (tách helper nếu `combat_controller.gd` dài quá).
- Tương thích song song cảm ứng Android và kéo chuột PC (`emulate_touch_from_mouse=true`).
- Không có nút hủy miễn phí khi đã bấm gồng chiêu.

## Architecture
```text
[Chạm nút Skill]
  → CombatController: ngắt FloatingJoystick + tween time_scale 1.0→0.15 (0.07s) + Low-Pass 800Hz
  → CastOverlay: hiện Ghost Stencil + timer thực (Time.get_ticks_msec()) + Grace Pip
  → GlyphDrawCanvas: ghi nét vẽ 1 ngón, phát stroke_finished(points) khi nhấc tay
  → GlyphRecognizer: trích 264 đặc trưng + MLP forward (<5ms)
  → Đúng hình? ── YES → PERFECT / SUCCESS → exit_cast_mode() → SkillExecutor
               └─ NO  → grace_left > 0? ── YES → trừ 0.4s, xóa nét, vẽ lại
                                         └─ NO  → FIZZLE (50% CD, hoàn 50% Mana)
```

## Related Code Files
- **Tạo mới:**
  - `scripts/input/glyph_draw_canvas.gd`
  - `scripts/input/glyph_guide_library.gd` (chứa tọa độ nét mẫu `0..1` cho 7 hình để vẽ Ghost Stencil & mini icon trên SkillBar)
  - `scripts/combat/cast_session_timer.gd` (tách timer thực + logic Nứt Ấn ra khỏi `combat_controller.gd` để giữ `< 200 dòng`)
- **Sửa đổi:**
  - `scripts/resources/skill_data.gd` & 6 file `resources/skills/*.tres`
  - `autoload/event_bus.gd` (thêm `glyph_evaluated(shape_id, confidence, result)`)
  - `scripts/ui/cast_overlay.gd`
  - `scripts/ui/skill_bar.gd` (vẽ mini icon 7 hình thay text mũi tên)
  - `scripts/combat/combat_controller.gd` (cập nhật `OVERCHARGE` nới ngưỡng `-0.15` & kết nối `GlyphDrawCanvas`)
  - `scripts/entities/boss_warden.gd` (`star_5` Clash)
  - `scenes/main/combat_scene.tscn` (thay node `SwipeDetector` bằng `GlyphDrawCanvas`)
  - `export_presets.cfg` (thêm `include_filter="*.json"` để chắc chắn `glyph_model.json` nằm trong APK!)
- **Ngừng dùng / Xóa sau khi ổn định:** `scripts/input/swipe_detector.gd`, `scripts/input/combo_matcher.gd`.

## Implementation Steps
1. **Refactor `SkillData` + tạo `glyph_guide_library.gd`:** cập nhật 6 file `.tres` theo bảng hình ở [plan.md](plan.md). Thêm helper `get_guide_polyline(shape_id, rect)` dùng chung cho cả `CastOverlay` và `SkillBar` (DRY).
2. **Viết `glyph_draw_canvas.gd` (~135 dòng):**
   - Dùng `Line2D` lõi trắng + `Line2D` viền glow màu nguyên tố.
   - Bỏ qua điểm bắt đầu trong `16 px` sát 2 mép trái/phải.
   - Lọc trùng điểm quá gần (`dist < 2.5 px`) để giữ mảng gọn, cap `256` điểm.
   - Khi nhấc tay → `emit_signal("stroke_finished", _points)` và xóa nét (hoặc giữ mờ `0.2s` nếu muốn cho người chơi thấy mình vừa vẽ đẹp thế nào).
3. **Viết `cast_session_timer.gd` (~75 dòng):** đo deadline bằng `Time.get_ticks_msec()`, hỗ trợ `consume_grace_retry(penalty_ms=400)`, tự phát `timed_out` khi hết giờ.
4. **Nâng cấp `cast_overlay.gd` (~170 dòng):**
   - Vẽ **Ghost Stencil** nét đứt (`160×160` căn giữa màn hình) + 1 chấm sáng chạy tuần hoàn dọc theo đường dẫn để dạy tay ngay không cần đọc chữ.
   - Khi bị Nứt Ấn: rung ngang, chớp viền đỏ, vỡ biểu tượng Grace Pip, hiện badge `"{shape_thực} {xx}% — VẼ LẠI (-0.4s)"`.
   - Khi `PERFECT!` / `SUCCESS` / `FIZZLE`: bắn floating badge hiển thị **chính xác `% AI chấm`** (ví dụ `△ 94% PERFECT!`) — cực kỳ thỏa mãn và dễ debug khi test trên máy thật!
5. **Nâng cấp `skill_bar.gd`:** vẽ mini glyph bằng `_draw()` trong mỗi nút skill, hiện dấu `*` cho chiêu có Nứt Ấn (`Z`, `∞`), sáng vàng viền nút `Cầu Lửa` khi đang có `OVERCHARGE`.
6. **Cập nhật `combat_controller.gd` & `boss_warden.gd`:**
   - Khi `OVERCHARGE` bật: `effective_min_conf = maxf(0.45, skill.min_confidence - 0.15)`.
   - Giữ debug toggle nhỏ (chỉ bật trong build debug) để in log `shape, target_prob, predicted, ms` phục vụ cân bằng ngưỡng.
7. **Sửa `export_presets.cfg` (`include_filter="*.json"`) → Build & Test APK trên điện thoại Android thật!**
   - Kiểm tra 3 điều: (a) `glyph_model.json` nạp OK trong APK, (b) cảm giác vẽ 7 hình bằng ngón cái khi cầm 1 tay, (c) test bấm Home / nhận thông báo giữa lúc vẽ đảm bảo `time_scale` luôn về `1.0`.

## Todo List
- [ ] Cập nhật `SkillData`, 6 `.tres`, `EventBus`, tạo `glyph_guide_library.gd`
- [ ] Viết `glyph_draw_canvas.gd` và `cast_session_timer.gd`
- [ ] Nâng cấp `cast_overlay.gd` (Ghost Stencil + `% AI` + Nứt Ấn vẽ lại) và `skill_bar.gd`
- [ ] Cập nhật `combat_controller.gd`, `boss_warden.gd`, `combat_scene.tscn`
- [ ] Bổ sung `include_filter="*.json"` vào `export_presets.cfg`
- [ ] Chạy headless smoke test (`exit=0`) và build `.\tools\build-android.ps1`das
- [ ] **Go/No-Go Playtest trên điện thoại Android thật (≥ 50 lần vẽ mỗi hình)**

## Success Criteria
- Headless smoke test Godot 4.8 pass `exit=0`, 0 lỗi script/parse.
- File APK mới build thành công, nạp `glyph_model.json` thực tế không báo lỗi thiếu file.
- Trên điện thoại Android thật:
  - Tỷ lệ nhận đúng ý định cho 7 hình khi vẽ bằng ngón cái đạt **`≥ 92%`**.
  - Vẽ gạch thẳng/chấm nhẹ/nguệch ngoạc bị từ chối **`≥ 97%`**.
  - Không bao giờ kẹt `Engine.time_scale = 0.15` khi thoát app đột ngột.

## Risk Assessment
| Rủi ro | Khả năng | Giảm thiểu |
|---|---|---|
| Cầm 1 tay vẽ `∞` hoặc `☆` bằng ngón cái khó hơn chuột PC | Cao | Điều chỉnh `cast_time_sec` (tăng lên `2.6–3.0s` nếu cần) & hạ nhẹ `min_confidence` cho `star_5`, hoặc tăng thêm mẫu ngón cái thật rồi retrain |
| Người chơi cố tình vẽ quá nhanh rời khỏi khung Ghost Stencil | Trung bình | AI chuẩn hóa **khung bao (bbox)** nên vẽ **to hay nhỏ, lệch trái hay phải màn hình** đều nhận đúng! Chỉ cần giữ nét trong vùng né biên `16px` |
| Quên `include_filter="*.json"` làm APK crash khi nạp model | Cao | Ghi thẳng vào Todo + verify bằng cách giải nén kiểm tra `glyph_model.json` có trong APK (hoặc test trực tiếp trên máy thật) |

## Security & Performance Considerations
- Không lưu/gửi ảnh nét vẽ lên mạng trong bản release.
- Mọi thao tác vẽ (`_draw()`) giới hạn ≤ `256` đỉnh để duy trì ổn định 60 FPS khi gồng chiêu trên máy Android yếu.

## Next Steps
- Nếu Gate 3 (test ngón cái) đạt `≥ 92%`, khóa cơ chế gameplay và chuyển sang [Phase 04](phase-04-content-10-stages-and-meta-progression.md) để làm đủ 10 màn, Boss cuối & Meta-progression. Nếu dưới `92%`, quay lại Phase 01 bổ sung dữ liệu lỗi thực tế và retrain ngay trước khi mở rộng nội dung.
