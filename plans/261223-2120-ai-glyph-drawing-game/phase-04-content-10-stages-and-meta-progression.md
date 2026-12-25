# Phase 04: Nội dung 10 Màn, Boss Cuối, Meta-Progression & FTUE

## Context Links
- Overview: [plan.md](plan.md)
- Phase trước: [phase-03-drawing-cast-ux-and-combat-integration.md](phase-03-drawing-cast-ux-and-combat-integration.md)
- Cân bằng gốc: [game-balance-tables.md](../../docs/game-balance-tables.md)
- GDD: [project-overview-pdr.md](../../docs/project-overview-pdr.md)

## Overview
- **Ưu tiên:** Trung bình – Cao (sau khi khóa cảm giác vẽ AI ở Phase 03)
- **Trạng thái:** Complete (`MENU_EXIT=0`, `COMBAT_EXIT=0`, 1-tap instant-cast + cốt truyện 10 tầng)
- **Ước lượng:** 1.5–2 tuần
- **Mục tiêu:** Hoàn thiện trọn vẹn vòng lặp nội dung MVP 1.0 (10 màn chơi, 5 loại quái, 2 Boss, 18 thẻ Roguelike, **hệ thống đa nhân vật `HeroData`**, Sảnh nâng cấp vĩnh viễn, Loadout 4/6, `SaveManager` JSON atomic, FTUE Màn 1 không chữ dài, Endless Abyss) — vẫn có thể chạy bằng Greybox cho tới khi ghép Pixel Art ở Phase 05.

## Key Insights
- Luật **"Mỗi màn dạy 1 điểm mới"** đặc biệt quan trọng khi dùng cơ chế vẽ hình: người chơi không bị ngợp phải nhớ 6 hình ngay phút đầu. Màn 1 chỉ cần **vẽ `○` (Khiên) và `△` (Lửa)**!
- `SaveManager` cần ghi file **atomic** (`save_v1.json.tmp` → đổi tên) kèm `schema_version` để tránh mất tiến trình người chơi khi Android tắt app đột ngột.

## Requirements
### Chức năng (Functional)
- **Quái thứ 5 (`hex_weaver`):** đứng hàng sau, gồng `1.5s` buff tốc độ `+35%` & khiên phép `25 HP` cho 3 đồng minh; bị ngắt bởi `OVERLOAD` (`Z`).
- **Final Boss Màn 10 (`archlich_malakor`):** 3 Phase (1: quạt 3 cầu hắc ám parry được + gọi lính; 2: giáp băng `250 HP` cần `∨` / `SHATTER`; 3: **`GLYPH CLASH!`** hình **`☆` (`star_5`)**, `2.8s`, 1 lần Nứt Ấn).
- **10 màn data-driven (`stage_01.tres .. stage_10.tres`):** dùng `WaveEntry` & `StageData` khớp đúng bảng cân bằng trong `docs/game-balance-tables.md`.
- **18 thẻ Roguelike đầy đủ** (6 Common, 6 Rare, 6 Epic/Synergy), thay pool 8 thẻ tạm của Greybox.
- **Hệ thống Đa Nhân Vật (`HeroData` `.tres`):**
  - Tạo schema `scripts/resources/hero_data.gd` (chỉ số nền HP/Speed/Auto-Attack/Mana, màu/sprite, 1 nội tại riêng, và mảng `hero_skills: Array[SkillData]` rút từ kho **10 hình AI dễ vẽ sẵn có** — thêm tướng mới không cần train lại AI!).
  - MVP 1.0 mở sẵn 3 tướng mẫu: *Runebreaker (Pháp Sư: `○`, `△`, `☾`, `⚡`)*, *Iron Paladin (Kỵ Sĩ: `□`, `◇`, `○`, `☆`)*, *Wind/Shadow Assassin (Sát Thủ: `🪃`, `@`, `☾`, `🍃`)*.
- **Sảnh chính (`main_menu.tscn`):**
  - Chọn nhân vật (`Hero Select`), chọn màn (`1..10`) + nút **`Endless Abyss`** (khóa tới khi qua Màn 10).
  - Nâng cấp vĩnh viễn **4 chỉ số cơ bản (Lv 0–15)**: HP, Auto-Attack DMG, Skill Power, Mana Regen.
  - Nâng cấp riêng **6 chiêu (Lv 1–5)** bằng Vàng.
  - Chọn **Loadout 4/6 chiêu** mang vào trận (hiển thị icon hình vẽ + độ khó `Nứt Ấn`).
- **FTUE Màn 1 (0–60s):** hướng dẫn trực quan không dùng hộp thoại dài (bóng mờ nhấn mạnh `○` và `△` ở 2 đợt đầu tiên).

### Phi chức năng (Non-Functional)
- Màn chơi thường dài `60–90 giây`, không thể thắng cả 10 màn chỉ bằng 1 chiêu.
- Mọi script mới `< 200 dòng`.

## Architecture
- `autoload/save_manager.gd`: load/save atomic `user://save_v1.json`, migrate khi tăng `schema_version`.
- `scripts/resources/wave_entry.gd`, `scripts/resources/stage_data.gd`: chuẩn hóa dữ liệu 10 màn.
- `scripts/entities/boss_archlich.gd`: kế thừa `EnemyBase` (3 Phase + gọi `boss_clash_requested(&"star_5")`).
- `scripts/combat/wave_spawner.gd`: nâng cấp đọc thẳng `StageData` (giữ guard `_spawn_run_id` và hỗ trợ Endless scale `1.0 + 0.18 * (w - 1)`).
- `scenes/main/main_menu.tscn` + `scripts/ui/main_menu.gd`, `scripts/ui/upgrade_panel.gd`, `scripts/ui/loadout_panel.gd`.

