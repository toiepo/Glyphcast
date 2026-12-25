# Glyphcast — Bảng Thông Số Cân Bằng (Game Balance Tables)

> Các con số dưới đây dùng hệ tọa độ logic **`270×480`** (Pixel Art lưới 16×16) để chuyển trực tiếp thành file `.tres` trong Godot 4. Đây là thông số khởi điểm (Baseline v1.0) và sẽ được tinh chỉnh sau playtest Tuần 1 & Tuần 7.

---

## 1. Chỉ số Nhân vật & Meta-Upgrade (Sảnh chính)

### 1.1. Chỉ số gốc (Level 0)
| Chỉ số | Giá trị gốc | Ghi chú |
|---|---|---|
| `max_hp` | `100` | Đủ chịu 5–6 đòn Goblin hoặc 2 đòn Sniper khi chưa nâng cấp |
| `move_speed` | `82 px/s` | Nhanh hơn Goblin thường (`44–56 px/s`) để thả diều hiệu quả |
| `auto_attack_dmg` | `10` | Bắn tia phép đơn mục tiêu, xuyên 0 |
| `auto_attack_rate` | `1.6 đòn/s` | DPS cơ bản ≈ `16/s` |
| `auto_attack_range` | `115 px` | ~42% chiều rộng đấu trường (115/270) |
| `projectile_speed` | `220 px/s` | Đảm bảo bắn trúng quái nhanh |
| `max_mana` | `100` | Đủ cast 3–4 chiêu liên hoàn trong tình huống nguy cấp |
| `mana_regen_passive` | `3.0 / s` | Hồi nền chậm |
| `mana_on_hit` | `+2 / đòn trúng` | Tổng hồi thực tế khi đang bắn ≈ `6.2 Mana/s` |
| `parry_mana_bonus` | `+25 Mana` | Thưởng tức thì khi Khiên phản đòn thành công |
| `hit_invuln_duration` | `0.45 s` | Miễn thương ngắn sau khi trúng đòn để tránh chết sốc |

### 1.2. Nâng cấp vĩnh viễn 4 chỉ số (Max Lv 15)
Công thức giá nâng cấp từ cấp `L` lên `L+1`: `cost = round(base_cost * pow(1.35, L))`

| Chỉ số | Mỗi cấp tăng | Max (Lv 15) | `base_cost` (Vàng) | Tổng giá Lv 0→15 |
|---|---|---|---|---|
| **Máu tối đa (HP)** | `+15 HP` | `325 HP` | `40` | ~`10,200` |
| **Sát thương đánh thường** | `+2.5 DMG` | `47.5 DMG` | `45` | ~`11,480` |
| **Sức mạnh chiêu vuốt** | `+8% Skill DMG` | `+120%` (×2.2) | `55` | ~`14,030` |
| **Tốc độ hồi Mana** | `+0.35/s` & `+0.2/hit` | `8.25/s` & `+5/hit` | `50` | ~`12,750` |

> **Kiểm tra kinh tế:** 10 màn thường + 1 lần thua/luyện lại rơi tổng khoảng `4,500–6,000` Vàng (chưa tính x2 quảng cáo), vừa đủ nâng đều lên **Lv 8–10** để hạ Boss Màn 10, giữ động lực cày **Endless Abyss** lên max Lv 15.

---

## 2. Bảng 6 Chiêu Thức (Loadout chọn 4/6)

Quy ước:
- **Grace Error (Nứt Ấn):** chỉ kích hoạt khi `combo.size() >= 4` → `arc_tempest` và `crimson_siphon` có **1 lần Nứt Ấn** (sai lần 1: mất `PERFECT`, trừ `0.3s`).
- **`PERFECT!` bonus:** `+20%` sát thương/hồi máu/khiên & `+1 Ngọc Ấn`.
- **`AWAKENED` (3 Ngọc Ấn):** `+35%` hiệu quả & Hitstop `0.08s`.
- **Nâng cấp chiêu (Lv 1 → 5):** mỗi cấp `+15% DMG/hiệu quả` và `-0.25s CD` (tối thiểu `50%` CD gốc); giá nâng cấp: `120 / 280 / 560 / 1000` Vàng.

