# Phase 01 — Nâng cấp Đồ họa HD, Bộ Icon Đồng bộ & Sửa Lỗi UI ModalHeroes

## Context Links
- Plan: [plan.md](plan.md)
- Art reference scripts: `tools/art/extract_chibi_assets.py`, `tools/art/upgrade_graphics_v25.py`
- GDScript targets: `scripts/combat/arena_renderer.gd`, `scripts/lobby/hall_world.gd`, `scripts/lobby/hall_renderer.gd`, `scripts/vfx/procedural_sprite_cache.gd`, `scripts/lobby/modal_inventory.gd`, `scripts/lobby/modal_heroes.gd`

## Overview
- **Priority:** High | **Status:** In Progress
- **Scope:** Tạo asset HD qua pipeline nội bộ `tools/art/upgrade_graphics_v41.py`, tích hợp vào renderer/cache/UI và sửa triệt để lỗi tràn viền phải `"Lãng Kiếm Khách"` trong `ModalHeroes`, đảm bảo mọi file GDScript `< 200` dòng.

## Requirements & Architecture

### 1. Art Pipeline (`tools/art/upgrade_graphics_v41.py`) — 100% Offline & Deterministic
- Chạy **100% offline & tất định** bằng Pillow (`12.2.0`) + NumPy (`2.4.4`) trên concept sheet và asset sẵn có của dự án (không gọi API ngoài), xuất đủ asset + contact sheet `build/v41_assets_preview.png`.
- **`assets/maps/arena_courtyard_ruins.png` (`960×540` RGB):** Tổng hợp/tái tạo sạch từ `glyphcast_combat_mockup_1798248764664.jpg` + gạch đá/tường đổ sạch của `arena_abyss_throne.png` & `arena_frost_crypt.png`, loại bỏ toàn bộ nhân vật/HUD/VFX/chữ nướng sẵn và cân màu đá tro/rêu Dark Fantasy.
- **`assets/maps/hall_sanctuary.png` (`960×540` RGB):** Tái tạo sạch từ `glyphcast_sanctuary_hall_lobby_1798249948088.jpg` — vá sạch HUD/top-bar/tướng/thương nhân/bảng tên/joystick/xoáy cổng tĩnh bằng gạch đá & quầy gỗ lân cận, căn khớp tọa độ `480×270` (`2×`):
  - Cổng đá phía Bắc (`x=240, y=58..62`) để trống hốc cổng cho xoáy portal động.
  - Thảm đỏ viền vàng trung tâm (`x=214..266, y=62..236`).
  - Hốc đá trái (`HERO_ALCOVE_RECT = Rect2(44, 68, 78, 80)`) & quầy gỗ/lò rèn phải (`Rect2(360, 108, 76, 90)`).
  - **Tuyệt đối không** nướng sẵn nhân vật, thương nhân, bảng tên hay joystick lên ảnh nền.
- **13 Huy hiệu kỹ năng (`assets/sprites/skill_<id>.png`, `256×256` -> `64×64` LANCZOS RGBA, mặt nạ tròn):** Dùng khung viền kim loại/ngọc từ `runebreaker_skill_sheet_*.jpg`, `iron_paladin_sheet_*.jpg`, `frost_stalker_sheet_*.jpg` kết hợp vũ khí/hiệu ứng từ `hero_concept_sheet_chibi_dark_fantasy_*.jpg` & `assets/vfx/pixelfx/*.png` cùng nét vẽ viền mực Anime Dark Fantasy nhiều lớp:
  - `sword_master` (5): `crescent_parry`, `tempest_iaido`, `whirlwind_blade`, `heaven_cleave`, `phantom_nine_slashes` (`[ẨN]`).
  - `sylvan_ranger` (5): `thorn_snare`, `piercing_gale_arrow`, `emerald_arrow_rain`, `spirit_wind_step`, `verdant_skyfall` (`[ẨN]`).
  - `3` chiêu ẩn còn lại: `arcane_cataclysm`, `divine_judgment`, `absolute_zero`.
- **15 Icon trang bị (`assets/sprites/equip_<hero_class>_<slot>.png`, `256×256` -> `64×64` LANCZOS RGBA):** Nền thẻ xám tối trung tính (`#181624`–`#242038`), **không nướng sẵn viền phẩm chất**, trích tách/tinh chỉnh từ `glyphcast_ui_kit_forge_sheet_1798249948496.jpg` (`mage_weapon`, `paladin_accessory`, `swordmaster_weapon`, `ranger_weapon`), `iron_paladin_sheet_*.jpg`, `frost_stalker_sheet_*.jpg` và vẽ bổ sung đủ 5 hệ (`mage`, `paladin`, `assassin`, `swordmaster`, `ranger`) × 3 ô (`weapon`, `armor`, `accessory`).
- **Godot Asset Import:** Sau khi sinh asset, chạy `Godot_v4.8-stable_win64_console.exe --headless --path d:\Project\Game\Glyphcast --import` để tạo đủ `.png.import`.

