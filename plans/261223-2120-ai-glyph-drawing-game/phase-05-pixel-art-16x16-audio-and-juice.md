# Phase 05: Pixel Art 16×16, VFX Mực Vẽ, Audio & Game Feel

## Context Links
- Overview: [plan.md](plan.md)
- Phase trước: [phase-04-content-10-stages-and-meta-progression.md](phase-04-content-10-stages-and-meta-progression.md)
- Quy chuẩn đồ họa & Juice: [design-guidelines.md](../../docs/design-guidelines.md)

## Overview
- **Ưu tiên:** Trung bình – Cao
- **Trạng thái:** Complete (22 sprite/tile/icon 16×16, `hit_flash.gdshader`, APK landscape `53.28 MB` đã ký sạch)
- **Ước lượng:** 1.5–2 tuần
- **Mục tiêu:** Thay thế toàn bộ hình hộp Greybox bằng **Pixel Art lưới 16×16** đồng nhất texel trên viewport `270×480`, nâng cấp hiệu ứng mực vẽ nguyên tố theo nét tay AI, SFX thật + nhạc nền + Low-Pass Filter `800Hz`, Haptic chuẩn, icon app và khóa ổn định **60 FPS** trên Android tầm trung.

## Key Insights
- Khoảnh khắc **"đắt tiền" nhất để làm clip TikTok/Shorts** là lúc người chơi vẽ xong hình `△`/`Z`/`☆` → nét mực phát sáng tan thành hạt nguyên tố → chớp trắng → màn tối mở bung → nổ quét cả đàn quái kèm Hitstop & âm trầm bùng nổ.
- Để tiết kiệm công vẽ cho solo dev: dùng bảng màu 4 tầng tương phản cao + shader `hit_flash.gdshader` (`0.08s`) thay vì vẽ frame bị đánh; giới hạn animation `Idle 2–4f`, `Walk 4f`, `Cast 2f`.

## Requirements
### Chức năng (Functional)
- **Bộ sprite Pixel Art 16×16 chuẩn texel** (không scale lẻ):
  - Tile sàn & tường hầm ngục `16×16` (`TileMapLayer` + 4–6 biến thể nứt nhẹ).
  - Nhân vật `16×16`, `Goblin` / `Sniper` / `Bomber` `16×16`, `Shielder` / `Hex Weaver` `16×24`, `Iron Warden` `32×32`, `Archlich Malakor` `32×48`.
  - Icon ứng dụng Android (`192×192`, adaptive foreground/background `432×432`) hết cảnh báo `No project icon specified`.
- **Shader & VFX:**
  - `assets/shaders/hit_flash.gdshader` (nháy trắng khi nhận sát thương).
  - `assets/shaders/cast_vignette.gdshader` (viền tối sâu + gợn năng lượng màu nguyên tố khi gồng chiêu).
  - **Vệt mực vẽ thông minh:** `GlyphDrawCanvas` thêm particle tia lửa / bông tuyết / tia điện bám theo ngón tay; khi AI chấm `PERFECT!`, đường nét vẽ **phóng to vỡ thành hạt sáng** trước khi tung chiêu!
  - Đổ bóng tiếp đất (oval tối) dưới chân mọi thực thể + particle vuông khi quái chết.
- **Audio:** thay `ProceduralSfx` bằng SFX thật (hút khí slow-mo, khắc mực, đá nứt `GRACE CRACK`, chuông `PERFECT!`, vỡ băng `SHATTER`, sét nổ `OVERLOAD`, kính vỡ `GLYPH CLASH!`, xịt chiêu), 2 track BGM (Sảnh chính & Đấu trường), điều khiển **Low-Pass Filter `800Hz`** và nút bật/tắt SFX/BGM/Haptics trong Settings.
- **Font Pixel hỗ trợ đầy đủ dấu tiếng Việt** (tránh lỗi font vuông trên Android).

### Phi chức năng (Non-Functional)
- Khóa ổn định **60 FPS** khi có ≥ 25 quái + nhiều VFX trên Android tầm trung.
- Giới hạn floating text đồng thời `≤ 20`, dùng object pooling nếu tạo particle nhiều.

## Related Code Files
- **Tạo mới:** `assets/sprites/**`, `assets/shaders/hit_flash.gdshader`, `assets/shaders/cast_vignette.gdshader`, `assets/audio/sfx/**`, `assets/audio/bgm/**`, `assets/fonts/**`, `autoload/audio_manager.gd`, `scripts/ui/settings_panel.gd`.
- **Sửa đổi:** `project.godot` (gắn app icon & font theme mặc định), `export_presets.cfg` (gắn adaptive icon), `scripts/entities/*.gd` (thay `_draw()` box bằng `AnimatedSprite2D`), `scripts/input/glyph_draw_canvas.gd` (particle mực nguyên tố), `scripts/combat/arena_renderer.gd` (thay bằng `TileMapLayer`).