## Related Code Files
- **Tạo mới:** `autoload/save_manager.gd`, `scripts/resources/hero_data.gd`, `resources/heroes/*.tres`, `scripts/resources/wave_entry.gd`, `scripts/resources/stage_data.gd`, `resources/enemies/hex_weaver.tres`, `resources/enemies/archlich_malakor.tres`, `scripts/entities/boss_archlich.gd`, `resources/stages/stage_01..10.tres`, `scenes/main/main_menu.tscn`, `scripts/ui/main_menu.gd`, `scripts/ui/upgrade_panel.gd`, `scripts/ui/loadout_panel.gd`, `scripts/ui/ftue_hint.gd`.
- **Sửa đổi:** `project.godot` (đổi `run/main_scene` sang `main_menu.tscn`, thêm autoload `SaveManager`), `autoload/game_state.gd`, `scripts/combat/wave_spawner.gd`, `scripts/ui/perk_picker.gd` (đủ 18 thẻ).

## Implementation Steps
1. Triển khai `SaveManager` (atomic write, validate JSON, fallback default nếu hỏng) + nối `GameState` lưu/đọc tự động sau mỗi trận và mỗi lần nâng cấp.
2. Tạo `WaveEntry` & `StageData` + 10 file `stage_01..10.tres` (bám sát bảng `docs/game-balance-tables.md`).
3. Thêm `hex_weaver` vào `enemy_base.gd` (hoặc script con `enemy_hex_weaver.gd` để giữ `enemy_base.gd < 200 dòng`) và viết `boss_archlich.gd` 3 Phase + `star_5` Clash.
4. Hoàn thiện 18 thẻ Roguelike trong `perk_picker.gd` & nối các hiệu ứng mới vào `skill_executor.gd` / `player.gd` (tia đôi, hút hồn ấn chú, mạng sống ấn cổ...).
5. Xây dựng `main_menu.tscn` tối giản dọc 9:16: nút Play Màn cao nhất, Stage Select, Endless, Upgrades (4 chỉ số + 6 chiêu), Loadout 4/6.
6. Triển khai `ftue_hint.gd` cho Màn 1: đợt Goblin đầu gợi ý *"Kéo để chạy"*, đàn 7 Goblin bật chậm `0.3×` chỉ tay vào `Cầu Lửa (△)`, Xạ thủ đầu chỉ tay vào `Khiên (○)`.

## Todo List
- [ ] Tạo `HeroData` `.tres` + 3 tướng mẫu dùng chung kho 10 hình AI
- [ ] Tạo `SaveManager` JSON atomic + test đọc/ghi/fallback hỏng file
- [ ] Tạo `WaveEntry`, `StageData` và `stage_01..10.tres`
- [ ] Thêm `hex_weaver` và `archlich_malakor` (3 Phase + `star_5` Clash)
- [ ] Hoàn thiện pool 18 thẻ Roguelike
- [ ] Xây dựng `main_menu.tscn`, `upgrade_panel.gd`, `loadout_panel.gd`
- [ ] Hoàn thiện FTUE Màn 1 + Endless Abyss (chọn thẻ mỗi 3 Wave, Boss mỗi 5/10 Wave)

## Success Criteria
- Chơi thông suốt Màn 1 → 10 và mở khóa được `Endless Abyss`.
- Tắt app mở lại giữ nguyên Vàng, màn đã mở, cấp nâng cấp và Loadout 4/6.
- Mọi màn đều kết thúc trong `~60–90s` khi thử với cấp nâng cấp phù hợp.
- Người mới không cần đọc hướng dẫn vẫn tự vẽ được `○` và `△` trong 30 giây đầu Màn 1.

## Risk Assessment
| Rủi ro | Khả năng | Giảm thiểu |
|---|---|---|
| Màn chơi quá dễ hoặc kẹt kinh tế Vàng ở Màn 5/8 | Cao | Log nhanh Vàng/HP/thời gian mỗi màn để chỉnh `hp_multiplier` và `gold_clear_reward` trực tiếp trong `.tres` |
| `archlich_malakor` nhiều trạng thái dễ sinh bug Phase | Trung bình | Tách rõ `enum Phase { P1_RANGED, P2_ICE_SHIELD, P3_CLASH }` & đảm bảo `exit_cast_mode()` luôn chạy khi Boss chết giữa Clash |
| Tương tác UI nâng cấp quá nhỏ trên màn dọc | Trung bình | Giữ mọi nút ≥ `44×44 logical px`, cuộn dọc gọn cho danh sách 6 chiêu |

## Security & Performance Considerations
- Không tin cậy dữ liệu JSON hỏng trong `save_v1.json`: ép `clampi` cấp độ và kiểm tra `typeof()` khi nạp.
- Giải phóng `enemies`/`projectiles` sạch khi chuyển về `main_menu.tscn` tránh memory leak giữa các màn.

## Next Steps
- Sau khi hoàn chỉnh nội dung & meta-progression, chuyển sang [Phase 05](phase-05-pixel-art-16x16-audio-and-juice.md) để khoác áo Pixel Art `16×16`, VFX mực vẽ nguyên tố, SFX/BGM và tối ưu 60 FPS.
