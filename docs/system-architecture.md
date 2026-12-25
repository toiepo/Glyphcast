# Glyphcast — Kiến trúc Kỹ thuật Godot 4

> Kiến trúc hướng **Data-driven** bằng Custom Resource (`.tres`), tách biệt rõ Combat / Input / UI / Audio thông qua `EventBus`, giữ mỗi file GDScript **< 200 dòng** để dễ bảo trì cho solo dev.

---

## 1. Cấu hình Project Settings (Godot 4)

| Mục | Giá trị khuyến nghị | Lý do |
|---|---|---|
| `display/window/size/viewport_width` | `270` | Tỷ lệ 9:16 chuẩn lưới Pixel Art `16×16`; chia chẵn `4×` cho `1080×1920` |
| `display/window/size/viewport_height` | `480` | Hiển thị vừa ~16.8×30 tile, đủ rộng để thả diều |
| `display/window/handheld/orientation` | `portrait` (1) | Khóa màn hình dọc 1 tay |
| `display/window/stretch/mode` | `canvas_items` | Nét với UI font/vector sắc cạnh & không méo pixel |
| `display/window/stretch/aspect` | `keep_width` | Điện thoại 19.5:9 / 20:9 tự mở rộng thêm không gian đấu trường phía trên thay vì viền đen |
| `rendering/textures/canvas_textures/default_texture_filter` | `Nearest` | Giữ sắc cạnh Pixel Art 16×16 |
| `rendering/2d/snap/snap_2d_transforms_to_pixel` | `true` | Chống shimmer/nhòe pixel khi nhân vật di chuyển |
| `input_devices/pointing/emulate_touch_from_mouse` | `true` (dev) / `false` (release) | Test nhanh trên PC nhưng không gây trùng sự kiện trên Android |
| `Safe Area` | Đọc `DisplayServer.get_display_safe_area()` | Chừa khoảng trống cho notch trên & cử chỉ Home/Back Android dưới |

---

## 2. Cây thư mục dự án Godot 4

```text
Glyphcast/
├── project.godot
├── autoload/
│   ├── event_bus.gd              # Signal trung tâm tách rời Combat / UI / Audio
│   ├── game_state.gd             # Tiến trình, Vàng, Loadout 4/6, trạng thái phiên chơi
│   ├── save_manager.gd           # Lưu/đọc JSON có schema_version (user://save_v1.json)
│   ├── audio_manager.gd          # SFX pool, Pitch Escalation, Low-Pass Filter bus
│   ├── billing_manager.gd        # Wrapper GodotGooglePlayBilling (Remove Ads IAP)
│   └── ads_manager.gd            # Wrapper Rewarded Ads (Revive, 2x Gold, Reroll)
├── scripts/
│   ├── resources/
│   │   ├── skill_data.gd         # class_name SkillData extends Resource
│   │   ├── enemy_data.gd         # class_name EnemyData extends Resource
│   │   ├── wave_entry.gd         # class_name WaveEntry extends Resource
│   │   ├── stage_data.gd         # class_name StageData extends Resource
│   │   └── perk_data.gd          # class_name PerkData extends Resource
│   ├── combat/
│   │   ├── combat_controller.gd  # State Machine & safety guard exit_cast_mode()
│   │   ├── wave_spawner.gd       # Đọc StageData / công thức Endless để thả quái
│   │   ├── skill_executor.gd     # Smart Auto-Aim, thực thi chiêu & Glyph Reactions
│   │   ├── status_component.gd   # Frozen / Burn / Exposed / Shocked
│   │   └── hitstop_controller.gd # Đóng băng nhẹ 0.04–0.08s + camera shake
│   ├── entities/
│   │   ├── player.gd             # Di chuyển, Auto-Attack, Ngọc Ấn, HP/Mana
│   │   ├── enemy_base.gd         # AI cơ bản, áp hiệu ứng, nhận sát thương
│   │   ├── boss_iron_warden.gd   # Hành vi 2 Phase Mini-Boss Màn 5
│   │   ├── boss_archlich.gd      # Hành vi 3 Phase + trigger GLYPH CLASH!
│   │   └── projectile.gd         # Đạn thường, đạn Sniper (có thể bị Parry)
│   └── input/
│       ├── floating_joystick.gd  # Chạm giữ vùng đấu trường → Vector2 chuẩn hóa
│       ├── swipe_detector.gd     # Continuous Swipe + Discrete Flick + Line2D trail
│       └── combo_matcher.gd      # Đối chiếu chuỗi, Nứt Ấn, timer thực, PERFECT!
├── scenes/
│   ├── main/ (boot.tscn, main_menu.tscn, combat_scene.tscn)
│   ├── entities/ (player.tscn, enemy_*.tscn, boss_*.tscn, projectile.tscn)
│   ├── ui/ (hud.tscn, skill_bar.tscn, cast_overlay.tscn, perk_picker.tscn, result_popup.tscn)
│   └── vfx/ (explosion.tscn, frost_nova.tscn, lightning_arc.tscn, floating_text.tscn)
├── resources/
│   ├── skills/ (*.tres)
│   ├── enemies/ (*.tres)
│   ├── stages/ (stage_01.tres .. stage_10.tres)
│   └── perks/ (*.tres)
└── assets/
    ├── sprites/ (16x16 tiles, characters, bosses, icons)
    ├── shaders/ (hit_flash.gdshader, cast_vignette.gdshader)
    ├── audio/ (sfx/, bgm/)
    └── fonts/ (pixel font hỗ trợ tiếng Việt)
```

