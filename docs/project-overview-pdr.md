# Glyphcast — Tài liệu Thiết kế Sản phẩm (GDD / PDR)

> **Phiên bản:** v1.0 (Khóa thiết kế tiền sản xuất)
> **Nền tảng:** Android (Google Play) | **Engine:** Godot 4 (GDScript) | **Đồ họa:** Pixel Art 16×16 (màn dọc 9:16, base `270×480`)

---

## 1. Tổng quan sản phẩm & Trụ cột thiết kế

**Glyphcast** là game **2D Action RPG-lite** kết hợp **né tránh thả diều bằng 1 tay** và **niệm chú bằng cử chỉ vuốt trong slow-motion**. Mỗi màn chơi kéo dài ~60–90 giây: quái vật tràn vào theo 3–5 đợt (Waves) kết thúc bằng Mini-Boss hoặc Boss; giữa trận người chơi chọn thẻ tăng cường Roguelike; sau màn dùng vàng nâng cấp chỉ số & mở khóa chiêu thức.

### Trụ cột thiết kế (Core Pillars)
1. **Nhanh, gọn, 1 tay thực thụ:** Di chuyển + đánh thường mượt bằng ngón cái; không cần 2 tay, không cần ngắm thủ công khi tung chiêu.
2. **Khoảnh khắc "Đóng băng thời gian" đã tay:** Mỗi lần bấm kỹ năng biến cả màn hình thành sân khấu của riêng người chơi — tối màn hình, âm thanh trầm lại, vuốt zic-zac liền mạch rồi bùng nổ Hitstop + rung màn hình.
3. **Khắc chế rõ ràng thay vì spam 1 chiêu:** Quái vật bắt buộc người chơi dùng đúng vai trò chiêu thức (phá giáp, phản đạn, đẩy lùi, dọn đàn, tỉa hàng sau) và kết hợp **Cộng hưởng Ấn chú**.
4. **Căng thẳng công bằng:** Không có hủy miễn phí để câu giờ slow-mo, nhưng có **1 lần Nứt Ấn** cho chuỗi dài (≥ 4 mũi tên) để giảm ức chế trượt ngón cái trên màn cảm ứng.
5. **Phạm vi kỷ luật cho solo dev:** 1 Chương 10 màn + Endless, 6 chiêu (loadout 4), 5 quái, 2 Boss, lưới Pixel Art 16×16. Không cốt truyện dài, không túi đồ rườm rà, không multiplayer ở v1.0.

---

## 2. Không gian đấu trường & Cơ chế Điều khiển 1 tay

### 2.1. Bố cục màn hình dọc 9:16 (hỗ trợ 19.5:9 / 20:9)

```text
┌─────────────────────────────┐  ← Safe Area trên (né camera nốt ruồi/notch)
│ ♥ 100/100  ◆ 80/100  🪙 450 │  ← Top HUD gọn: HP, Mana, Vàng
│      STAGE 5 - WAVE 2/3     │  ← Tiến độ màn + thanh HP Boss (khi có)
├─────────────────────────────┤
│ ▓▓▓▓▓▓ Tường hầm ngục ▓▓▓▓▓ │  ← Vùng xuất hiện quái (hàng sau/cạnh)
│                             │
│    [Đấu trường Top-Down]    │  ← Nhân vật di chuyển tự do 360°
│     (Vùng chạm Floating     │     + Chạm giữ kéo để chạy (Joystick ảo)
│      Virtual Joystick)      │     + Auto-Attack khóa quái gần nhất
│                             │
│            (🧙)             │  ← Nhân vật + 3 Ngọc Ấn bay quanh
│       ╭─ Floating Joy ─╮    │  ← Chỉ hiện mờ nơi ngón tay vừa chạm
│                             │
│    [🛡️]   [🔥]   [🔨]   [❄️] │  ← 4 nút skill nổi hình cánh cung nhẹ
├─────────────────────────────┤     (kích thước tối thiểu 44×44 logical px)
│        (Safe Area đáy)      │  ← Chừa trống ≥ 24 logical px (~96px/1080p)
└─────────────────────────────┘     để né cử chỉ vuốt Home/Back Android
```

