# Glyphcast — Lộ trình 8 Tuần (Solo Dev Ngoài Giờ)

> Mục tiêu: phát hành **MVP v1.0** lên **Google Play** với chất lượng cảm giác tay xuất sắc, chạy mượt 60 FPS trên Android tầm trung.
> **Trạng thái hiện tại (2026-12-25):** Đã hoàn thiện **Glyphcast v2.0** trên Godot 4.8 (màn hình ngang `480×270`, 3 anh hùng, 12 kỹ năng độc bản, 15 sprite sheet VFX từ `patch-gg/pixelfx`, cốt truyện 10 tầng riêng theo từng tướng + Endless Abyss, menu 2 cột, Pause/Mute, smoke test 0 lỗi & APK Android ký sẵn).
> **Hạng mục còn lại cho Google Play:** Tích hợp `GodotGooglePlayBilling` / Ads (nếu bật kiếm tiền) và mở Closed Testing (12 testers / 14 ngày).

---

## Tổng quan 8 tuần

| Tuần | Mục tiêu chính | Kết quả bàn giao (Milestone) |
|---|---|---|
| **Tuần 1** | **Greybox Vertical Slice** | Project Godot 4 (`270×480`), `FloatingJoystick`, Auto-Attack, `CastOverlay` + `SwipeDetector` (Continuous Swipe) + `ComboMatcher` (Nứt Ấn) + `exit_cast_mode()` → **APK cài máy Android thật** |
| **Tuần 2** | **Combat Core & Data-Driven** | Hoàn thiện Custom Resource `.tres`, 6 chiêu thức + Smart Auto-Aim, `StatusComponent`, 3 phản ứng (`SHATTER`, `OVERCHARGE`, `OVERLOAD`), 5 loại quái cơ bản |
| **Tuần 3** | **Nội dung Màn chơi & Boss** | `WaveSpawner`, 10 màn chơi (`stage_01..10.tres`), Mini-Boss Màn 5 (`Iron Warden`), Final Boss Màn 10 (`Archlich Malakor`) + `GLYPH CLASH!`, 18 thẻ Roguelike & popup chọn thẻ |
| **Tuần 4** | **Meta-Progression & Endless** | Sảnh chính, nâng cấp 4 chỉ số, nâng cấp chiêu Lv 1–5, Loadout 4/6, `SaveManager` JSON atomic, chế độ `Endless Abyss`, FTUE Màn 1 không chữ |
| **Tuần 5** | **Pixel Art 16×16, Audio & Juice** | Thay thế toàn bộ greybox bằng sprite 16×16 (đúng texel consistency), `hit_flash.gdshader`, particle, SFX + Pitch Escalation + Audio Low-Pass Filter 800Hz + Haptic |
| **Tuần 6** | **Kiếm tiền & Closed Test sớm** | Tích hợp `GodotGooglePlayBilling` (Remove Ads) + Rewarded Ads (Revive, 2x Gold, Reroll), xuất `.aab` qua OpenJDK 17 + Android SDK → **Mở Closed Testing Google Play (12 testers / 14 ngày)** |
| **Tuần 7** | **Playtest, Tối ưu & Marketing** | Cân bằng số liệu từ log Closed Test, fix bug đa tỷ lệ (16:9 / 19.5:9 / 20:9), kiểm tra không kẹt slow-mo khi background/cuộc gọi, tối ưu 60 FPS, **quay 3–5 clip 15–30s** (TikTok/Shorts/Reels) |
| **Tuần 8** | **Hoàn tất Closed Test & Launch** | Đủ 14 ngày Closed Test, hoàn thiện trang Store + ASO (ảnh chụp, video, mô tả), nộp Production Release **v1.0** |

> **Lưu ý chính sách Google Play:** Tài khoản cá nhân mới bắt buộc **Closed Testing tối thiểu 12 testers trong 14 ngày liên tục** trước khi mở Production. Việc mở kênh test ngay **cuối Tuần 6** giúp bộ đếm 14 ngày chạy song song trong Tuần 7–8 mà không bị chờ rỗng.

