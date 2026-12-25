# Glyphcast — Hướng dẫn Pixel Art 16×16, UX 1 tay & Game Feel

> Mục tiêu: tạo phong cách hầm ngục **độ tương phản cao, cực dễ đọc trong tích tắc** trên màn hình điện thoại nhỏ, đồng thời tiết kiệm tối đa thời gian vẽ asset cho solo dev.

---

## 1. Quy chuẩn Pixel Art lưới 16×16 (Texel Consistency)

### 1.1. Kích thước Sprite chuẩn
- **Quy tắc bất biến:** 1 pixel trong sprite = 1 pixel trên viewport logic `270×480`. **Không scale lẻ** (`1.2×`, `1.35×`...) để tránh hiện tượng *mixel* (pixel méo kích thước khác nhau).

| Đối tượng | Kích thước khung | Ghi chú |
|---|---|---|
| Tile sàn & tường hầm ngục | `16×16` | Dùng `TileMapLayer` + Autotile 4–6 biến thể sàn nứt nhẹ |
| Nhân vật (`Runebreaker`) | `16×16` | Áo choàng/mũ sáng nổi bật trên nền tối, điểm sáng ở gậy phép |
| `Goblin`, `Bone Sniper`, `Bomber` | `16×16` | Hình khối (silhouette) khác nhau rõ rệt |
| `Ironbound Shielder`, `Hex Weaver` | `16×24` | Cao hơn để nhìn phát biết ngay mối đe dọa đặc biệt |
| Mini-Boss `Iron Warden` | `32×32` | Dáng to nặng, búa/chùy chiếm khung rõ ràng |
| Final Boss `Archlich Malakor` | `32×48` | Dáng cao uy nghi, áo choàng bay + trượng phát sáng |
| Icon chiêu thức (UI nút nổi) | `16×16` (scale nguyên `2×` → `32×32`) | Phủ viền sáng mảnh theo màu nguyên tố |
| Đạn & VFX nhỏ | `8×8` / `16×16` | Dùng additive blend / shader glow vừa phải |

### 1.2. Nguyên tắc Bảng màu Độ tương phản cao (High-Contrast Palette)
Chia rõ 4 tầng ưu tiên thị giác để người chơi **không bao giờ mất dấu nhân vật hay đạn**:
1. **Tầng nền (Sàn/Tường):** Tối, độ bão hòa thấp (`#161522` → `#262336` → `#34304a`). Không dùng màu đỏ/vàng/xanh neon trên sàn.
2. **Tầng thực thể (Nhân vật & Quái):** Viền ngoài đậm (`#0f0e17`), bên trong màu rõ rệt:
   - Nhân vật: Trắng bạc + Xanh ngọc (`#e8f7ff` / `#4ce0d2`).
   - Goblin: Xanh rêu sáng (`#7ab849`).
   - Shielder: Thép xám lạnh + viền đồng (`#9fb0c4` / `#d69b4e`).
   - Sniper: Xương trắng ngà + mắt đỏ (`#e5dcc5` / `#ff3b5c`).
   - Bomber: Tím than + lõi cam nhấp nháy (`#7a3fa0` / `#ff8826`).
   - Hex Weaver: Tím hồng huyền bí (`#c852ff`).
3. **Tầng nguy hiểm (Cảnh báo & Đạn địch):** Đỏ rực / Hồng neon (`#ff2e4c`, `#ff6b7a`) luôn sáng nhất khi không gồng chiêu.
4. **Tầng Ấn Chú (Màu theo nguyên tố):**
   - *Aegis (Khiên):* Vàng ánh kim (`#ffd447`)
   - *Cinder (Lửa):* Cam rực (`#ff6a26`)
   - *Breaker (Búa):* Trắng thép + Hổ phách (`#ffb84d`)
   - *Frost (Băng):* Xanh băng (`#5ce1ff`)
   - *Arc (Sét):* Xanh lam điện (`#6ca8ff`)
   - *Crimson (Huyết):* Đỏ thẫm phát sáng (`#ff3d7f`)

### 1.3. Ngân sách Animation tối giản cho solo dev
- **Idle:** `2–4 frames` (co giãn thở nhẹ).
- **Walk:** `4 frames` (kết hợp nghiêng nhẹ ±4° hoặc nảy trục Y theo nhịp).
- **Attack / Cast:** `2–3 frames`.
- **Hit / Hurt:** **Không cần vẽ frame** — dùng `hit_flash.gdshader` nháy trắng `0.08s` + squash/stretch (`scale 1.15×0.85` trong `0.06s`).
- **Death:** Tan rã thành particle pixel vuông (`CPUParticles2D` 8–12 hạt màu sprite gốc).
- **Đổ bóng tiếp đất:** 1 oval tối mờ dưới chân mọi thực thể để tạo cảm giác tách khỏi mặt sàn.