| ID (`SkillData`) | Tên chiêu | Chuỗi | Thời gian gồng | Nứt Ấn | Mana | CD gốc | Hiệu quả gốc (Lv 1) | Smart Target | Phản ứng / Status | Mở khóa |
|---|---|---|---|---|---|---|---|---|---|---|
| `aegis_ward` | **Khiên Phản Đòn** (*Aegis*) | `↓ ↓` | `1.2s` | Không | `15` | `4.5s` | Bật khiên `0.8s`; phản **150% dmg** đạn/đòn đỏ; **choáng `1.6s`**; hồi `+25 Mana` | Quanh nhân vật (`r = 28px`) | Tạo cờ **`OVERCHARGE`** (`3.5s`) | Màn 1 |
| `cinder_meteor` | **Cầu Lửa** (*Cinder*) | `← → ↑` | `1.8s` | Không | `25` | `6.0s` | Nổ AOE `r = 46px`, **`55 DMG`**, thiêu đốt **`8 DMG/s` trong `3.0s`** | Cụm quái đông nhất (`r ≤ 160px`) | Gây **`Burn`**; hưởng `OVERCHARGE` | Màn 1 |
| `titan_breaker` | **Búa Phá Giáp** (*Breaker*) | `↑ ↑ ↓` | `1.6s` | Không | `25` | `5.5s` | Đập AOE `r = 38px`, **`60 DMG`**, phá sạch khiên/giáp, **`Exposed` (+40% dmg đánh thường trong `4.0s`)** | Ưu tiên `Frozen`/khiên gần nhất | Kích nổ **`SHATTER`**; gây **`Exposed`** | Màn 2 |
| `frost_nova` | **Sóng Băng** (*Frost Nova*) | `↓ ← →` | `1.7s` | Không | `25` | `6.5s` | Vòng `r = 68px`, **`30 DMG`**, đẩy lùi `40px`, **đóng băng `2.2s`** (Boss: làm chậm 50%) | Quanh nhân vật | Gây **`Frozen`** | Màn 4 |
| `arc_tempest` | **Chuỗi Sét** (*Arc Tempest*) | `→ ← → ↑` | `2.1s` | **Có (1 lần)** | `35` | `8.0s` | Giật **5 mục tiêu**, **`48 DMG`/mục tiêu** (giảm 10% mỗi nhảy, tối thiểu 60%), **làm choáng nhẹ `0.4s`** | Ưu tiên `Burn` hoặc hàng sau | Kích nổ **`OVERLOAD`**; gây **`Shocked`** | Màn 6 |
| `crimson_siphon` | **Huyết Ấn** (*Crimson Siphon*) | `↑ ↓ ↑ ↓` | `2.2s` | **Có (1 lần)** | `40` | `11.0s` | Rút máu tối đa **8 quái**: **`40 DMG`/quái**, hồi **`12%` HP gốc + `3%` mỗi quái dính hiệu ứng xấu** (tối đa `35% Max HP`) | Toàn đấu trường (ưu tiên có status) | Xóa hiệu ứng để hồi máu vượt trội | Màn 8 |

### Hệ số Phản ứng Cộng hưởng Ấn chú
| Phản ứng | Điều kiện | Sát thương / Hiệu quả bổ sung |
|---|---|---|
| **`SHATTER`** | `titan_breaker` trúng quái `Frozen` | Nổ `r = 44px`, gây **`15% Max HP`** quái thường (`4% Max HP` với Boss), xóa `Frozen`. |
| **`OVERCHARGE`** | Cast `cinder_meteor` khi có cờ `OVERCHARGE` | Bỏ qua mũi tên đầu (`→ ↑`), **`+30%` bán kính nổ (`60px`)**, **`+20% DMG`**. |
| **`OVERLOAD`** | `arc_tempest` trúng quái `Burn` | Nhảy thêm **`+2 mục tiêu` (tổng 7)**, **`+25% DMG`**, **ngắt động tác gồng đòn** (Sniper/Hex Weaver/Boss thường). |

---

## 3. Bảng 5 Loại Quái (Regular Enemies)

| ID (`EnemyData`) | Tên quái | Sprite | HP gốc | Speed (px/s) | DMG | Vàng | Hành vi & Cơ chế đặc biệt | Chiêu khắc chế chính |
|---|---|---|---|---|---|---|---|---|
| `goblin_swarmer` | **Goblin Đàn** | `16×16` | `28` | `52` | `10` | `4` | Chạy thẳng theo bầy 6–10 con áp sát nhân vật; đánh cận chiến nhanh (`1.0s/đòn`). | `Cầu Lửa`, `Sóng Băng` |
| `ironbound_shielder` | **Kỵ Sĩ Khiên Sắt** | `16×24` | `95` | `30` | `18` | `10` | Cầm khiên lớn chắn mặt trước: **giảm `80%` sát thương đánh thường** cho tới khi bị phá giáp (`titan_breaker` hoặc `SHATTER`). | `Búa Phá Giáp`, `SHATTER` |
| `bone_sniper` | **Xạ Thủ Xương** | `16×16` | `45` | `26` | `24` | `9` | Giữ khoảng cách `110–150px` phía trên/biên, **vẽ tia ngắm đỏ `2.0s`** rồi bắn đạn nhanh (`190 px/s`). | `Khiên Phản Đòn`, `Chuỗi Sét` |
| `blight_bomber` | **Quái Cảm Tử** | `16×16` | `38` | `64` | `35` (nổ) | `8` | Lao thẳng vào nhân vật; **nhấp nháy rồi phát nổ** (`r = 34px`) sau `0.8s` khi đến gần **hoặc ngay khi chết** nếu không bị đẩy lùi/đóng băng trước. | `Sóng Băng` (đẩy lùi), di chuyển né |
| `hex_weaver` | **Pháp Sư Hắc Ám** | `16×24` | `70` | `24` | `12` | `14` | Đứng tít hàng sau, mỗi `4.5s` gồng `1.5s` để **buff tốc độ `+35%` + khiên phép 25 HP** cho 3 đồng minh gần nhất. | `Chuỗi Sét` (`OVERLOAD` ngắt gồng) |