---

## Chi tiết kiểm chứng cuối mỗi tuần

- **Check cuối Tuần 1 (GO / NO-GO):** Vuốt liên tục `← → ↑` và `↑ ↓ ↑ ↓` bằng 1 ngón cái có mượt và đạt >85% ý định không? Chuyển giao từ joystick → bấm skill → vuốt → thả tay có bị khựng hoặc kẹt `time_scale` không? (Sửa dứt điểm trước khi làm Tuần 2.)
- **Check cuối Tuần 3:** Chơi thông suốt Màn 1 → 10 bằng greybox; kiểm chứng mỗi màn có nhịp 60–90s và không thể spam 1 chiêu thắng mọi màn.
- **Check cuối Tuần 5:** Quay thử 1 clip 20 giây cảnh `Sóng Băng → Búa (SHATTER)` và `GLYPH CLASH!`; nếu nhìn chưa "đã" thì tinh chỉnh Hitstop/SFX ngay.
- **Check cuối Tuần 7:** Test thực tế ≥ 2 thiết bị Android (1 màn 20:9 có notch + 1 máy cấu hình thấp), test bấm Home/khóa màn/nhận cuộc gọi giữa lúc `CASTING` đảm bảo `Engine.time_scale` luôn về `1.0`.

---

## Cut-line (Hạng mục có thể cắt/đẩy sang v1.1 nếu trễ tiến độ)

1. **Có thể giản lược trong v1.0:**
   - Giảm từ 18 thẻ Roguelike xuống 12 thẻ tinh gọn nhất.
   - `Crimson Siphon` (chiêu 6) có thể để cập nhật bản vá v1.0.1 nếu animation quá gấp, miễn giữ tối thiểu 5 chiêu.
   - Rút gọn biến thể hiệu ứng ánh sáng nền hầm ngục (1 bảng màu chính cho Chương 1).
2. **TUYỆT ĐỐI KHÔNG CẮT (bản sắc cốt lõi):**
   - `FloatingJoystick` + `Auto-Attack` + `Smart Auto-Aim`.
   - Slow-mo `SwipeDetector` (Continuous Swipe) + luật **1 lần Nứt Ấn** cho chuỗi ≥ 4.
   - `exit_cast_mode()` chống kẹt slow-mo trên Android.
   - 3 phản ứng cộng hưởng + `GLYPH CLASH!` ở Boss Màn 10.
   - Audio Low-Pass Filter + Pitch Escalation + Hitstop.

---

## Rủi ro chính & Phương án dự phòng

| Rủi ro | Mức độ | Giảm thiểu |
|---|---|---|
| Cử chỉ vuốt sát mép kích hoạt Back của Android | Cao | Loại vùng `16 logical px` ở 2 biên trong `SwipeDetector` + đặt cụm mũi tên ở giữa |
| Kẹt `Engine.time_scale = 0.15` khi thoát app đột ngột | Cao | Mọi lối thoát & `NOTIFICATION_APPLICATION_PAUSED` bắt buộc gọi `exit_cast_mode()` |
| Thiếu asset Pixel Art đúng chuẩn 16×16 làm chậm tiến độ | Trung bình | Tận dụng gói dungeon CC0/thương mại nhẹ đúng lưới 16×16 để tái phối màu đồng bộ |
| Chậm tuyển đủ 12 testers cho Google Play | Trung bình | Chuẩn bị nhóm bạn bè + cộng đồng indie/Godot ngay từ Tuần 5 trước khi mở Closed Test Tuần 6 |
| Trượt ngón cái giữa các nút skill & joystick | Trung bình | Chốt khoảng đệm rõ ràng giữa `arena_touch_rect` và `skill_bar`, test kỹ trên máy thật Tuần 1 |
