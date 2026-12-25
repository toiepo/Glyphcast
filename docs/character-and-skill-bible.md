# Glyphcast — Hệ thống Thiết kế Nhân vật, 12 Kỹ năng Độc bản & Sơ đồ Cốt truyện

> **Phiên bản:** v2.0 (Bản thiết kế chuẩn hóa — **12 kỹ năng riêng biệt, 0 trùng lặp**, thuần chất từng hệ phái)
> **Lưu ý đồng bộ:** Đây là tài liệu thiết kế chuẩn v2.0 để làm gốc cập nhật `resources/heroes/*.tres` & `resources/skills/*.tres` (hiện bản prototype v1.0 trong Godot vẫn đang dùng bộ 6 chiêu chung cũ).
> **Phong cách đồ họa:** 2D Pixel Art tương phản cao (`Dead Cells` / `Soul Knight` — chân dung & minh họa góc nhìn **3/4 chính diện**, trong trận đấu ngang `16:9` độ phân giải `480×270`), điều khiển 2 tay: Joystick trái + nút `CAST` đánh thường + 4 nút chiêu cung quạt phải.
> **Đặc tả kỹ thuật & VFX 12 kỹ năng (tham khảo `patch-gg/pixelfx`):** [skill-design-pixelfx-spec.md](file:///d:/Project/Game/Glyphcast/docs/skill-design-pixelfx-spec.md)

---

## 1. Sơ đồ Tổng thể Quan hệ Nhân vật & Cốt truyện

```mermaid
flowchart LR
    subgraph HEROES["Phe Ánh Sáng — 3 Kẻ Chơi Được"]
        RB["Runebreaker (Pháp Sư Tro Tàn)"]
        IP["Iron Paladin (Kỵ Sĩ Cận Vệ)"]
        FS["Frost Stalker (Sát Thủ Băng)"]
    end

    subgraph LORE["Di Sản Cổ Đại"]
        TEMPLE["Ngôi Đền Tro Tàn"]
        SEVEN["Bảy Ấn Cổ"]
        GATE["Cổng Phương Bắc"]
    end

    subgraph BOSSES["Phe Bóng Tối — Trùm Hầm Ngục"]
        IW["Iron Warden (Tầng 5)"]
        AM["Archlich Malakor (Tầng 10)"]
    end

    AM -->|"Từng là Thầy dạy phép thuật"| RB
    AM -->|"Tạo ra để giữ bất tử"| SEVEN
    SEVEN -->|"Vỡ nát khi đền sụp đổ"| TEMPLE
    TEMPLE -->|"Để lại 3 Ngọc Ấn"| RB
    IW -->|"Là người cha mất tích"| IP
    IW -->|"Khóa linh hồn canh cổng ngăn"| AM
    FS -->|"Sống sót sau vụ đóng băng"| GATE
    AM -->|"Đóng băng cả thành phố Bắc"| GATE
    RB -->|"Phá giải phong ấn tại"| IW
    IP -->|"Giải thoát linh hồn cho"| IW
    FS -->|"Truy sát kẻ phản bội"| AM
    RB -->|"Đối đầu định mệnh Thầy - Trò"| AM
```

---

## 2. Sơ đồ Phản ứng 12 Kỹ năng & Chuỗi Combo Theo Từng Hệ Phái

Mỗi nhân vật sở hữu **4 kỹ năng hoàn toàn riêng biệt** tạo thành một vòng lặp chiến thuật khép kín (không mượn chiêu của lớp khác — đặc biệt *Runebreaker* thuần phép thuật, **không có búa**).

```mermaid
flowchart TD
    subgraph RB_COMBO["Runebreaker — Pháp Sư Ấn Cổ (Burn -> Overload -> Expose)"]
        RB1["1. Kết Giới Ấn Cổ (arcane_ward)"]
        RB2["2. Cầu Lửa Tro Tàn (cinder_meteor)"]
        RB3["3. Chuỗi Sét (arc_tempest)"]
        RB4["4. Tia Phá Ma (rune_shatter)"]
        RB1 -->|"Chặn đạn phép (+25 MP) -> OVERCHARGE"| RB2
        RB2 -->|"Gây Burn (+8 dmg/s)"| RB3
        RB3 -->|"Nổ OVERLOAD (lan 7 địch, ngắt gồng)"| RB4
        RB4 -->|"Xuyên phá giáp từ xa -> Exposed (+40%)"| RB_WIN["Dọn đàn quái & nổ phép diện rộng"]
    end

    subgraph IP_COMBO["Iron Paladin — Kỵ Sĩ Thép (Guard -> Break -> Sustain)"]
        IP1["1. Khiên Hoàng Gia (aegis_bash)"]
        IP2["2. Búa Phá Giáp (titan_breaker)"]
        IP3["3. Địa Chấn Thánh Quang (consecrated_slam)"]
        IP4["4. Lời Thề Bất Khuất (oath_of_valor)"]
        IP1 -->|"Chặn & húc choáng 1.8s"| IP2
        IP2 -->|"Đập nát khiên sắt -> Exposed (+40%)"| IP3
        IP3 -->|"Đẩy lùi + thiêu đốt Thánh Quang"| IP4
        IP4 -->|"Hồi 25% HP + giảm 35% dmg (4s)"| IP_WIN["Trụ tuyến & hạ Boss cận chiến"]
    end

    subgraph FS_COMBO["Frost Stalker — Sát Thủ Băng (Freeze -> Shatter -> Blink)"]
        FS1["1. Sóng Băng (frost_nova)"]
        FS2["2. Phi Đao Băng (glacial_shuriken)"]
        FS3["3. Bóng Băng Ám Sát (shadow_blink)"]
        FS4["4. Bão Tuyết Vô Ảnh (blizzard_flurry)"]
        FS1 -->|"Đẩy lùi + Frozen (2.2s)"| FS2
        FS2 -->|"Xuyên mục tiêu -> Nổ chí mạng SHATTER"| FS3
        FS3 -->|"Lướt né đạn + phân thân băng nổ"| FS4
        FS4 -->|"Xoáy song đao + hồi máu theo địch Frozen"| FS_WIN["Ám sát tốc độ cao & thả diều"]
    end
```

---

## 3. Bảng Đối Chiếu Nhanh 12 Kỹ Năng (0 Trùng Lặp)

| Nhân vật | Slot 1 (Phòng thủ / Mở đầu) | Slot 2 (Chủ lực / Khắc chế) | Slot 3 (Khống chế / Lan rộng) | Slot 4 (Tuyệt kỹ / Phá cách) |
|---|---|---|---|---|
| **Runebreaker** *(Pháp Sư)* | **Kết Giới Ấn Cổ** (`arcane_ward`, 15 MP / 4.5s) | **Cầu Lửa Tro Tàn** (`cinder_meteor`, 25 MP / 6.0s) | **Chuỗi Sét** (`arc_tempest`, 30 MP / 7.5s) | **Tia Phá Ma** (`rune_shatter`, 25 MP / 5.5s) |
| **Iron Paladin** *(Kỵ Sĩ)* | **Khiên Hoàng Gia** (`aegis_bash`, 15 MP / 4.5s) | **Búa Phá Giáp** (`titan_breaker`, 25 MP / 5.5s) | **Địa Chấn Thánh Quang** (`consecrated_slam`, 30 MP / 7.0s) | **Lời Thề Bất Khuất** (`oath_of_valor`, 35 MP / 10.0s) |
| **Frost Stalker** *(Sát Thủ)* | **Sóng Băng** (`frost_nova`, 22 MP / 6.0s) | **Phi Đao Băng** (`glacial_shuriken`, 20 MP / 4.5s) | **Bóng Băng Ám Sát** (`shadow_blink`, 25 MP / 6.5s) | **Bão Tuyết Vô Ảnh** (`blizzard_flurry`, 38 MP / 9.5s) |

---

## 4. Thiết kế Chi tiết 3 Nhân vật Chơi được (`HeroData`)

### 4.1. Runebreaker — *Kẻ Mang Ấn* (`Pháp Sư Tro Tàn`)
- **File:** `resources/heroes/runebreaker.tres` | **Sprite in-game:** `player_runebreaker.png` (`16×16`)
- **Ngoại hình 3/4 & Bảng màu:** Pháp sư mặc áo choàng mũ trùm tím đậm (`#563e8a`) viền cổ tự xanh ngọc phát sáng (`#4ce0d2`), đôi mắt cyan rực dưới bóng mũ. Tay cầm trượng pha lê vàng kim (`#ffd26c`), **3 Ngọc Ấn hình thoi vàng** bay quanh vai. **100% vũ khí phép — tuyệt đối không cầm búa hay khiên thép.**
- **Chỉ số nền:** `HP 100` | `Speed 82` | `Auto DMG 10` | `Auto Rate 1.6/s` | `Mana Regen 3.2/s`
- **Vai trò:** Pháp sư tầm xa thuần túy — dọn đàn quái nhanh nhất, ngắt gồng từ xa và phá khiên phép bằng tia năng lượng.
- **Nội tại đề xuất (v1.1):** *Tro Tàn Dư Âm* — mỗi lần kích hoạt `AWAKENED` (đủ 3 Ngọc Ấn), hồi ngay `+15 Mana`.
- **Cốt truyện cá nhân:**
  - *Quá khứ:* Từng là đệ tử xuất sắc nhất của **Archlich Malakor**, cùng tham gia nghi lễ đúc **Bảy Ấn Cổ**. Khi nhận ra cái giá là linh hồn cả thành phố, anh phản đối và bị xóa ký ức, ném xuống tầng 1 *Ngục Tro Tàn*.
  - *Mục tiêu:* Đi xuống tầng đáy để tìm lại tên thật và khép lại sai lầm của người thầy.
  - *Khoảnh khắc cao trào (Tầng 7 & 10):* Tầng 7 ký ức ùa về; Tầng 10 đối mặt Malakor trong cuộc chiến Thầy – Trò.

| Slot | Kỹ năng (`SkillData`) | Mana / CD | Hiệu quả & Vai trò | Câu chuyện gắn liền |
|---|---|---|---|---|
| **1** | **Kết Giới Ấn Cổ** (`arcane_ward`) | `15 MP` / `4.5s` | Vòng phép lục giác xanh ngọc chặn & phản đạn phép (`150%`), hồi **`+25 MP`**, bật **`OVERCHARGE`** (`3.5s`) | Mảnh ấn bảo hộ cuối cùng từ ngôi đền sụp đổ. |
| **2** | **Cầu Lửa Tro Tàn** (`cinder_meteor`) | `25 MP` / `6.0s` | Gọi thiên thạch lửa AOE (`r=46`, `55 dmg`), gây **`Burn`** (`8/s` trong `3s`). Hưởng **`OVERCHARGE`** (`+30%` bán kính, `+20% dmg`) | Tro tàn từ lò rèn cổ của thành phố đã mất. |
| **3** | **Chuỗi Sét** (`arc_tempest`) | `30 MP` / `7.5s` | Giật sét qua **`5`** mục tiêu (`48 dmg`), ưu tiên hàng sau; trúng **`Burn`** nổ **`OVERLOAD`** (lan `7` địch + ngắt gồng `Sniper`/`Hex Weaver`) | Tia chớp cổ tự trừng phạt kẻ đứng sau hàng ngũ. |
| **4** | **Tia Phá Ma** (`rune_shatter`) | `25 MP` / `5.5s` | Phóng luồng tia ấn cổ xanh-vàng xuyên thẳng từ xa (`60 dmg`), đập vỡ khiên phép/giáp sắt & gây **`Exposed`** (`+40% dmg` đánh thường) | Phép giải ấn duy nhất có thể rạch nát lớp giáp bất tử (thay thế hoàn toàn chiêu Búa cũ). |

---

### 4.2. Iron Paladin — *Hậu Duệ Thép* (`Kỵ Sĩ Cận Vệ`)
- **File:** `resources/heroes/iron_paladin.tres` | **Sprite in-game:** `player_iron_paladin.png` (`16×16`)
- **Ngoại hình 3/4 & Bảng màu:** Hiệp sĩ giáp thép đánh bóng (`#b0c0d6`) nạm viền vàng hoàng kim (`#deb44a`), mũ giáp kín mặt với khe mắt cyan sáng rực, áo choàng xanh hoàng gia (`#447eda`). Tay trái mang **khiên diều xanh-vàng**, tay phải vác **chiến chùy nạm vàng**.
- **Chỉ số nền:** `HP 135` | `Speed 74` | `Auto DMG 11.5` | `Auto Rate 1.35/s` | `Mana Regen 2.8/s`
- **Vai trò:** Đấu sĩ tiền tuyến trâu máu — chuyên phá giáp, khống chế cận chiến bằng khiên/chùy và tự hồi phục bền bỉ bằng Thánh Quang.
- **Nội tại đề xuất (v1.1):** *Ý Chí Cận Vệ* — giảm `12%` sát thương nhận vào khi có quái trong tầm cận chiến.
- **Cốt truyện cá nhân:**
  - *Quá khứ:* Con trai của **Chỉ huy Iron Warden**. Mười năm trước cha anh tiến vào hầm ngục để bảo vệ cổng tầng 5 và không bao giờ trở lại.
  - *Mục tiêu:* Đập tan lớp giáp của người cha đã hóa thành **Cỗ Máy Canh Cổng** để giải thoát linh hồn ông.
  - *Khoảnh khắc cao trào (Tầng 5):* *"Con trai... hãy cầm lấy chìa khóa và đừng lặp lại sai lầm của cha."*

| Slot | Kỹ năng (`SkillData`) | Mana / CD | Hiệu quả & Vai trò | Câu chuyện gắn liền |
|---|---|---|---|---|
| **1** | **Khiên Hoàng Gia** (`aegis_bash`) | `15 MP` / `4.5s` | Giơ khiên chặn đòn & húc phản công làm choáng **`1.8s`**, phản đạn `150%`, hồi `+20 MP` | Thế khiên đầu tiên người cha rèn cho thuở thiếu thời. |
| **2** | **Búa Phá Giáp** (`titan_breaker`) | `25 MP` / `5.5s` | Giáng chiến chùy (`r=40`, `62 dmg`) đập nát khiên sắt/giáp băng, gây **`Exposed`** (`+40% dmg` đánh thường) | Nghiền nát gông cùm thép đang giam giữ linh hồn lạc lối. |
| **3** | **Địa Chấn Thánh Quang** (`consecrated_slam`) | `30 MP` / `7.0s` | Dậm đất tạo vòng ánh sáng hoàng kim (`r=62`, `45 dmg`), đẩy lùi `38px` & thiêu đốt `Holy Burn` (`6/s` trong `3s`) | Dấu ấn thánh đường bảo vệ hàng tuyến cuối cùng. |
| **4** | **Lời Thề Bất Khuất** (`oath_of_valor`) | `35 MP` / `10.0s` | Kích hoạt thánh quang hồi **`25% Max HP`**, xóa hiệu ứng xấu & giảm **`35%`** sát thương nhận trong `4s` | Lời thề không gục ngã của dòng máu Cận Vệ Thép. |

---

### 4.3. Frost Stalker — *Kẻ Gác Bắc* (`Sát Thủ Băng`)
- **File:** `resources/heroes/frost_stalker.tres` | **Sprite in-game:** `player_frost_stalker.png` (`16×16`)
- **Ngoại hình 3/4 & Bảng màu:** Sát thủ áo choàng mũ trùm xanh băng (`#76ceff`) phối xanh lam sẫm (`#3a6cb2`), khăn choàng che nửa mặt lộ đôi mắt trắng lạnh. Trang bị giáp da viền băng, **song đao pha lê cong** phát sương tuyết (`#b0f2ff`).
- **Chỉ số nền:** `HP 85` | `Speed 96` | `Auto DMG 9.5` | `Auto Rate 2.0/s` | `Mana Regen 3.6/s`
- **Vai trò:** Sát thủ thả diều cơ động nhất — tốc độ đánh & hồi Mana đỉnh cao, chuyên đóng băng rồi kích nổ sát thương chí mạng `SHATTER` và ám sát né đạn.
- **Nội tại đề xuất (v1.1):** *Bước Lạnh* — sau khi dùng *Sóng Băng* hoặc *Bóng Băng Ám Sát*, tăng `+20%` tốc độ đánh thường trong `3s`.
- **Cốt truyện cá nhân:**
  - *Quá khứ:* Kẻ sống sót duy nhất của hội gác cổng phương Bắc sau khi cơn bão phép thuật từ **Archlich Malakor** đóng băng cả biên giới.
  - *Mục tiêu:* Truy sát kẻ đã biến quê hương thành vùng đất chết và thu hồi mảnh **Ấn Băng**.
  - *Khoảnh khắc cao trào (Tầng 10, Phase 2):* Khi Malakor dựng *Giáp Băng Vĩnh Cửu*, cô nhận ra đó chính là linh hồn bị đóng băng của những người gác cổng xưa.

| Slot | Kỹ năng (`SkillData`) | Mana / CD | Hiệu quả & Vai trò | Câu chuyện gắn liền |
|---|---|---|---|---|
| **1** | **Sóng Băng** (`frost_nova`) | `22 MP` / `6.0s` | Bung vòng băng quanh người (`r=68`), đẩy lùi `40px` & gây **`Frozen 2.2s`** (cứu nguy trước *Bomber*) | Hơi thở lạnh giá mang về từ cánh cổng phương Bắc. |
| **2** | **Phi Đao Băng** (`glacial_shuriken`) | `20 MP` / `4.5s` | Phóng quạt **`3` phi đao pha lê** xuyên mục tiêu (`34 dmg`/đao); trúng địch `Frozen` nổ chí mạng **`SHATTER`** (`+15% Max HP` quái thường / `x2.0 dmg` Boss) | Nghệ thuật phóng dao im lặng của đội tuần tra tuyết. |
| **3** | **Bóng Băng Ám Sát** (`shadow_blink`) | `25 MP` / `6.5s` | Lướt chớp nhoáng né đạn (bất tử `0.35s`) + để lại phân thân băng phát nổ gây `Slow`/`Frozen 1.2s` | Bước ảnh trong bão tuyết khiến kẻ thù không kịp trở tay. |
| **4** | **Bão Tuyết Vô Ảnh** (`blizzard_flurry`) | `38 MP` / `9.5s` | Xoáy song đao cắt nát địch xung quanh (`r=58`, `5` nhịp chém liên hoàn), hồi **`4% Max HP`** mỗi mục tiêu đang `Frozen` (tối đa `28% Max HP`) | Điệu múa cuối cùng của thành phố đã chìm trong băng. |

---

## 5. Phản diện Chính (Bosses)

- **Iron Warden — *Cai Ngục Sắt* (Tầng 5, `boss_iron_warden.png`, `32×32`):**
  - *Động cơ:* Tự khóa linh hồn vào thép để ngăn **bất kỳ ai** xuống tầng đáy. Ông không xấu — ông chỉ quá sợ thảm họa lặp lại.
  - *Cơ chế gắn truyện:* Phase 1 đập chùy cảnh báo đỏ `1.8s`; dưới `50% HP` kích hoạt **Cuồng Nộ** (`1.3s`, nhanh hơn `+28%`) kèm lời cảnh báo cuối.
- **Archlich Malakor — *Chúa Tể Ấn Cổ* (Tầng 10, `boss_archlich.png`, `32×44`):**
  - *Động cơ:* Từng là người bảo vệ thành phố; vì không chấp nhận thành phố sụp đổ, hắn rút linh hồn cư dân để rèn **Bảy Ấn Bất Tử** — biến tất cả thành xác sống.
  - *Cơ chế gắn truyện:* Phase 1 (`100–65%`) bắn quạt 3 cầu hắc ám; Phase 2 (`65–32%`) dựng **Giáp Băng `200 HP`** (ký ức cổng Bắc); Phase 3 (`< 32%`) **Cuồng Nộ** bắn quạt 5 cầu + vòng 8 đạn.

---

## 6. Sơ đồ Dòng thời gian Cốt truyện 10 Tầng & Cao trào Từng Nhân vật

```mermaid
flowchart TD
    S1["Tầng 1: Ngục Tro Tàn (Tỉnh giấc mất ký ức)"] --> S2["Tầng 2: Hành Lang Khiên Sắt (Tàn quân cũ)"]
    S2 --> S3["Tầng 3: Bia Đá Thề Ước (Mở Thẻ Roguelike)"]
    S3 --> S4["Tầng 4: Hầm Dược Nổ (Quái Cảm Tử)"]
    S4 --> S5["Tầng 5: Cổng Sắt — IRON WARDEN"]
    S5 --> IP_ARC["Cao trào Iron Paladin: Giải thoát cha mình"]
    S5 --> S6["Tầng 6: Thư Viện Hắc Ám (Hex Weaver)"]
    S6 --> S7["Tầng 7: Lò Luyện Ký Ức"]
    S7 --> RB_MID["Bước ngoặt Runebreaker: Nhớ lại thân phận đệ tử"]
    S7 --> S8["Tầng 8: Sảnh Huyết Ấn (Cái giá bất tử)"]
    S8 --> S9["Tầng 9: Bậc Thang Cuối (Tổng duyệt)"]
    S9 --> S10["Tầng 10: Ngai Ấn Cổ — ARCHLICH MALAKOR"]
    S10 --> RB_END["Cao trào Runebreaker: Thầy - Trò đối đầu"]
    S10 --> FS_END["Cao trào Frost Stalker: Phá Giáp Băng giải thoát đồng đội"]
    S10 --> END["Mở khóa Endless Abyss (Dư âm bất tận)"]
```