---

## 3. Custom Resource Schemas (`.tres`)

```gdscript
# scripts/resources/skill_data.gd
class_name SkillData
extends Resource

enum Direction { UP, DOWN, LEFT, RIGHT }
enum TargetMode { CLUSTER, NEAREST_FROZEN_OR_SHIELD, SELF_AOE, BACKLINE_OR_BURN, ALL_STATUS }

@export var id: StringName
@export var display_name: String
@export var icon: Texture2D
@export var accent_color: Color = Color.CYAN
@export var combo: Array[Direction] = []          # Độ dài >= 4 tự mở 1 lần Nứt Ấn
@export var cast_time_sec: float = 1.6            # Thời gian thực (không bị slow-mo)
@export var mana_cost: float = 25.0
@export var cooldown_sec: float = 6.0
@export var base_power: float = 50.0
@export var aoe_radius: float = 42.0
@export var target_mode: TargetMode = TargetMode.CLUSTER
@export var unlock_stage: int = 1
@export_multiline var short_desc: String = ""
```

```gdscript
# scripts/resources/enemy_data.gd
class_name EnemyData
extends Resource

@export var id: StringName
@export var scene: PackedScene
@export var max_hp: float = 30.0
@export var move_speed: float = 50.0
@export var contact_damage: float = 10.0
@export var gold_reward: int = 4
@export var has_front_shield: bool = false
@export var is_boss: bool = false
```

```gdscript
# scripts/resources/wave_entry.gd
class_name WaveEntry
extends Resource

@export var enemy_data: EnemyData
@export var count: int = 5
@export var spawn_interval: float = 0.6
@export var spawn_delay: float = 0.0
@export var spawn_zone: StringName = &"top"       # &"top", &"sides", &"backline"
```

```gdscript
# scripts/resources/stage_data.gd
class_name StageData
extends Resource

@export var stage_index: int = 1
@export var title: String = "Tầng 1"
@export var hp_multiplier: float = 1.0
@export var gold_clear_reward: int = 100
@export var unlock_skill_id: StringName = &""
@export var perk_after_waves: Array[int] = []     # Ví dụ: [2, 3]
@export var waves: Array[Resource] = []           # Mảng danh sách WaveEntry
```

```gdscript
# scripts/resources/perk_data.gd
class_name PerkData
extends Resource

enum Rarity { COMMON, RARE, EPIC }

@export var id: StringName
@export var title: String
@export var rarity: Rarity = Rarity.COMMON
@export var icon: Texture2D
@export_multiline var effect_text: String = ""
@export var stat_key: StringName                  # Ví dụ: &"auto_dmg_mult", &"shatter_bonus"
@export var value: float = 0.25
```

---

## 4. Combat State Machine & Safety Guard

