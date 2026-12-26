# Phase 02 — Kiểm thử Toàn diện 2 Subagent & Build Android APK

## Context Links
- Plan: [plan.md](plan.md)
- QA scripts: `tools/run-tests.ps1`, `tools/capture-screenshots.ps1`, `tools/qa-gate.ps1`, `tools/build-android.ps1`
- Protocol: `docs/builder-reviewer-loop.md`

## Overview
- **Priority:** High | **Status:** Planned
- **Scope:** Dùng **2 subagent độc lập** kiểm thử toàn diện chức năng/gameplay và hình ảnh/UI/build, đảm bảo chất lượng bản phát hành sẵn sàng production mà không sửa/nới lỏng test có sẵn.

## Two-Subagent Verification Plan

### Subagent 1 — Chức năng / Gameplay & Automated Suite
1. Chạy `powershell -ExecutionPolicy Bypass -File tools\run-tests.ps1` — xác nhận `exit=0`, `engine_errors=0`, `FAILED=0`, kiểm tra `git diff -- tools/tests/auto_qa_suite.gd` rỗng (không nới lỏng assertion) và mọi file `.gd` đã sửa đều `< 200` dòng.
2. Kiểm tra bổ sung bằng headless runner tạm (trong `<scratch_dir>`, dọn sạch sau khi chạy):
   - `SaveManager` v4: tạo mới, di trú `v1 -> v4`, từ chối loadout trùng, lưu/tải lại giữ nguyên dữ liệu.
   - Progression & 5 Class / 25 Skill: xác nhận đủ `20` chiêu cơ bản + `5` chiêu ẩn + `5` nội tại, **25/25** file `skill_<id>.png` tải dạng `64×64` qua `ProceduralSpriteCache.get_skill_icon()` (không rơi về procedural `24×24`).
   - Equipment & Enhancement `+0..+15`: xác nhận **15/15** file `equip_<hero_class>_<slot>.png` tải dạng `64×64` cho cả 5 phẩm chất (`0..4`, kiểm chứng nhánh decompress `ETC2/ASTC`), `LootDrop` khởi tạo & vẽ không lỗi, khóa hệ phái, giới hạn túi `24` ô + tự phân giải, tỉ lệ `???` từ `+10..+14`, Bùa Bảo Hộ, trần `+15`.
   - Nền HD & Layout: xác nhận `arena_courtyard_ruins.png` và `hall_sanctuary.png` tải thành công `960×540` trong `ArenaRenderer` và `HallWorld`; xác nhận từng dòng (tách `"\n"`) của nhãn trong cả 5 thẻ `ModalHeroes` có `get_string_size(..., 6).x <= lbl.size.x - 2.0` và `row.offset_right <= -6`.

### Subagent 2 — Hình ảnh / UI & Build Verification
1. Chạy `powershell -ExecutionPolicy Bypass -File tools\qa-gate.ps1 -BuildApk` — xác nhận `QA_GATE: PASSED` (`exit=0`), xuất đủ `7` ảnh PNG `960×540` OpenGL và `build/glyphcast-debug.apk`.
2. Mở và kiểm tra bằng mắt (`read_file` độ phân giải cao) toàn bộ **7 ảnh** trong `build/review_snapshots/` VÀ `build/v41_assets_preview.png`:
   - `build/v41_assets_preview.png`: Soi đủ `2` map mới, `13` skill icon mới (gồm `5` `sylvan_ranger` & `3` chiêu ẩn), và `15` icon trang bị mới.
   - `01_hall.png`: Nền HD `hall_sanctuary.png`, cổng xoáy động, 5 bệ tướng, tướng đang chọn, thương nhân, 3 bảng tên, 4 đuốc, joystick không chạm bảng tên, không còn hộp/banner/cột nền phẳng cũ.
   - `02_modal_heroes.png`: Nhãn `"Lãng Kiếm Khách"` nằm gọn trong thẻ đang chọn với lề phải rõ ràng; 5 dòng chiêu của `sword_master` hiển thị đầy đủ huy hiệu tròn mới.
   - `03_modal_shop.png`, `04_modal_gate.png`, `06_modal_quests.png`: Không mất dấu tiếng Việt, không tràn/che TopBar.
   - `05_combat.png`: Stage 1 (`courtyard_ruins`) hiển thị nền HD `arena_courtyard_ruins.png`, cây/cột/tường, vòng rune, HUD và 5 huy hiệu skill `sword_master` ở góc phải dưới.
   - `07_modal_inventory.png`: Lưới túi đồ `6×4` (`24` ô) hiển thị icon trang bị HD sắc nét có viền phẩm chất, nhãn `+N`/`E` góc dưới-phải, không tràn kích thước ô hay chèn ép khung chi tiết.
3. Xác thực file `build/glyphcast-debug.apk` tồn tại, dung lượng `> 0 MB`, timestamp mới hơn các chỉnh sửa Milestone 1/2, và không thực hiện `git push` lên `main`.

## Todo List
- [ ] Subagent 1 chạy `run-tests.ps1` + kiểm tra bổ sung (25/25 skill PNG, 15/15 equip PNG, 2 HD maps, Save v4, combat, `+0..+15`, bounds `ModalHeroes`)
- [ ] Subagent 2 chạy `qa-gate.ps1 -BuildApk` + soi đủ 7 ảnh `960×540` + xác thực `build/glyphcast-debug.apk`
- [ ] Nếu phát hiện lỗi, sửa triệt để và chạy lại đủ 2 subagent tới khi cả hai trả `APPROVED`