---

## 4. Bảng 2 Boss

### 4.1. Mini-Boss Màn 5: `iron_warden` — Cai Ngục Sắt
- **Sprite:** `32×32` | **HP gốc:** `650` | **Speed:** `32 px/s` | **Thưởng vàng:** `160`
- **Phase 1 (100% → 50% HP):**
  - Mỗi `5s`: **Đập Chùy Cảnh Báo Đỏ** (hiện vòng đỏ `r = 46px` dưới vị trí người chơi, gồng `1.8s`, DMG `32`). *Phản đòn bằng `Khiên` làm Boss choáng `1.8s`.*
  - Khi mở màn & 70% HP: Triệu hồi `2 × Kỵ Sĩ Khiên Sắt`.
- **Phase 2 (< 50% HP):**
  - Tăng tốc nhẹ (`40 px/s`), kích hoạt **Lao Húc 2 Nhịp** (vẽ vạch đường đỏ dài `1.4s` trước mỗi nhịp, DMG `36`). Phản đòn trúng bất kỳ nhịp nào khiến Boss **húc trượt choáng `2.2s`**, nhận `+30%` sát thương.

### 4.2. Final Boss Màn 10: `archlich_malakor` — Chúa Tể Ấn Cổ
- **Sprite:** `32×48` | **HP gốc:** `1600` | **Speed:** `28 px/s` | **Thưởng vàng:** `450`
- **Phase 1 (100% → 65% HP):** Dịch chuyển ngắn mỗi `7s`, thả `3 Goblin + 2 Xạ thủ` định kỳ, bắn **3 Cầu Hắc Ám** hình quạt (`DMG 22`, phản được bằng `Khiên`).
- **Phase 2 (65% → 30% HP):** Dựng **Giáp Băng** (`250 HP` khiên, giảm `70%` dmg đánh thường) — bắt buộc phá bằng `Búa Phá Giáp` hoặc `SHATTER`; đồng thời gọi `1 Hex Weaver` + `2 Bomber`.
- **Phase 3 (< 30% HP) — `GLYPH CLASH!`:**
  - Boss bay về giữa trên màn hình, tụ **Tuyệt Chiêu Hắc Ấn** (`1.5s` báo trước viền đỏ).
  - Nút **`CLASH!`** sáng lên: chuỗi đỏ **`← → ↑ ↓ ↑`** (`5 mũi tên`, **`2.4s`**, **có 1 lần Nứt Ấn**).
  - **Thắng:** Boss mất `180 HP` + **choáng `3.0s`** + nhận **`200%` sát thương**.
  - **Thua:** Nhân vật chịu `55 DMG` + mất toàn bộ Ngọc Ấn đang có. (Có thể lặp lại mỗi `18s` nếu chưa hạ được Boss.)

---

## 5. Lộ trình 10 Màn & Công thức Endless

Mỗi màn thường có **2 lượt chọn thẻ Roguelike** cố định (ngay sau Wave 2 và ngay trước Wave cuối/Boss, riêng Màn 1 & 2 chưa bật để tập trung học cơ chế cốt lõi).