```mermaid
stateDiagram-v2
    [*] --> NORMAL
    NORMAL --> CASTING: Bấm nút skill (đủ Mana & hết CD)
    CASTING --> NORMAL: PERFECT / SUCCESS / FIZZLE / Hết giờ
    NORMAL --> BOSS_CLASH: Boss Phase cuối bật CLASH!
    BOSS_CLASH --> NORMAL: Thắng / Thua Clash
    NORMAL --> PERK_SELECT: Xong Wave có mốc chọn thẻ
    PERK_SELECT --> NORMAL: Chọn 1 thẻ
    NORMAL --> PAUSED: Nút Pause / Background app
    CASTING --> PAUSED: Background app (ép exit_cast_mode trước)
    PAUSED --> NORMAL: Resume
    NORMAL --> VICTORY: Dọn xong Wave cuối
    NORMAL --> GAME_OVER: HP <= 0
    CASTING --> GAME_OVER: Trường hợp đặc biệt (ép exit_cast_mode trước)
```

### Quy tắc sắt: `exit_cast_mode()` duy nhất
Bẫy nguy hiểm nhất của game slow-mo trên Android là **kẹt `Engine.time_scale = 0.15`** khi người chơi bấm nút Home, có cuộc gọi đến, hoặc chết đúng frame đang gồng. Toàn bộ mọi lối thoát **phải** gọi qua 1 hàm duy nhất:

```gdscript
func exit_cast_mode() -> void:
    if _time_tween and _time_tween.is_valid():
        _time_tween.kill()
    Engine.time_scale = 1.0
    AudioManager.set_lowpass_active(false)
    cast_overlay.hide_and_reset()
    swipe_detector.reset_touch()
    if state == CombatState.CASTING or state == CombatState.BOSS_CLASH:
        state = CombatState.NORMAL
```

Kết nối hàm này với:
- `_notification(what)`: khi `what == NOTIFICATION_APPLICATION_PAUSED` hoặc `NOTIFICATION_WM_CLOSE_REQUEST` → gọi `exit_cast_mode()` ngay lập tức rồi chuyển sang `PAUSED`.
- `player.died` → gọi `exit_cast_mode()` trước khi hiện `GAME_OVER`.
- Kết thúc mọi lượt `CASTING` (`PERFECT`, `SUCCESS`, `FIZZLE`, timeout).

---

## 5. Đặc tả Thuật toán các Module Cốt lõi

### 5.1. `floating_joystick.gd`
- Chỉ nhận `InputEventScreenTouch` / `InputEventScreenDrag` nằm trong `arena_touch_rect` (trên cụm 4 nút skill) và khi `state == NORMAL`.
- Lưu `active_touch_id` (tránh bị loạn đa điểm khi tay khác chạm mép).
- Trả về `move_vector: Vector2`: deadzone `6 px`, bán kính chuẩn `28 px`.
- Lắng nghe `EventBus.cast_mode_entered` → gọi `force_release()` xóa `active_touch_id`, ẩn graphic joystick và đặt `move_vector = Vector2.ZERO`.

### 5.2. `swipe_detector.gd` (Continuous Swipe + Discrete Flick)
- Đặt trên `CastOverlay` (`CanvasLayer` cao nhất), bỏ qua vùng biên `16 logical px` sát mép trái/phải màn hình để không xung đột cử chỉ Back của Android.
- **Thuật toán liên tục:**
  1. Khi `pressed == true`: lưu `touch_id`, `anchor_pos = event.position`, khởi tạo vệt sáng `Line2D` (giữ tối đa 18 điểm gần nhất).
  2. Trong `InputEventScreenDrag`: tính `delta = event.position - anchor_pos`.
  3. Nếu `delta.length() >= min_swipe_px` (khởi điểm `18 logical px` ≈ `72 px` trên 1080p, tinh chỉnh trên máy thật):
     - So góc `delta.angle()` với 4 trục (`0°, 90°, 180°, -90°`) với **nón dung sai rộng `±35°`**.
     - Nếu khớp rõ 1 hướng → `emit_signal("direction_swiped", dir)` và **dời `anchor_pos = event.position`** để nhận ngay mũi tên tiếp theo mà không cần nhấc tay.
  4. Khi `pressed == false`: kết thúc vệt sáng; cho phép người chơi đặt tay lại để vuốt tiếp mũi tên kế tiếp.