Khi vào trạng thái **Gồng Chiêu (`CASTING`)**:
- Phủ lớp tối mờ **~65%** lên toàn đấu trường.
- **Toàn bộ màn hình** (trừ viền mép an toàn 16 logical px hai bên để tránh Back gesture của Android) trở thành vùng vuốt.
- Chuỗi mũi tên cỡ lớn (`↑ ↓ ← →`) + thanh đếm ngược thời gian thực + số lần Nứt Ấn (nếu chiêu ≥ 4 mũi tên) hiện ngay trung tâm.

### 2.2. Floating Virtual Joystick & Auto-Attack
- **Vùng kích hoạt:** Chạm và giữ tại bất kỳ đâu trong khu vực đấu trường (bên trên cụm 4 nút skill). Tâm joystick xuất hiện ngay tại điểm chạm đầu tiên, nhấc tay là biến mất → không chiếm diện tích hiển thị cố định.
- **Di chuyển:** Vector chuẩn hóa 360° (deadzone `6 logical px`, bán kính kéo tối đa `28 logical px`), tốc độ nền `82 px/s` (theo hệ `270×480`). Kẹp giới hạn trong tường hầm ngục để không kẹt góc.
- **Auto-Attack liên tục:** Nhân vật tự bắn tia phép về phía **mục tiêu gần nhất trong tầm (`115 px`)**, kể cả khi đang chạy né (không có hình phạt giảm tốc khi bắn). Dưới chân quái đang bị khóa hiện vòng ngắm mảnh để người chơi biết đòn thường đi đâu.
- **Lợi thế lối chơi:** Vì di chuyển được, người chơi có thể **thả diều (kiting)** gom đàn Goblin thành cụm trước khi xả `Cầu Lửa`, né tia ngắm của `Bone Sniper` khi `Khiên` đang hồi, hoặc chạy khỏi vòng nổ của `Blight Bomber`.

### 2.3. Chuyển giao Input (Input Handoff)
Chạm vào 1 trong 4 nút skill (khi đủ Mana và hết CD) sẽ thực hiện chuỗi nguyên tử trong cùng 1 frame:
1. **Ngắt ngay Floating Joystick** (xóa `touch_id` đang giữ, đặt `velocity = Vector2.ZERO`).
2. Chuyển state machine từ `NORMAL` → `CASTING` và bật `CastOverlay` (`CanvasLayer` trên cùng) để chặn chạm nhầm xuống nút skill hay joystick.
3. Dùng `Tween` (`set_ignore_time_scale(true)`) hạ `Engine.time_scale` từ `1.0` → `0.15` trong `0.07s` và kéo Audio Low-Pass Filter xuống `800 Hz`.
4. Chấp nhận **cú chạm mới (hoặc vuốt ngay sau khi bấm nút)** bằng `touch_id` riêng trên `CastOverlay`. Khi thoát `CASTING`, người chơi phải **chạm lại** để bật joystick (tránh tình trạng ngón tay còn dính từ cú vuốt làm nhân vật tự chạy bậy).

### 2.4. Smart Auto-Aim cho kỹ năng
Để người chơi dồn 100% sự tập trung vào vuốt chuỗi trong slow-mo, mọi chiêu đều tự chọn mục tiêu thông minh:

