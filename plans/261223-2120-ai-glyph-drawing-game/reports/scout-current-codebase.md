# Scout Report: Hiện trạng Codebase Glyphcast

## 1. Môi trường đã xác minh trên máy
- **Engine:** Godot **4.8** (`4.8.stable.official.6b1d9928d`) cài qua `winget`.
- **Android Build:** OpenJDK 17 (`17.0.17`), Android SDK (`build-tools/36.1.0`, `cmdline-tools/latest`, `platforms/android-36.1`), Export Templates `4.8.stable`, `debug.keystore` sẵn có. Đã build thành công [glyphcast-debug.apk](file:///d:/Project/Game/Glyphcast/build/glyphcast-debug.apk) (`53.02 MB`).
- **Python ML:** `Python 3.14.3` có sẵn **`torch`, `numpy`, `sklearn`** → chạy ngay pipeline huấn luyện không cần cài thêm thư viện nặng.

## 2. Kiểm kê dự án hiện có (Greybox Vertical Slice)
- Viewport: `270×480`, `canvas_items`, `keep_width`, `Nearest`, `snap_2d_transforms_to_pixel=true`, `import_etc2_astc=true`.
- Tổng cộng `37` file dự án (24 script `.gd`, 6 skill `.tres`, 5 enemy `.tres`, 1 scene chính `combat_scene.tscn`, `project.godot`).
- Script tiện ích: `tools/run-pc.ps1`, `tools/build-android.ps1` (có `tools/.gdignore`).
- Tài liệu gốc: `README.md`, 5 file trong `docs/` (GDD, Balance, Architecture, Design Guidelines, Roadmap).

## 3. Phân loại module khi chuyển sang Vẽ Hình + AI

### A. Giữ nguyên 100% (tái sử dụng trọn vẹn)
| File | Vai trò |
|---|---|
| `scripts/input/floating_joystick.gd` | Chạm giữ vùng đấu trường để di chuyển 360°, ngắt sạch khi vào `CASTING` |
| `scripts/entities/player.gd` | Di chuyển, auto-attack `115px`, 3 Ngọc Ấn, Parry window |
| `scripts/entities/enemy_base.gd` | 4 archetype cơ bản (`SWARMER`, `SHIELDER`, `SNIPER`, `BOMBER`) |
| `scripts/entities/projectile.gd` | Đạn người chơi & đạn Sniper (có `reflect()`) |
| `scripts/combat/status_component.gd` | `Frozen`, `Burn`, `Exposed`, `Stun`, `shield_broken` |
| `scripts/combat/skill_executor.gd` | Smart Auto-Aim, 6 chiêu, `SHATTER` / `OVERCHARGE` / `OVERLOAD`, `AWAKENED` |
| `scripts/combat/wave_spawner.gd` | Điều phối Wave (đã có guard `_spawn_run_id`) |
| `scripts/combat/arena_renderer.gd` | Sàn đấu trường lưới 16×16 & vòng dự báo `Smart Auto-Aim` |
| `scripts/combat/procedural_sfx.gd` | WAV synthesis + Pitch + Low-Pass Filter `800Hz` |
| `scripts/combat/hitstop_controller.gd` | Hitstop `0.04–0.08s` + camera shake |
| `scripts/vfx/box_vfx.gd` | Ring, Bolt, Floating Text tự hủy |
| `scripts/ui/hud.gd` & `perk_picker.gd` | Top HUD safe area, Boss Bar, Preset A/B, 3 thẻ Roguelike |

### B. Thay thế hoàn toàn (di sản cơ chế vuốt mũi tên)
| File cũ | Thay bằng |
|---|---|
| `scripts/input/swipe_detector.gd` | `scripts/input/glyph_draw_canvas.gd` (bắt 1 nét vẽ tự do, vệt mực phát sáng, vệ sinh nét) |
| `scripts/input/combo_matcher.gd` | `scripts/ml/glyph_recognizer.gd` + timer đếm ngược & logic Nứt Ấn vẽ lại |

### C. Nâng cấp / Refactor
| File | Thay đổi chính |
|---|---|
| `scripts/resources/skill_data.gd` | Bỏ `combo: PackedInt32Array`; thêm `shape_id`, `min_confidence`, `perfect_confidence`, `allow_grace_retry`, `guide_points` |
| `resources/skills/*.tres` (6 file) | Gán 6 `shape_id`: `circle`, `triangle`, `v_shape`, `s_curve`, `lightning_z`, `infinity` |
| `scripts/ui/cast_overlay.gd` | Bỏ vẽ dãy mũi tên; vẽ **Ghost Stencil** nét đứt + điểm dẫn hướng, thanh giờ, Grace Pip, badge `% AI` |
| `scripts/ui/skill_bar.gd` | Vẽ icon hình ấn nhỏ (mini glyph) thay chuỗi ký tự `↑↓←→` |
| `scripts/combat/combat_controller.gd` | Nối `GlyphDrawCanvas` + `GlyphRecognizer`; giữ nguyên safety guard `exit_cast_mode()`; cập nhật `OVERCHARGE` nới ngưỡng AI `-0.15` |
| `scripts/entities/boss_warden.gd` | `GLYPH CLASH!` chuyển sang `shape_id = &"star_5"` (`2.8s`, 1 lần Nứt Ấn) |
| `autoload/event_bus.gd` | Cập nhật signals cho sự kiện vẽ & kết quả AI (`glyph_evaluated(shape, conf, result)`) |

## 4. Điểm lưu ý kỹ thuật & nợ nhỏ
- 4 script hiện hơi vượt 200 dòng (`combat_controller.gd`: 241, `skill_executor.gd`: 226, `player.gd`: 219, `enemy_base.gd`: 217) → khi đụng tới `combat_controller.gd` ở Phase 03, nên tách helper nhỏ để giữ chuẩn `< 200 dòng`.
- `export_presets.cfg` đang dùng `gradle_build/use_gradle_build=false` (rất nhanh cho test APK Phase 01–05); chỉ bật Gradle Build ở Phase 06 khi tích hợp `GodotGooglePlayBilling` / Ads.
- `OVERCHARGE` hiện đang check cắt mũi tên đầu ở `combat_controller.gd` và `skill_bar.gd` → Phase 03 chuyển sang nới ngưỡng AI `-0.15`.
- Chưa có icon dự án (`No project icon specified`) — sẽ xử lý ở Phase 05.