### 5.3. `combo_matcher.gd` (Thời gian thực + Nứt Ấn)
- **Không dùng `Timer` mặc định** (hoặc phải bật `ignore_time_scale = true`). Khuyến nghị đo trực tiếp bằng `Time.get_ticks_msec()` để chính xác tuyệt đối bất chấp biến động `Engine.time_scale`:
  - `deadline_ms = Time.get_ticks_msec() + int(skill.cast_time_sec * 1000.0)`
  - Khi **bắt đầu**: `current_index = 0`, `errors_used = 0`, `grace_left = 1 if combo.size() >= 4 else 0`.
  - Khi có `direction_swiped(dir)`:
    - **Đúng (`dir == combo[current_index]`):** tăng `current_index`, phát `EventBus.combo_step_matched(current_index, combo.size())`. Nếu đủ chuỗi → kiểm tra `is_perfect = (remaining_ratio > 0.5 and errors_used == 0)` → phát kết quả `PERFECT` hoặc `SUCCESS`.
    - **Sai:**
      - Nếu `grace_left > 0`: `grace_left -= 1`, `errors_used += 1`, **`deadline_ms -= 300`** (trừ `0.3s`), giữ nguyên `current_index`, phát `EventBus.combo_grace_cracked(current_index, deadline_ms)`. Nếu sau khi trừ mà `deadline_ms <= now_ms` → chuyển thành `FIZZLE`.
      - Nếu `grace_left == 0`: phát kết quả `FIZZLE` ngay lập tức.
- Hỗ trợ rút ngắn chuỗi động cho `OVERCHARGE` (cắt mũi tên đầu tiên của `cinder_meteor` khi kích hoạt).

### 5.4. `save_manager.gd`
Lưu file `user://save_v1.json` dạng JSON có `schema_version` để dễ nâng cấp ở v1.1:
```json
{
  "schema_version": 1,
  "gold": 0,
  "max_unlocked_stage": 1,
  "endless_best_wave": 0,
  "no_ads_purchased": false,
  "stat_levels": { "hp": 0, "auto_dmg": 0, "skill_power": 0, "mana_regen": 0 },
  "skill_levels": { "aegis_ward": 1, "cinder_meteor": 1 },
  "unlocked_skills": ["aegis_ward", "cinder_meteor"],
  "equipped_loadout": ["aegis_ward", "cinder_meteor"],
  "settings": { "sfx_volume": 1.0, "bgm_volume": 0.7, "haptics": true }
}
```
- Bọc đọc/ghi trong kiểm tra lỗi hợp lệ, ghi qua file tạm rồi rename (atomic write) tránh hỏng file save khi crash/hết pin.

### 5.5. `billing_manager.gd` & `ads_manager.gd`
- **Google Play Billing:** dùng plugin chính thức `GodotGooglePlayBilling` (xuất `.aab` qua Gradle Build Template với **OpenJDK 17** và Android SDK). SKU duy nhất ở v1.0: `remove_ads_once` (non-consumable).
- **Rewarded Ads:** tách sau interface chung (`show_rewarded(placement, on_rewarded)`). Nếu `GameState.no_ads_purchased == true`, gọi thẳng `on_rewarded.call()` ngay mà không mở SDK quảng cáo. Khi build debug/PC, trả mock thành công ngay để không kẹt luồng test.

---

## 6. EventBus Signals cốt lõi

```gdscript
# autoload/event_bus.gd
extends Node

signal cast_mode_entered(skill: SkillData, effective_combo: Array[int], grace_left: int)
signal cast_mode_exited(result: StringName)       # &"perfect", &"success", &"fizzle", &"cancel_sys"
signal combo_step_matched(step_index: int, total: int)
signal combo_grace_cracked(step_index: int, penalty_ms: int)
signal reaction_triggered(reaction_id: StringName, world_pos: Vector2)  # &"shatter", &"overcharge", &"overload"
signal glyph_charges_changed(current: int, max_count: int)
signal boss_clash_requested(boss: Node, combo: Array[int], duration_sec: float)
signal player_stats_changed(hp: float, max_hp: float, mana: float, max_mana: float)
signal gold_changed(total_gold: int)
signal wave_progressed(stage_idx: int, wave_idx: int, total_waves: int)
signal perk_selection_requested(choices: Array[PerkData])
```