---

## 2. UX 1 tay & Công thái học trên Android

- **Kích thước nút kỹ năng tối thiểu:** `44×44 logical px` (tương đương ~`176×176 px` trên màn `1080p`, vừa chuẩn chạm ngón cái).
- **Bố trí cánh cung nhẹ:** 2 nút giữa (`[2]`, `[3]`) thấp hơn nhẹ hoặc đều nhau, cách mép đáy **≥ `24 logical px`** cộng `safe_area.bottom` để không bấm nhầm cử chỉ Home/Back của Android.
- **Vùng né Back gesture khi vuốt:** Trong `CastOverlay`, bỏ qua điểm bắt đầu vuốt nằm trong `16 logical px` sát mép trái/phải.
- **Cảnh báo trực quan khi Nứt Ấn (chiêu ≥ 4 mũi tên):** Hiện biểu tượng **1 hình thoi/khiên nhỏ (Crack Pip)** ngay dưới thanh đếm ngược. Khi dính lỗi 1 lần, nó **vỡ đôi**, cả thanh đếm ngược chớp đỏ và lùi lại `0.3s` — người chơi nhận ra ngay lập tức mà không cần đọc chữ.
- **Khả năng đọc trong Slow-mo:** Font pixel cỡ lớn (có viền tối dày), mũi tên `↑ ↓ ← →` thiết kế riêng `24×24` scale `2×` để không bao giờ mờ. Mũi tên đã vuốt đúng chuyển sáng vàng/nguyên tố + phóng to nảy nhẹ; mũi tên hiện tại nhịp tim (pulse).
- **Nền nút hồi chiêu:** Quét đồng hồ radial hoặc lớp mờ chạy từ trên xuống + số giây còn lại rõ ràng; khi hết CD và đủ Mana → nháy viền sáng mảnh `0.15s`.

---

## 3. Bảng Game Feel & Phản hồi Đa giác quan (Juice)

Mỗi thao tác quan trọng phải đồng bộ đủ **Hình ảnh + Âm thanh + Rung (Haptic)** để tạo cảm giác "đã tay":

| Sự kiện | Hình ảnh / Camera | Âm thanh (Audio) | Rung (`Input.vibrate_handheld`) |
|---|---|---|---|
| **Vào `CASTING`** | Tối nền ~65% (`0.07s`), vòng dự báo `Smart Auto-Aim` hiện lên | Tiếng *whoosh* hút khí + **Low-Pass Filter hạ xuống `800 Hz`** | `12 ms` (nhẹ) |
| **Vuốt đúng 1 mũi tên** | Mũi tên lóe sáng + vệt `Line2D` bùng hạt | Tiếng khắc ấn với **Pitch Escalation**: `1.0 → 1.15 → 1.3 → 1.45 → 1.6` | `15 ms` |
| **`GRACE CRACK` (Nứt Ấn)** | Mũi tên rung ngang + vết nứt đá + trừ `0.3s` trên thanh | Tiếng đá rạn *crak!* trầm đục | `45 ms` (giật cảnh báo) |
| **`SUCCESS`** | Tắt tối, nổ VFX, **Hitstop `0.04s`**, rung màn nhẹ | Mở Low-Pass về `20,000 Hz` + SFX tung chiêu | `28 ms` |
| **`PERFECT!`** | Chữ `PERFECT!` vàng + tia sáng + **Hitstop `0.06s`**, rung vừa | SFX chiêu + tiếng chuông pha lê sắc nét | `45 ms` |
| **`AWAKENED` (3 Ngọc)** | Viền màn chớp sáng + FX to +25% + **Hitstop `0.08s`** | Hợp âm đồng vang + bass punch | `70 ms` |
| **`SHATTER` / `OVERLOAD`** | Chữ nổi lớn + particle văng tứ tung + **Hitstop `0.06s`** | Tiếng băng vỡ / sét nổ đặc trưng | `50 ms` |
| **`GLYPH CLASH!` thắng** | Màn hình nứt vỡ, Boss văng ngược + chớp trắng `0.08s` | Tiếng kính vỡ vang + kèn trận | `90 ms` |
| **`FIZZLE` (Xịt chiêu)** | Khói xám quanh nhân vật, thoát tối ngay | Tiếng xì hơi phép thuật (*pfssht*) | `25 ms` |

### Quy tắc tôn trọng người chơi
- Cho phép **tắt rung (Haptics)** trong Settings.
- Giới hạn camera shake tối đa `4–6 logical px` (không gây say chuyển động).
- Giới hạn số floating damage text hiển thị đồng thời (`≤ 20`) và gộp particle khi quái đông để khóa ổn định **60 FPS** trên máy Android tầm trung.