| Nhóm chiêu | Quy tắc tự chọn tâm / mục tiêu |
|---|---|
| **Cầu Lửa (`cinder_meteor`)** | Tâm của **cụm quái đông nhất** trong tầm `160 px` (fallback: quái gần nhất). Hiện vòng chấm mờ dự báo vị trí nổ ngay khi vào `CASTING`. |
| **Búa Phá Giáp (`titan_breaker`)** | Ưu tiên **quái đang có `Frozen`** hoặc **khiên/giáp (`Shielder`, Boss giáp băng)** gần nhất; fallback: quái gần nhất trong `120 px`. |
| **Sóng Băng (`frost_nova`)** | Tâm đặt tại **chính nhân vật** (đẩy lùi + đóng băng mọi quái quanh mình để thoát vây). |
| **Chuỗi Sét (`arc_tempest`)** | Mục tiêu đầu ưu tiên **quái đang `Burn`** hoặc **hàng sau (`Sniper`, `Hex Weaver`)**; lan sang quái gần nhất chưa trúng. |
| **Khiên Phản Đòn (`aegis_ward`)** | Kích hoạt vòng khiên quanh nhân vật trong `0.8s`; tự bắt & phản lại mọi đạn/đòn cận chiến cảnh báo đỏ chạm vào vòng. |
| **Huyết Ấn (`crimson_siphon`)** | Rút máu toàn đấu trường từ tối đa 8 quái (ưu tiên quái đang dính hiệu ứng xấu). |

---

## 3. Cơ chế Gồng Chiêu, Luật Nứt Ấn & Thưởng–Phạt

### 3.1. Nguyên tắc vàng
- **Không có nút hủy miễn phí:** Một khi đã bấm gồng chiêu, người chơi **bắt buộc** phải hoàn thành chuỗi hoặc chịu hết giờ để ngăn exploit bật/tắt slow-mo câu giờ.
- **Nhịp gồng khỏe khoắn:** Cân bằng CD & Mana sao cho tần suất gồng chiêu trung bình khoảng **4–6 giây/lần**, tránh nhấp nháy tối/sáng gây mỏi mắt.
- **Vuốt liên tục (Continuous Swipe):** Người chơi không cần nhấc ngón tay giữa các mũi tên; chỉ cần vẽ liền mạch zic-zac theo chuỗi (đồng thời vẫn hỗ trợ vuốt từng nhát rời).

### 3.2. Bảng luật thưởng – phạt (có Grace Error)

| Kết quả | Điều kiện kích hoạt | Phản hồi hình/âm/rung | Hồi chiêu & Tài nguyên |
|---|---|---|---|
| **`PERFECT!`** | Hoàn thành đúng toàn bộ chuỗi khi thời gian thực còn **> 50%** VÀ **0 lần Nứt Ấn** (`errors_used == 0`). | Chữ `PERFECT!` vàng rực, tắt tối + về `1.0×` tức thì, Hitstop `0.06s`, rung mạnh, SFX uy lực. | `100% CD`, trừ đủ Mana. Tung chiêu với **+20% sát thương** (hoặc +20% thời gian choáng/hồi máu) và **+1 Ngọc Ấn**. |
| **`SUCCESS`** | Hoàn thành đúng toàn bộ chuỗi trước khi hết giờ (còn ≤ 50% thời gian, hoặc đã dính 1 Nứt Ấn ở chiêu ≥ 4 mũi tên). | Tắt tối + về `1.0×`, Hitstop `0.04s`, rung vừa, SFX chuẩn. | `100% CD`, trừ đủ Mana. Tung chiêu ở `100%` sức mạnh gốc. |
| **`GRACE CRACK` (Nứt Ấn)** | **Chỉ áp dụng cho chiêu ≥ 4 mũi tên** (và Đấu Ấn Boss): vuốt sai hướng **lần đầu tiên**. | Mũi tên hiện tại nháy đỏ + **nứt đá**, **trừ `0.3s`** thời gian thực còn lại, rung ngắn cảnh báo, SFX đá rạn. **Giữ nguyên tiến độ chuỗi** để vuốt lại đúng mũi tên đó. | Đánh mất quyền `PERFECT!` cho lần cast này. Sai thêm lần nữa → `FIZZLE`. |
| **`FIZZLE` (Xịt chiêu)** | Vuốt sai **lần 1** (với chiêu 2–3 mũi tên), vuốt sai **lần 2** (với chiêu ≥ 4 mũi tên), hoặc **hết giờ** đếm ngược. | Khói xám nhỏ quanh nhân vật, âm thanh xịt phép, rung nhẹ, thoát ngay về `NORMAL` (`1.0×`). | **Không tung chiêu**. Chịu **`50% CD` gốc**, **hoàn `50% Mana`** (tránh phạt kép quá nặng). Mất **1 Ngọc Ấn** (nếu có). |