## Implementation Steps
1. Chọn/vẽ & đồng bộ bảng màu 4 tầng cho tileset hầm ngục `16×16` và toàn bộ sprite nhân vật/quái/Boss (ưu tiên tái phối màu gọn để hoàn thành nhanh).
2. Thiết lập `TileMapLayer` + `hit_flash.gdshader` + bóng tiếp đất; thay thế lần lượt Player → 5 Quái → 2 Boss (giữ nguyên toàn bộ hitbox/AI logic đã khóa ở Phase 04).
3. Nâng cấp `GlyphDrawCanvas` & `CastOverlay`: shader vignette, particle bám theo ngón tay, hiệu ứng nét vẽ vỡ sáng khi `PERFECT!`, hiệu ứng màn nứt vỡ khi thắng `GLYPH CLASH!`.
4. Cài font pixel hỗ trợ tiếng Việt làm theme chung toàn dự án; thiết kế nút icon skill `16×16` scale nguyên `2×` rõ ràng.
5. Triển khai `AudioManager` thay `ProceduralSfx` (giữ cùng API `play()` & `set_lowpass()`), thêm `settings_panel.gd` lưu tùy chọn vào `SaveManager`.
6. Đo FPS & bộ nhớ trên thiết bị Android thật bằng Remote Debugger; tinh chỉnh particle cap và texture compression (`ETC2/ASTC`).

## Todo List
- [ ] Hoàn thiện tileset `16×16`, sprite Player, 5 quái, 2 Boss (đồng bộ bảng màu 4 tầng)
- [ ] Tạo app icon & adaptive icon `432×432`, gắn vào `project.godot` & `export_presets.cfg`
- [ ] Cài font pixel hỗ trợ tiếng Việt & làm theme UI sắc nét
- [ ] Viết `hit_flash.gdshader`, `cast_vignette.gdshader`, particle nét vẽ nguyên tố
- [ ] Triển khai `AudioManager` (SFX + BGM + Low-Pass `800Hz`) + `settings_panel.gd`
- [ ] Test hiệu năng 60 FPS & quay thử 1 clip 20 giây cảnh `SHATTER!` / `GLYPH CLASH!`

## Success Criteria
- Zero mixel (mọi sprite giữ tỷ lệ pixel nguyên bản trên `270×480`).
- Hết cảnh báo `No project icon specified` khi build APK.
- Hiển thị đầy đủ dấu tiếng Việt trên PC và Android.
- Đạt **58–60 FPS** ổn định ở Wave đông nhất Màn 9 / Endless Wave 10+.
- Clip quay thử 20s nhìn rõ ràng, tương phản cao và "đã tay" ngay cả khi tắt tiếng.

## Risk Assessment
| Rủi ro | Khả năng | Giảm thiểu |
|---|---|---|
| Chậm tiến độ vì tự vẽ quá nhiều frame animation | Cao | Bám sát ngân sách solo dev (`Idle 2–4f`, `Walk 4f`, dùng shader nháy trắng cho Hurt) hoặc tận dụng gói dungeon 16×16 CC0/thương mại nhẹ rồi tái phối màu |
| Font pixel bị mất dấu tiếng Việt hoặc mờ ở cỡ chữ nhỏ | Trung bình | Kiểm thử sớm các ký tự `Ă Â Đ Ê Ô Ơ Ư` và dấu sắc/hỏi/ngã/nặng ở size `8`, `10`, `14` |
| Quá nhiều particle mực vẽ làm tụt FPS khi gồng chiêu | Thấp | Đặt `max_particles ≤ 24` cho nét vẽ và `≤ 12` khi quái chết |

## Security & Performance Considerations
- Đảm bảo bản quyền sạch cho mọi asset/SFX/BGM sử dụng (CC0 hoặc giấy phép thương mại hợp lệ, ghi chú nguồn trong `docs/`).
- Kiểm tra dung lượng APK sau khi thêm sprite + BGM giữ gọn `< 80 MB`.

## Next Steps
- Sau khi hoàn tất hình ảnh/âm thanh và clip test, chuyển sang [Phase 06](phase-06-monetization-android-testing-and-launch.md) để tích hợp IAP/Ads, mở Closed Test 12 testers / 14 ngày, retrain AI từ dữ liệu thật và phát hành Production `.aab`.