### 2. GDScript Integration & Snapshot Seeding (`< 200` dòng/file)
- **`scripts/combat/arena_renderer.gd`:** Tải `"courtyard_ruins"` từ `res://assets/maps/arena_courtyard_ruins.png` và ánh xạ `"iron_bastion"` sang `arena_crimson_sanctum.png`; `oath_grove` giữ xử lý Biome 0; giữ nguyên `MapLayoutLibrary` ID, chướng ngại vật, đuốc, tàn lửa.
- **`scripts/lobby/hall_world.gd` & `scripts/lobby/hall_renderer.gd`:** Tải `res://assets/maps/hall_sanctuary.png`, vẽ toàn khung `480×270` và **bỏ qua** toàn bộ hộp/banner/cột/khung nền phẳng cũ (`_draw_floor_and_walls`, hộp cổng, banner `164/316`, cột `186/294`, nền đặc `HERO_ALCOVE_RECT`, hộp nâu shop); giữ nguyên xoáy cổng động, 5 bệ tướng, tướng đang chọn, `merchant_npc.png`, 3 bảng tên, đuốc, tàn lửa và bất biến `get_hero_plaque_rect()` không giao joystick.
- **`scripts/vfx/procedural_sprite_cache.gd` & `scripts/lobby/modal_inventory.gd`:** `get_equip_icon()` nạp `equip_<hero_class>_<slot>.png`, kiểm tra `tex != null` & `src != null`, nhân bản và giải nén `if img.is_compressed(): img.decompress()` + `convert(Image.FORMAT_RGBA8)` (do `import_etc2_astc=true`) trước khi vẽ viền phẩm chất `0..4`. `ModalInventory` đặt `slot_btn.text = ""`, `expand_icon = true`, `icon_alignment = HORIZONTAL_ALIGNMENT_CENTER` và dùng `Label` góc dưới-phải (`MOUSE_FILTER_IGNORE`, `font_size = 6`, `outline_size = 1`) cho `+N`/`E` để 6 cột không tràn `216px`.
- **`scripts/lobby/modal_heroes.gd`:** Đặt khung `position = Vector2(8, 26); size = Vector2(464, 226)`; thụt `row` (`offset_left = 6, offset_right = -6, offset_top = 4, offset_bottom = -4`, `separation = 2`), avatar `16×16`, `lbl` `font_size = 6`, `outline_size = 1`, `AUTOWRAP_OFF`, `VERTICAL_ALIGNMENT_CENTER`.
- **`tools/tests/capture_screenshots.gd`:** Giữ nguyên `_backup_save()` / `_restore_save()` và 7 ảnh `960×540`; cập nhật `_seed_demo_state()` mở khóa cả 5 tướng, chọn `&"sword_master"` (Lv.5 + chiêu ẩn) và thêm nhiều trang bị đa hệ/đa phẩm chất để ảnh chụp xác thực đồng nhất.

## Todo List
- [ ] Viết và chạy `tools/art/upgrade_graphics_v41.py` tạo đủ `2` map HD + `13` skill icon + `15` equip icon + `build/v41_assets_preview.png`
- [ ] Chạy `godot --headless --path d:\Project\Game\Glyphcast --import` để tạo `.png.import`
- [ ] Cập nhật `arena_renderer.gd` dùng `arena_courtyard_ruins.png` & ánh xạ `iron_bastion`
- [ ] Cập nhật `hall_world.gd` & `hall_renderer.gd` dùng `hall_sanctuary.png` và bỏ khối nền phẳng cũ
- [ ] Cập nhật `procedural_sprite_cache.gd` (kèm decompress guard), `modal_inventory.gd` (overlay `+N`/`E`), `modal_heroes.gd` (`464×226`, `outline_size=1`), và `capture_screenshots.gd` (`_seed_demo_state`)
- [ ] Kiểm tra tất cả file GDScript sửa đổi đều `< 200` dòng

## Success Criteria
- Toàn bộ asset sinh ra đúng kích thước (`960×540` map, `64×64` skill & equip), không có fallback procedural cho 25 skill hoặc 15 trang bị.
- Chạy `tools\run-tests.ps1` đạt `0` lỗi và `ModalHeroes` hết chạm viền phải.
