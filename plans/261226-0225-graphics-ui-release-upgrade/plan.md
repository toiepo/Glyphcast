---
title: "Glyphcast v4.1 — Graphics, UI Polish & Two-Subagent Release QA"
description: "Upgrade Courtyard Ruins & Sanctuary Hall to HD Dark Fantasy, complete 25 skill + 15 gear icons, fix ModalHeroes text border collision, and verify via 2 independent subagents + APK build"
status: in_progress
priority: high
effort: "1-2 days"
branch: main
tags: [godot4, graphics, ui-fix, art-pipeline, qa-gate, android-apk]
created: 2026-12-26
---

# Glyphcast v4.1 — Kế hoạch Nâng cấp Đồ họa, Sửa Lỗi UI & Kiểm thử Phát hành

## Mục tiêu & Phạm vi
Hoàn thiện 3 hạng mục đồ họa/UI cuối cùng để đồng bộ chất lượng **HD Anime Dark Fantasy** trên toàn bộ game và kiểm chứng toàn diện qua **2 subagent độc lập** trước khi đóng gói `build/glyphcast-debug.apk` (không `git push` lên `main`):

1. **Nền HD Stage 1 (`courtyard_ruins`) & Sanctuary Hall (`hall_world.gd` / `hall_renderer.gd`):** Thay thế nền gạch `tile_floor_*` `16×16` bằng nền `960×540` đồng bộ 4 map HD hiện có, không nướng nhân vật/UI tĩnh lên nền sảnh.
2. **Bộ Icon Đồng bộ (25/25 Skill & 15/15 Trang bị):** Bổ sung `13` huy hiệu skill còn thiếu (`5` `sword_master`, `5` `sylvan_ranger`, `3` chiêu ẩn) + `15` icon trang bị (`5` hệ × `3` ô) thay cho icon procedural tạm thời.
3. **Sửa Lỗi Bố cục `02_modal_heroes.png`:** Đưa nhãn `"Lãng Kiếm Khách"` (và cả 5 thẻ tướng) nằm gọn hoàn toàn bên trong thẻ, có lề phải rõ ràng, không chạm viền.

## Các Phase Triển khai
| Phase | Nội dung chính | Trạng thái |
|---|---|---|
| [Phase 01](phase-01-graphics-ui-upgrade.md) | Art pipeline `upgrade_graphics_v41.py` (`arena_courtyard_ruins.png`, `hall_sanctuary.png`, `13` skill + `15` equip icons) + tích hợp GDScript (`< 200` dòng/file) & sửa lỗi `ModalHeroes` | In Progress |
| [Phase 02](phase-02-two-subagent-qa-release.md) | Kiểm thử độc lập 2 subagent (Subagent 1: Gameplay/Automated Suite; Subagent 2: Visual 7 OpenGL snapshots & `qa-gate.ps1 -BuildApk`) | Planned |

## Cổng Kiểm chứng & Ràng buộc Toàn vẹn
- **Không** sao chép code/asset bên thứ ba, **không** thêm plugin/framework ngoài, **không** sửa/nới lỏng assertion trong `tools/tests/auto_qa_suite.gd`, **không** `git push` lên `main`.
- **Điều kiện đạt (`DONE`):**
  1. `tools\run-tests.ps1` đạt `100%` pass (`FAILED=0`, `engine_errors=0`).
  2. Kiểm tra bổ sung xác nhận `25/25` skill PNG (`64×64`) & `15/15` equip PNG (`64×64`) tải qua `ProceduralSpriteCache` không fallback procedural.
  3. Cả `7` ảnh `build/review_snapshots/01..07.png` (`960×540` OpenGL) đạt kiểm tra thị giác độc lập.
  4. `tools\qa-gate.ps1 -BuildApk` thoát mã `0` và xuất `build/glyphcast-debug.apk`.