---

## 4. Cơ chế tạo bản sắc (Depth Systems)

### 4.1. Ba Phản ứng Cộng hưởng Ấn chú (Glyph Reactions)
Mọi quái đều có `StatusComponent` lưu 4 trạng thái ngắn (`Frozen`, `Burn`, `Exposed`, `Shocked`). Kết hợp đúng thứ tự tạo hiệu ứng bùng nổ với chữ nổi và Hitstop:

| Phản ứng | Cách kích hoạt | Hiệu ứng chiến thuật |
|---|---|---|
| **`SHATTER` (Vỡ Băng)** | *Sóng Băng* (`Frozen`) → *Búa Phá Giáp* | Quái băng vỡ tan, gây nổ sát thương **15% Max HP** (Boss: 4% Max HP) lan ra bán kính `44 px` và phá sạch giáp khiên. |
| **`OVERCHARGE` (Phản Hỏa)** | *Khiên Phản Đòn* chặn đòn thành công → *Cầu Lửa* (trong `3.5s`) | Chiêu Cầu Lửa **tự bỏ qua mũi tên đầu tiên** (`→ ↑` thay vì `← → ↑`) và tăng **+30% bán kính nổ** + **+20% sát thương**. |
| **`OVERLOAD` (Bão Tích Điện)** | *Cầu Lửa* (`Burn`) → *Chuỗi Sét* | Sét giật vào mục tiêu đang cháy sẽ **lan thêm +2 mục tiêu**, gây **+25% sát thương** và **ngắt ngay** động tác gồng đòn của quái/Sniper/Pháp sư. |

### 4.2. Thanh Nhịp Ấn Hoàn Mỹ (`Glyph Charge / Flow`)
- Mỗi lần cast đạt **`PERFECT!`**, nhân vật tích **1 Ngọc Ấn** bay xoay quanh người (tối đa **3 viên**).
- Khi đủ **3 viên**, chiêu kế tiếp tự động thăng hoa thành **`AWAKENED GLYPH`** (tiêu hao cả 3 viên):
  - **+35% sát thương / hiệu quả**, kích thước FX lớn hơn 25%, Hitstop kéo dài **`0.08s`**, SFX cao trào có tiếng chuông đồng vang.
- Bị dính đòn Boss (mất ≥ 15% HP) hoặc bị `FIZZLE` sẽ làm mất **1 Ngọc Ấn**.

### 4.3. Đấu Ấn Boss (`GLYPH CLASH!`)
- Khi Boss ở Phase cuối tụ Tuyệt Chiêu (được báo trước `1.5s` bằng viền màn hình đỏ và vòng năng lượng co lại), biểu tượng **`CLASH!`** sáng rực giữa màn hình.
- Người chơi chạm `CLASH!` (hoặc tự kích hoạt khi Boss tụ xong nếu muốn ép nhịp): vào chế độ slow-mo đặc biệt với **chuỗi ấn đỏ 5 mũi tên** (`← → ↑ ↓ ↑` trong `2.4s`, **có 1 lần Nứt Ấn**).
- **Thắng:** Boss bị **Phá Ấn** → văng ngược, **choáng `3.0s`**, nhận **`200%` sát thương** từ mọi nguồn, rớt nhiều hạt Mana, màn hình nứt vỡ cực đã (cảnh đắt giá nhất để quay clip TikTok/Shorts).
- **Thua (sai 2 lần / hết giờ):** Nhân vật dính sát thương lớn từ Tuyệt Chiêu và mất toàn bộ Ngọc Ấn đang tích.

---

## 5. Kịch bản & Cách chơi chi tiết