| Màn | Số Wave | Hệ số HP quái | Thành phần chính | Mốc chọn thẻ | Thưởng Vàng |
|---|---|---|---|---|---|
| **1** | 3 | `0.85×` | Goblin (6–8/wave), 1 Sniper ở W2–W3 | Không | `100` |
| **2** | 3 | `1.00×` | Goblin + Shielder (1–2/wave) + Sniper | Không | `130` |
| **3** | 4 | `1.10×` | Goblin + Shielder + Sniper (bắt đầu đông) | Sau W2 | `160` |
| **4** | 4 | `1.20×` | Thêm **Blight Bomber** + Goblin đàn dày | Sau W2, W3 | `190` |
| **5** | 3 | `1.25×` | W1–W2 hỗn hợp, W3: **Mini-Boss `Iron Warden`** | Sau W2 | `280` |
| **6** | 4 | `1.35×` | Thêm **Hex Weaver** + Shielder + Sniper | Sau W2, W3 | `240` |
| **7** | 4 | `1.50×` | Đàn Goblin tốc độ cao + Bomber + Hex Weaver | Sau W2, W3 | `270` |
| **8** | 5 | `1.60×` | Áp lực đa hướng: nhiều Sniper + Shielder kép | Sau W2, W4 | `310` |
| **9** | 5 | `1.75×` | Đợt tinh nhuệ hỗn hợp toàn bộ 5 loại quái | Sau W2, W4 | `360` |
| **10** | 4 | `1.85×` | W1–W3 hộ vệ tinh nhuệ, W4: **Boss `Archlich Malakor`** | Sau W2, W3 | `650` |

### Công thức Endless Abyss (mở sau Màn 10)
- **Hệ số HP quái theo Wave `w`:** `hp_mult = 1.0 + 0.18 * (w - 1)` (bắt đầu từ mốc HP ≈ Màn 6).
- **Hệ số DMG quái:** `dmg_mult = 1.0 + 0.08 * (w - 1)` (cap mềm để không bị one-shot vô lý).
- **Nhịp độ:** Mỗi **3 Wave** chọn 1 thẻ Roguelike; mỗi **5 Wave** xuất hiện `Iron Warden` (scale); mỗi **10 Wave** xuất hiện `Archlich Malakor` (scale).
- **Thưởng Vàng Endless:** `18 * w + (50 nếu hạ Boss)`.

---

## 6. Bảng 18 Thẻ Tăng Cường Roguelike (Perk Pool)

Mỗi lượt bốc ngẫu nhiên 3 thẻ không trùng (tỉ lệ: `55%` Common, `30%` Rare, `15%` Epic/Synergy).

### Common (6 thẻ)
1. **Cung Bật Nhanh:** `+25%` tốc độ đánh thường.
2. **Đạn Sắc Bén:** `+25%` sát thương đánh thường.
3. **Suối Mana:** `+2.0 Mana/s` hồi nền & `+1 Mana/hit`.
4. **Bước Gió:** `+18%` tốc độ di chuyển trong màn.
5. **Bình Máu Dự Phòng:** Hồi ngay `30% Max HP` và tăng `+20 Max HP`.
6. **Gồng Chớp Nhoáng:** `+0.35s` thời gian gồng cho mọi chiêu.

### Rare (6 thẻ)
7. **Tia Đôi:** Đánh thường có `28%` cơ hội bắn ra **2 tia** cùng lúc.
8. **Lửa Tràn Bờ:** `Cầu Lửa` tăng `+25%` bán kính nổ & `Burn` tăng `+50%` sát thương.
9. **Chùy Lôi Đình:** `Búa Phá Giáp` giảm `22%` hồi chiêu & `+20%` sát thương.
10. **Mùa Đông Dài:** `Sóng Băng` kéo dài đóng băng `+1.0s` & tăng `+20%` bán kính.
11. **Phản Kích Trị Liệu:** `Khiên Phản Đòn` thành công hồi **`12% Max HP`**.
12. **Lôi Chuỗi Vô Tận:** `Chuỗi Sét` nhảy thêm `+2` mục tiêu.

### Epic / Synergy (6 thẻ)
13. **Ấn Chú Rực Cháy (`SHATTER+`):** Phản ứng `SHATTER` tăng **`+60%`** sát thương nổ & lan sang **2 lần nổ nhỏ**.
14. **Hỏa Khiên Liên Hoàn (`OVERCHARGE+`):** `OVERCHARGE` giúp `Cầu Lửa` **không tốn Mana** và giảm `30%` CD trong `4s`.
15. **Sấm Bão Dị Thường (`OVERLOAD+`):** Phản ứng `OVERLOAD` tự **gây `Exposed`** cho mọi mục tiêu bị giật.
16. **Dòng Chảy Hoàn Mỹ:** Đạt `PERFECT!` giúp **giảm `1.0s` hồi chiêu** của 3 chiêu còn lại & tích Ngọc Ấn nhanh gấp đôi ở lần đầu mỗi Wave.
17. **Mạng Sống Ấn Cổ:** Mỗi màn miễn **1 đòn chí mạng**, tự đẩy lùi toàn bộ quái + bật khiên bất tử `1.5s`.
18. **Hút Hồn Ấn Chú:** Hạ quái bằng kỹ năng hồi **`+6 Mana`** & **`+3 HP`** (tối đa `20 HP/wave`).
