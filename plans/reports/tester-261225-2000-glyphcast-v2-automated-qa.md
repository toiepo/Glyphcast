# Glyphcast v2.0 — Automated QA Report

- **Date:** 2026-12-25 20:00 +07:00
- **Runner:** `tools/run-tests.ps1` → `tools/tests/auto_qa_suite.gd` (Godot 4.8.stable headless)
- **Result:** **PASSED — `162/162` assertions, `0` failed, `0` `SCRIPT ERROR` / `Parse Error` / `ERROR:`**

## Suite Scoreboard

| Suite | Coverage | Result |
|---|---|---|
| **Suite 1** | Data, Assets & `pixelfx` Integrity (3 heroes, 12 unique skills, 0 overlap, no hammer on Runebreaker, 12 icons, 3 hero sprites, 15 `pixelfx` SpriteFrames, Stages 1–10) | **100 / 100 PASS** |
| **Suite 2** | SaveManager, v1→v2 Migration & Meta-Progression (legacy loadout auto-migrate, gold, stat/skill upgrades, stage unlock, endless best wave, `sfx_muted` persist) | **14 / 14 PASS** |
| **Suite 3** | Live Combat Simulation (all 3 heroes, 12 skills, 3 passives, `OVERCHARGE`, `Burn`, `OVERLOAD`, shield break/`Exposed`, `SHATTER`, `oath_of_valor` DR+heal, `shadow_blink` i-frames+decoy, `blizzard_flurry` heal) | **30 / 30 PASS** |
| **Suite 4** | Bosses & Story (Iron Warden Enrage `<50%`, Archlich P2 Ice Shield `<65%` → `break_shield()` → P3 Tempest `<32%`, hero-specific `StoryData`) | **10 / 10 PASS** |
| **Suite 5** | UI & Flow (`main_menu.tscn`, `PerkPicker`, Pause/Resume, lethal dmg → `GAME_OVER`, `start_fresh_run(false/true)`) | **8 / 8 PASS** |
| **Total** | | **162 / 162 PASS** |

## Real Bugs & Balance Fixes Found During QA

1. **`HitstopController.force_reset()` didn't reset `Engine.time_scale = 1.0`** — added explicit restore inside `scripts/combat/hitstop_controller.gd`.
2. **`shadow_blink` Ice Decoy missed chasing enemies** (`44px` radius / `0.55s` fuse allowed normal `52 px/s` enemies to walk out right before detonation) — tuned to `54px` radius / `0.42s` fuse in `scripts/combat/skill_executor_helpers.gd` and `resources/skills/shadow_blink.tres`.
3. **`wind_blade` perk text mismatch** — description said `+30% tốc chạy & +20% tốc đánh` while only modifying `move_speed_mult`; updated text in `scripts/ui/perk_picker.gd` to `+30% tốc độ di chuyển`.
4. **Test timing adjustment** — `glacial_shuriken` & `shadow_blink` waits switched to real-time `create_timer(..., true, false, true)` so headless frame bursts during `hitstop` don't starve physics/timers.

## Notes & Unresolved Items

- Automated QA ran headless on Windows (covers logic, resources, scenes, physics/timers, bosses, saves, and VFX loading).
- **Manual device QA still recommended before Play Store release:** touch ergonomics on a real Android phone (20:9 notch safe area, thumb comfort on Joystick + curved `CAST`/skill arc), visual sizing/brightness of `pixelfx` sheets in real lighting, and SFX volume balance.
- Re-run anytime with: `powershell -ExecutionPolicy Bypass -File .\tools\run-tests.ps1`