### 5.1. Bối cảnh tối giản
Bạn vào vai **Người Phá Ấn (Runebreaker)** tiến sâu xuống 10 tầng của *Hầm Ngục Ấn Cổ* để phong ấn *Chúa Tể Ấn Cổ — Archlich Malakor*. Không có đoạn hội thoại dài; mỗi màn chỉ hiển thị 1 dòng tiêu đề mờ 2 giây khi vào trận (ví dụ: *Tầng 5 — Ngục Tối Sắt Thép*).

### 5.2. Kịch bản 60 Giây Đầu Tiên (FTUE — Học bằng tay, không đọc chữ)
- **0:00–0:10:** Vào thẳng Màn 1. Hai Goblin xuất hiện từ phía trên. Nhân vật tự khóa mục tiêu và bắn hạ; vòng gợi ý mờ quanh tay hiện dòng 2 chữ *"Kéo để chạy"*. Người chơi hiểu ngay Auto-Attack + di chuyển.
- **0:10–0:24:** Một đàn 7 Goblin tràn vào. Khi tới giữa đấu trường, game chậm nhẹ (`0.3×`) và làm sáng nút **Cầu Lửa** kèm bàn tay chỉ. Chạm nút → tối màn hình → chuỗi `← → ↑` có đường dẫn nét đứt → vuốt xong: *Nổ tung cả đàn + `PERFECT!` + rung + 1 Ngọc Ấn*.
- **0:24–0:44:** Một **Xạ Thủ Xương** xuất hiện hàng sau, kéo tia ngắm đỏ vào nhân vật. Mở khóa nút **Khiên Phản Đòn (`↓ ↓`)**. Người chơi vuốt `↓ ↓` → phản tia đạn ngược lại kết liễu Xạ thủ + hồi `+25 Mana`.
- **0:44–1:00:** Dọn đợt nhỏ cuối → Thắng Màn 1 → Nhận Vàng → Sảnh chính sáng nút nâng cấp `+1 Sức mạnh chiêu` → Mở Màn 2.

### 5.3. Kịch bản Thực chiến: Màn 5 — Mini-Boss *Iron Warden* (~75 giây)
1. **Wave 1 (0:00–0:20):** 6 Goblin + 2 Xạ thủ Xương. Người chơi thả diều vòng tròn né tia đạn đầu, đợi cả 2 Xạ thủ nạp cùng lúc rồi bấm **Khiên (`↓ ↓`)** phản đạn kép → **+25 Mana**, tích **1 Ngọc Ấn**.
2. **Wave 2 (0:20–0:40):** 2 Kỵ sĩ Khiên Sắt chắn đầu cho 1 Quái Cảm Tử + 5 Goblin. Bắn thường vào khiên chỉ nghe tiếng *keng keng* (giảm 80% dmg). Người chơi chạy dụ cả cụm sát vào nhau → tung **Sóng Băng (`↓ ← →`)** đóng băng + đẩy lùi Bomber khỏi tầm nổ → nối **Búa Phá Giáp (`↑ ↑ ↓`)** kích hoạt **`SHATTER!`** phá vỡ toàn bộ khiên và nổ dây chuyền.
3. **Chọn Thẻ Tăng Cường (0:40–0:44):** Trận tạm dừng gọn gàng, 3 thẻ hiện lên, chọn trong 1 chạm (ví dụ: *Vỡ Băng +40% sát thương nổ*).
4. **Wave 3 — Mini-Boss *Iron Warden* (0:44–1:15):** Boss thả 2 Kỵ sĩ khiên phụ. Người chơi dọn bằng Cầu Lửa (hưởng `OVERCHARGE` nếu vừa Parry), né cú đập chùy đầu nếu Khiên còn CD, rồi Parry nhịp lao húc thứ 2 làm Boss choáng gục → dồn Búa + Auto-Attack khi đang đủ 3 Ngọc Ấn (`AWAKENED`) để kết liễu.

### 5.4. Lộ trình 10 Màn ("Mỗi màn 1 điểm mới") & Chế độ Endless
| Màn | Điểm mới / Trọng tâm học | Phần thưởng mở khóa |
|---|---|---|
| **Màn 1** | Di chuyển + Auto-Attack + `Cầu Lửa` + `Khiên Phản Đòn` | Nâng cấp sảnh chính |
| **Màn 2** | Giới thiệu `Kỵ Sĩ Khiên Sắt` | Mở **`Búa Phá Giáp`** |
| **Màn 3** | Giới thiệu chọn thẻ Roguelike (2 lần/màn) | — |
| **Màn 4** | Giới thiệu `Quái Cảm Tử` (học combo `SHATTER`) | Mở **`Sóng Băng`** |
| **Màn 5** | **Mini-Boss `Iron Warden`** (kiểm tra 4 chiêu cơ bản) | Thưởng vàng lớn |
| **Màn 6** | Giới thiệu `Pháp Sư Hắc Ám` + **Chọn Loadout 4/5 chiêu** | Mở **`Chuỗi Sét`** |
| **Màn 7** | Đợt quái tốc độ cao (quản lý Mana & `OVERLOAD`) | — |
| **Màn 8** | Thử thách sinh tồn nhiều Xạ thủ & Bomber | Mở **`Huyết Ấn`** (đủ 6/6) |
| **Màn 9** | Tiền đồn tinh nhuệ (tổng duyệt phản ứng nguyên tố) | — |
| **Màn 10** | **Final Boss `Archlich Malakor`** (3 Phase + `GLYPH CLASH!`) | Mở **`Endless Abyss`** |

- **Endless Abyss (sau Màn 10):** Quái tăng tiến vô hạn theo Wave, chọn thẻ Roguelike mỗi **3 Wave**, Mini-Boss mỗi **5 Wave**, Final Boss mỗi **10 Wave**. Lưu kỷ lục `Best Wave` và dùng để cày vàng tối ưu.

### 5.5. Meta-Progression (RPG nhẹ)
- **MVP 1.0:**
  - Mở khóa dần 6 chiêu thức theo Màn 1 → 8 (nâng cấp riêng từng chiêu Lv 1–5 bằng Vàng).
  - Nâng cấp vĩnh viễn **4 chỉ số cơ bản** ở sảnh chính (Max Lv 15): *Máu (HP)*, *Sát thương đánh thường*, *Sức mạnh chiêu vuốt*, *Tốc độ hồi Mana*.
  - Chọn **Loadout 4/6 chiêu** trước khi vào màn.
- **Bản 1.1+ (ngoài phạm vi MVP):** Hệ thống trang bị tối giản 3 ô (*Vũ khí, Nhẫn, Áo choàng*) rớt từ Boss + bảng xếp hạng Endless + Chương 2.

---

## 6. Kiếm tiền, Marketing & Game tham khảo

- **Kiếm tiền (Hybrid, không Pay-to-Win):**
  - **Rewarded Ads (tùy chọn 100%):** (1) Hồi sinh 1 lần/màn với 60% HP + đẩy lùi quái, (2) Nhân đôi vàng cuối màn, (3) Đổi lại 3 thẻ tăng cường (1 lần/mỗi lượt chọn thẻ).
  - **One-time IAP:** Gói **Xóa Quảng Cáo (Remove Ads)** giá **\$2.99–\$4.99** (vẫn nhận ngay thưởng hồi sinh/x2/reroll mà không cần xem video).
- **Marketing 0 đồng:** Quay clip dọc 15–30s tập trung vào khoảnh khắc *slow-mo tối màn hình → vuốt zic-zac → `PERFECT!` / `SHATTER!` / `GLYPH CLASH!` dọn sạch quái*. Đăng TikTok, YouTube Shorts, Reels, `r/AndroidGaming`, `r/godot`, `r/indiegaming`.
- **Game tham khảo:** *Spellisimo: Spell Casting RPG*, *Magic Touch: Wizard for Hire*, *Swipe Casters*, *Eternium*.
