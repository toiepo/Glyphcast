# Glyphcast — Đặc tả Thiết kế Chi tiết 12 Kỹ năng (Tham khảo `patch-gg/pixelfx`)

> **Nguồn tham khảo:** [patch-gg/pixelfx](https://github.com/patch-gg/pixelfx) (244 hiệu ứng pixel art viết bằng code, giấy phép **MIT**, có sẵn bộ xuất sprite sheet sang Godot 4 qua `tools/sheets.mjs`).
> **Phạm vi tài liệu:** Chuẩn hóa kiến trúc VFX, nhịp diễn hoạt 5 bước, bảng ánh xạ 12 kỹ năng độc bản (0 trùng lặp), thông số Scaling Lv.1→Lv.5, Game Juice và đề xuất mở rộng `SkillData` (`.tres`). *(Chưa clone `pixelfx` và chưa sửa code/scene Godot trong bước này.)*
> **Liên kết chéo:** [character-and-skill-bible.md](file:///d:/Project/Game/Glyphcast/docs/character-and-skill-bible.md)

---

## 1. Kiến trúc học từ `patch-gg/pixelfx`

### 1.1. Mô hình 2 lớp đệm (Two-Buffer Model)
Mỗi hiệu ứng trong `pixelfx` vẽ đồng thời vào 2 lớp tách biệt, không cần ảnh vẽ tay:
- **`color` buffer:** Pixel đục, dither hoặc trong suốt một phần → trong Godot 4 tương ứng node `AnimatedSprite2D` dùng `CanvasItemMaterial` mặc định (lọc Nearest giữ pixel sắc nét).
- **`light` buffer:** Lớp phát sáng cộng tính (additive glow) → trong Godot 4 tương ứng `AnimatedSprite2D` hoặc shader phụ đặt `blend_mode = add` (giúp tia sét, lửa, thánh quang và băng rực nổi bật trên nền đá hầm ngục `#141220`).

### 1.2. Quy tắc Diễn hoạt 5 nhịp (5-Beat Acting Timeline từ `pixelfx/moves`)
Mỗi kỹ năng trong `pixelfx/moves` đều được "diễn" trọn vẹn từ lúc lấy đà tới khi tan dư âm — không bật phát nổ đột ngột:
1. **Wind-up / Anticipation (`80–180 ms`):** Nhân vật gồng dáng/nghiêng người, điểm sáng hoặc vòng ấn hiện trên sàn để báo trước chiêu (dễ đọc trên màn hình dọc/ngang nhỏ).
2. **Release / Active (`120–350 ms`):** Phóng đạn, bắn tia, lướt chớp nhoáng, giáng chùy hoặc bung vòng sóng.
3. **Contact Hitstop & Flash (`40–80 ms`):** Đóng băng khung hình (`Engine.time_scale` hoặc pause nội bộ VFX), chớp trắng `hit_flash.gdshader` 1–2 frame và rung camera.
4. **Target Reaction:** Quái bị đẩy lùi, choáng, ngắt gồng hoặc dính hiệu ứng trạng thái (`Burn`, `Frozen`, `Electrified`, `Exposed`).
5. **Recovery & Lingering Residue (`250–600 ms`):** Dư âm tan dần trên mặt sàn — hố cháy nguội, băng tan, đốm tro, lông vũ sáng hoặc khói mỏng.

### 1.3. Pipeline xuất Sprite Sheet từ `pixelfx` sang Godot 4
`pixelfx` có sẵn script `tools/sheets.mjs` (chỉ cần Node 18+, không cần cài package phụ) xuất đồng thời:
- `sheets/<category>/<name>.png` — Sprite sheet nền trong suốt (`bg: "none"`).
- `sheets/<category>/<name>.json` — Metadata gồm `fps`, `frames`, `frameSize`, `pivot` (`meta.origin`), `columns` và `actTiming` (nếu là hiệu ứng `moves/*`).

```mermaid
flowchart LR
    REPO["patch-gg/pixelfx (src/fx/*.js)"] -->|"Recolor theo palette ramp"| CLI["node tools/sheets.mjs ids"]
    CLI --> PNG["sheets/category/name.png (nền trong suốt)"]
    CLI --> META["sheets/category/name.json (fps, pivot, actTiming)"]
    PNG --> SF["Godot 4 SpriteFrames (Nearest)"]
    META --> PLAYER["SkillVfxPlayer (2 lớp: Color + Additive Light)"]
    SF --> PLAYER
    PLAYER --> JUICE["Hitstop + HitFlash + Camera Shake + SFX"]
```

```mermaid
flowchart LR
    B1["1. Wind-up (80-180ms)"] --> B2["2. Release / Active (120-350ms)"]
    B2 --> B3["3. Hitstop & Flash (40-80ms)"]
    B3 --> B4["4. Target Reaction (KB/Stun/Status)"]
    B4 --> B5["5. Recovery & Residue (250-600ms)"]
```

---

## 2. Bảng Ánh xạ 12 Kỹ năng → `patch-gg/pixelfx` IDs & Palette

| # | Nhân vật | Skill ID | Tên kỹ năng | Mana / CD | `pixelfx` IDs tham khảo | Palette Ramp (tối → sáng) |
|---|---|---|---|---|---|---|
| 1 | Runebreaker | `arcane_ward` | **Kết Giới Ấn Cổ** | `15 MP / 4.5s` | `scifi/force-field`, `arcane/mana-burst` | `#0e2b38 -> #4ce0d2 -> #eaffff` |
| 2 | Runebreaker | `cinder_meteor` | **Cầu Lửa Tro Tàn** | `25 MP / 6.0s` | `moves/meteor-call`, `fire/meteor`, `status/burning` | `#4a1208 -> #e85d1a -> #fff2b2` |
| 3 | Runebreaker | `arc_tempest` | **Chuỗi Sét** | `30 MP / 7.5s` | `lightning/charge-up`, `lightning/chain-lightning`, `lightning/electrified` | `#142654 -> #48b8ff -> #ffffff` |
| 4 | Runebreaker | `rune_shatter` | **Tia Phá Ma** | `25 MP / 5.5s` | `arcane/arcane-beam`, `impacts/crit-hit` | `#1a4d5c -> #4ce0d2 -> #ffd26c -> #ffffff` |
| 5 | Iron Paladin | `aegis_bash` | **Khiên Hoàng Gia** | `15 MP / 4.5s` | `holy/divine-shield`, `impacts/blunt-hit` | `#1e3b7a -> #447eda -> #bfe8ff` |
| 6 | Iron Paladin | `titan_breaker` | **Búa Phá Giáp** | `25 MP / 5.5s` | `melee/hammer-smash`, `impacts/ground-slam` | `#4a3210 -> #deb44a -> #fff6d6` |
| 7 | Iron Paladin | `consecrated_slam` | **Địa Chấn Thánh Quang** | `30 MP / 7.0s` | `moves/ground-pound`, `holy/holy-pillar`, `fire/fire-ring` | `#5c3b08 -> #f5c842 -> #ffffff` |
| 8 | Iron Paladin | `oath_of_valor` | **Lời Thề Bất Khuất** | `35 MP / 10.0s` | `holy/heal`, `holy/halo`, `holy/feather-burst` | `#b88a28 -> #ffe999 -> #ffffff` |
| 9 | Frost Stalker | `frost_nova` | **Sóng Băng** | `22 MP / 6.0s` | `ice/frost-nova`, `ice/freeze`, `status/frozen` | `#1c3f6e -> #76ceff -> #f0fcff` |
| 10 | Frost Stalker | `glacial_shuriken` | **Phi Đao Băng** | `20 MP / 4.5s` | `moves/ice-lance-throw`, `ice/ice-lance`, `impacts/crit-hit` | `#1b4b8a -> #5cc8ff -> #ffffff` |
| 11 | Frost Stalker | `shadow_blink` | **Bóng Băng Ám Sát** | `25 MP / 6.5s` | `moves/dash-strike`, `arcane/blink-out`, `arcane/blink-in`, `ice/ice-crystal` | `#2e2659 -> #76ceff -> #e8f8ff` |
| 12 | Frost Stalker | `blizzard_flurry` | **Bão Tuyết Vô Ảnh** | `38 MP / 9.5s` | `melee/dagger-flurry`, `ice/blizzard-vortex`, `holy/heal-aoe` | `#1d4b6e -> #8ae8ff -> #ffffff` |

---

## 3. Thiết kế Chi tiết Từng Kỹ năng (12 Chiêu Độc bản)

### A. Runebreaker — *Kẻ Mang Ấn* (`Pháp Sư Tro Tàn` — Thuần phép, 0 búa)

#### 1. `arcane_ward` — Kết Giới Ấn Cổ
- **Thông số & Scaling (Lv.1 → Lv.5):**
  - Mana `15 MP` | CD `4.5s → 3.7s` (`-0.2s/lv`) | Thời lượng vòm `0.85s → 1.25s`
  - Phản đạn phép `150% → 210%` | Hồi khi phản thành công `+25 MP` | Bật `OVERCHARGE` trong `3.5s`
- **Timeline 5 nhịp:**
  - `0–80 ms` (**Wind-up**): Tay nâng trượng, 3 Ngọc Ấn tụ về trước ngực.
  - `80–930 ms` (**Active**): Vòm lục giác `force-field` xoay quanh nhân vật; khi đạn chạm sẽ gợn sóng và phóng ngược tia phản.
  - `hit + 0–55 ms` (**Hitstop & Flash**): Dừng khung `0.055s`, chớp trắng mảnh lục giác và vòng `mana-burst`.
  - **Reaction:** Đạn phép bật ngược `150%` dmg + choáng `1.4s` kẻ bắn nếu trúng gần.
  - `+300 ms` (**Recovery**): Vòm tan thành mảnh rune lấp lánh trôi lên trên.
- **Lớp VFX (`pixelfx`):** `scifi/force-field` (recolor `#0e2b38 -> #4ce0d2 -> #eaffff`, additive glow nhẹ) + `arcane/mana-burst` (nổ khi phản đạn thành công).
- **Game Juice:** `hitstop=0.055s`, `shake=2.5px`, SFX pha lê vang + tiếng dội năng lượng.
- **Combo / Khắc chế:** Khắc chế *Sniper* & *Hex Weaver*. Kích **`OVERCHARGE`** giúp **Cầu Lửa Tro Tàn** kế tiếp `+30%` bán kính và `+20%` sát thương.

#### 2. `cinder_meteor` — Cầu Lửa Tro Tàn
- **Thông số & Scaling (Lv.1 → Lv.5):**
  - Mana `25 MP` | CD `6.0s → 5.2s` | Bán kính `r=46px` (`60px` khi `OVERCHARGE`)
  - Sát thương nổ `55 → 87 dmg` (`+8/lv`) | Hiệu ứng `Burn` `8/s → 14/s` trong `3.0s`
- **Timeline 5 nhịp:**
  - `0–160 ms` (**Wind-up**): Vòng phép đỏ cam hiện tại điểm rơi (mô phỏng `moves/meteor-call`), nhân vật giơ trượng chỉ xuống.
  - `160–420 ms` (**Active**): Thiên thạch `fire/meteor` xé gió lao chéo từ góc trên trái xuống tâm vòng ấn.
  - `420–490 ms` (**Hitstop & Flash**): Đóng băng `0.07s`, chớp trắng tròn bán kính nổ + rung mạnh.
  - **Reaction:** Toàn bộ địch trong vùng nhận dmg nổ, bật lùi nhẹ `20px` và bốc cháy `status/burning`.
  - `490–1050 ms` (**Recovery**): Hố cháy âm ỉ trên gạch hầm ngục, tàn lửa và khói mỏng bốc lên nguội dần.
- **Lớp VFX (`pixelfx`):** `moves/meteor-call` + `fire/meteor` + `status/burning` (ramp `#4a1208 -> #e85d1a -> #fff2b2`).
- **Game Juice:** `hitstop=0.07s`, `shake=5.5px`, SFX gió rít rơi + nổ trầm nặng.
- **Combo / Khắc chế:** Dọn đàn quái nhỏ chạy nhanh. Phủ **`Burn`** làm mồi kích nổ **`OVERLOAD`** với **Chuỗi Sét**.

#### 3. `arc_tempest` — Chuỗi Sét
- **Thông số & Scaling (Lv.1 → Lv.5):**
  - Mana `30 MP` | CD `7.5s → 6.5s` | Số mục tiêu `5 → 7` (`OVERLOAD` cộng thêm `+2` mục tiêu)
  - Sát thương `48 → 76 dmg` (`+7/lv`, ưu tiên quái hàng sau đang gồng chiêu)
- **Timeline 5 nhịp:**
  - `0–120 ms` (**Wind-up**): Quả cầu điện tụ nhanh đầu trượng (`lightning/charge-up`).
  - `120–360 ms` (**Active**): Tia sét chính phóng ra rồi nhảy liên tiếp qua từng mục tiêu theo nhịp `45 ms/bước` (`lightning/chain-lightning`).
  - `hit + 0–50 ms` (**Hitstop & Flash**): Mỗi địch trúng chớp trắng 1 frame + nổ điện phụ nếu đang `Burn` (`OVERLOAD`).
  - **Reaction:** Gắn `lightning/electrified` trong `1.2s`, **ngắt gồng** của *Sniper* / *Hex Weaver*.
  - `360–680 ms` (**Recovery**): Đường tia sét đứt đoạn, tia lửa rơi nối đất và vết cháy xém nhỏ.
- **Lớp VFX (`pixelfx`):** `lightning/charge-up` + `lightning/chain-lightning` + `lightning/electrified` (ramp `#142654 -> #48b8ff -> #ffffff`).
- **Game Juice:** `hitstop=0.05s`, `shake=3.5px`, SFX sét nứt liên thanh pitch tăng dần theo số nhịp nhảy.
- **Combo / Khắc chế:** Trừng phạt *Sniper*/*Hex Weaver* đứng sau; trúng mục tiêu **`Burn`** nổ **`OVERLOAD`** lan rộng `7` địch.

#### 4. `rune_shatter` — Tia Phá Ma
- **Thông số & Scaling (Lv.1 → Lv.5):**
  - Mana `25 MP` | CD `5.5s → 4.7s` | Tầm xuyên thẳng `260px`, bề rộng tia `18px`
  - Sát thương `60 → 96 dmg` (`+9/lv`) | Phá sạch khiên phép/giáp sắt + gây `Exposed` (`+40% dmg` đánh thường trong `4.0s`)
- **Timeline 5 nhịp:**
  - `0–140 ms` (**Wind-up**): Cổ tự vàng xoay hội tụ trước đầu trượng, vạch nhắm cyan mảnh báo đường tia.
  - `140–380 ms` (**Active**): Luồng tia `arcane/arcane-beam` bắn xuyên thẳng hết hàng địch với lõi trắng và dải năng lượng xoắn.
  - `hit + 0–60 ms` (**Hitstop & Flash**): Dừng khung `0.06s` khi xuyên mục tiêu có khiên, bung sao nứt `impacts/crit-hit`.
  - **Reaction:** Phá vỡ lớp giáp/khiên phép tức thì, gắn ấn vỡ vàng (`Exposed`).
  - `380–650 ms` (**Recovery**): Tia co hẹp về lõi rồi vỡ thành bụi sáng cyan-gold bay ngang.
- **Lớp VFX (`pixelfx`):** `arcane/arcane-beam` (recolor `#1a4d5c -> #4ce0d2 -> #ffd26c -> #ffffff`) + `impacts/crit-hit`.
- **Game Juice:** `hitstop=0.06s`, `shake=4.0px`, SFX tụ laser cổ tự + tiếng kính/ấn vỡ toang.
- **Combo / Khắc chế:** Chiêu thay thế hoàn toàn Búa cũ cho Pháp Sư — phá *Shielder* và *Giáp Băng* của *Archlich* từ xa an toàn.

---

### B. Iron Paladin — *Hậu Duệ Thép* (`Kỵ Sĩ Cận Vệ` — Thuần thép & thánh quang)

#### 5. `aegis_bash` — Khiên Hoàng Gia
- **Thông số & Scaling (Lv.1 → Lv.5):**
  - Mana `15 MP` | CD `4.5s → 3.7s` | Tầm húc `48px`
  - Phản đạn `150% → 210%` | Choáng `1.8s → 2.4s` | Hồi `+20 MP` khi chặn trúng đòn
- **Timeline 5 nhịp:**
  - `0–90 ms` (**Wind-up**): Kỵ sĩ hạ thấp trọng tâm, dựng khiên sáng lam hoàng gia (`holy/divine-shield` recolor).
  - `90–250 ms` (**Active**): Lao ngắn về trước với cạnh khiên phát sáng, hất văng quái áp sát.
  - `250–310 ms` (**Hitstop & Flash**): Dừng khung `0.06s` đúng khoảnh khắc va chạm, nổ nêm lực `impacts/blunt-hit`.
  - **Reaction:** Quái choáng `1.8s`, đẩy lùi `32px`; đạn chạm khiên bật ngược `150%`.
  - `310–560 ms` (**Recovery**): Mảnh sáng xanh lắng xuống quanh viền khiên, kỵ sĩ thu thế phòng thủ.
- **Lớp VFX (`pixelfx`):** `holy/divine-shield` (recolor `#1e3b7a -> #447eda -> #bfe8ff`) + `impacts/blunt-hit`.
- **Game Juice:** `hitstop=0.06s`, `shake=3.5px`, SFX thép va đập nặng + tiếng khiên ngân.
- **Combo / Khắc chế:** Khắc chế đòn cảnh báo đỏ của *Iron Warden*. Giữ chân quái `1.8s` để nối thẳng **Búa Phá Giáp**.

#### 6. `titan_breaker` — Búa Phá Giáp
- **Thông số & Scaling (Lv.1 → Lv.5):**
  - Mana `25 MP` | CD `5.5s → 4.7s` | Bán kính nứt đất `r=40px`
  - Sát thương `62 → 98 dmg` (`+9/lv`) | Phá sạch khiên sắt/giáp băng + `Exposed` (`+40% dmg` đánh thường trong `4.5s`)
- **Timeline 5 nhịp:**
  - `0–150 ms` (**Wind-up**): Vung chiến chùy quá đầu, đầu búa lóe tia vàng thép.
  - `150–310 ms` (**Active**): Chùy bổ thẳng xuống tạo vệt chém mờ hình nêm (`melee/hammer-smash`).
  - `310–385 ms` (**Hitstop & Flash**): Dừng khung `0.075s` (nặng nhất của Paladin), vòm lực trắng + vết nứt sàn (`impacts/ground-slam`).
  - **Reaction:** Phá nát mọi loại khiên, hất tung đá sỏi và gắn `Exposed`.
  - `385–880 ms` (**Recovery**): Đá nảy nhẹ rồi nằm yên, bụi vàng cuộn hai bên hông.
- **Lớp VFX (`pixelfx`):** `melee/hammer-smash` + `impacts/ground-slam` (ramp `#4a3210 -> #deb44a -> #fff6d6`).
- **Game Juice:** `hitstop=0.075s`, `shake=6.0px`, SFX chùy bổ + đá vỡ giòn.
- **Combo / Khắc chế:** Khắc chế cứng *Shielder* & *Giáp Băng* Phase 2 của *Archlich Malakor*.

#### 7. `consecrated_slam` — Địa Chấn Thánh Quang
- **Thông số & Scaling (Lv.1 → Lv.5):**
  - Mana `30 MP` | CD `7.0s → 6.0s` | Bán kính sóng `r=62px`
  - Sát thương `45 → 73 dmg` (`+7/lv`) | Đẩy lùi `38px` + `Holy Burn` (`6/s → 12/s` trong `3.0s`)
- **Timeline 5 nhịp:**
  - `0–170 ms` (**Wind-up**): Co người, chân phải nhấc cao tụ ánh vàng (theo nhịp `moves/ground-pound`).
  - `170–410 ms` (**Active**): Dậm chân xuống sàn → cột sáng `holy/holy-pillar` phóng lên kết hợp vòng lửa hoàng kim `fire/fire-ring` lan rộng.
  - `410–470 ms` (**Hitstop & Flash**): Dừng khung `0.06s`, chớp sáng trắng vàng toàn vòng `r=62px`.
  - **Reaction:** Đẩy lùi toàn bộ quái vây quanh `38px`, thiêu đốt bằng lửa thánh `Holy Burn`.
  - `470–1020 ms` (**Recovery**): Sàn gạch ánh vàng nguội dần, tia sáng bay chậm lên không.
- **Lớp VFX (`pixelfx`):** `moves/ground-pound` + `holy/holy-pillar` + `fire/fire-ring` (recolor `#5c3b08 -> #f5c842 -> #ffffff`).
- **Game Juice:** `hitstop=0.06s`, `shake=5.0px`, SFX chuông thánh cộng hưởng trống trầm.
- **Combo / Khắc chế:** Mở không gian khi bị quái cận chiến/Bomber bao vây, cộng thêm dmg duy trì lên địch đang `Exposed`.

#### 8. `oath_of_valor` — Lời Thề Bất Khuất
- **Thông số & Scaling (Lv.1 → Lv.5):**
  - Mana `35 MP` | CD `10.0s → 8.4s` | Hồi `25% → 37% Max HP` (`+3%/lv`)
  - Xóa hiệu ứng xấu + giảm sát thương nhận `35% → 47%` trong `4.0s`
- **Timeline 5 nhịp:**
  - `0–120 ms` (**Wind-up**): Hạ gối 1 nhịp, cánh hoa/hạt ánh sáng nở dưới gót giày (`holy/heal`).
  - `120–420 ms` (**Active**): Vòng quang quét từ chân lên đầu, hào quang `holy/halo` bật sáng trên đỉnh mũ giáp.
  - `420–460 ms` (**Hitstop & Flash**): Dừng nhẹ `0.04s` (ưu tiên cảm giác giải thoát, không khựng chiến đấu) + bung lông vũ trắng vàng (`holy/feather-burst`).
  - **Reaction:** Thanh máu bật xanh/vàng hồi tức thì, biểu tượng debuff vỡ tan, lớp viền giáp sáng bảo hộ suốt `4.0s`.
  - `460–960 ms` (**Recovery**): Lông vũ lắc nhẹ rơi chậm xuống nền đá, vòng `halo` giữ mờ đến hết buff.
- **Lớp VFX (`pixelfx`):** `holy/heal` + `holy/halo` + `holy/feather-burst` (ramp `#b88a28 -> #ffe999 -> #ffffff`).
- **Game Juice:** `hitstop=0.04s`, `shake=1.5px`, SFX hợp âm thánh nhẹ + tiếng lông vũ gió lướt.
- **Combo / Khắc chế:** Xoay vòng trụ tuyến ở cuối Phase 2–3 của Boss, kết hợp nội tại *Ý Chí Cận Vệ* tạo khả năng chịu đòn bền nhất game.

---

### C. Frost Stalker — *Kẻ Gác Bắc* (`Sát Thủ Băng` — Thuần song đao & băng giá)

#### 9. `frost_nova` — Sóng Băng
- **Thông số & Scaling (Lv.1 → Lv.5):**
  - Mana `22 MP` | CD `6.0s → 5.0s` | Bán kính `r=68px`
  - Sát thương `36 → 60 dmg` (`+6/lv`) | Đẩy lùi `40px` + `Frozen 2.2s → 3.0s`
- **Timeline 5 nhịp:**
  - `0–100 ms` (**Wind-up**): Bông tuyết băng xoay tụ nhanh quanh chân (`ice/frost-nova`).
  - `100–310 ms` (**Active**): Bung 3 vòng gai tinh thể băng liên tiếp mở rộng tới `r=68px`.
  - `310–365 ms` (**Hitstop & Flash**): Dừng khung `0.055s`, ánh trắng xanh phản chiếu mặt đất.
  - **Reaction:** Quái văng lùi `40px` và bị đóng khối tinh thể (`ice/freeze` + `status/frozen`).
  - `365–900 ms` (**Recovery**): Gai băng tan dần về sàn, hơi lạnh và bông tuyết nhẹ bay chậm.
- **Lớp VFX (`pixelfx`):** `ice/frost-nova` + `ice/freeze` + `status/frozen` (ramp `#1c3f6e -> #76ceff -> #f0fcff`).
- **Game Juice:** `hitstop=0.055s`, `shake=3.5px`, SFX kính băng nứt + gió Bắc rít.
- **Combo / Khắc chế:** Cứu nguy khẩn cấp trước *Bomber* và mở khóa combo chí mạng **`SHATTER`** cho **Phi Đao Băng** & hồi máu cho **Bão Tuyết Vô Ảnh**.

#### 10. `glacial_shuriken` — Phi Đao Băng
- **Thông số & Scaling (Lv.1 → Lv.5):**
  - Mana `20 MP` | CD `4.5s → 3.7s` | Phóng quạt `3` phi đao xuyên mục tiêu (mở rộng `5` ở thẻ Roguelike)
  - Sát thương `34 → 54 dmg`/đao (`+5/lv`); trúng địch **`Frozen`** nổ **`SHATTER`** (`+15% Max HP` quái thường / `x2.0 dmg` Boss)
- **Timeline 5 nhịp:**
  - `0–90 ms` (**Wind-up**): Tinh thể băng kết tụ trên hai lòng bàn tay (dáng ném `moves/ice-lance-throw`).
  - `90–300 ms` (**Active**): Phóng quạt 3 `ice/ice-lance` sắc nét góc `-15° / 0° / +15°`, kéo vệt gió lạnh phía sau.
  - `hit + 0–45 ms` (**Hitstop & Flash**): Nếu kích hoạt **`SHATTER`**, dừng `0.045s` + nổ sao chí mạng `impacts/crit-hit`.
  - **Reaction:** Xuyên thẳng qua hàng địch; mục tiêu `Frozen` vỡ tan khối băng, lan mảnh băng sát thương phụ.
  - `300–580 ms` (**Recovery**): Bụi sương lạnh trôi dọc quỹ đạo phi đao rồi tan hẳn.
- **Lớp VFX (`pixelfx`):** `moves/ice-lance-throw` + `ice/ice-lance` + `impacts/crit-hit` (ramp `#1b4b8a -> #5cc8ff -> #ffffff`).
- **Game Juice:** `hitstop=0.045s`, `shake=2.5px` (`4.5px` khi `SHATTER`), SFX xé gió sắc + băng vỡ vụn.
- **Combo / Khắc chế:** Đòn dồn sát thương chủ lực ngay sau **Sóng Băng** hoặc **Bóng Băng Ám Sát**.

#### 11. `shadow_blink` — Bóng Băng Ám Sát
- **Thông số & Scaling (Lv.1 → Lv.5):**
  - Mana `25 MP` | CD `6.5s → 5.5s` | Cự ly lướt `92px` (theo hướng Joystick) | Bất tử `0.35s`
  - Phân thân băng nổ sau `0.6s`: `42 → 70 dmg` (`r=44px`), gây `Frozen 1.2s → 1.8s`
- **Timeline 5 nhịp:**
  - `0–60 ms` (**Wind-up**): Khom mình cực nhanh (`moves/dash-strike`), thân chớp sáng `arcane/blink-out`.
  - `60–220 ms` (**Active**): Biến mất thành dải tàn ảnh xanh băng xuyên đạn tới điểm đích, để lại tinh thể phân thân `ice/ice-crystal` tại chỗ cũ.
  - `220–265 ms` (**Hitstop & Flash**): Tái hiện tại đích bằng `arcane/blink-in`; khoảnh khắc phân thân nổ chớp trắng `0.045s`.
  - **Reaction:** Né sạch loạt đạn *Archlich*/Bomber; quái bu vào phân thân bị nổ `Frozen 1.2s`.
  - `265–860 ms` (**Recovery**): Mảnh pha lê rơi xuống tan thành khói tím-xanh nhẹ.
- **Lớp VFX (`pixelfx`):** `moves/dash-strike` + `arcane/blink-out` + `arcane/blink-in` + `ice/ice-crystal` (ramp `#2e2659 -> #76ceff -> #e8f8ff`).
- **Game Juice:** `hitstop=0.045s`, `shake=2.5px`, SFX gió lướt cắt không + tiếng gương băng nổ.
- **Combo / Khắc chế:** Công cụ thả diều hoàn hảo cho nhân vật máu mỏng (`HP 85`), dụ quái gom cụm rồi kết bằng **Phi Đao Băng**.

#### 12. `blizzard_flurry` — Bão Tuyết Vô Ảnh
- **Thông số & Scaling (Lv.1 → Lv.5):**
  - Mana `38 MP` | CD `9.5s → 8.3s` | Bán kính xoáy `r=58px`, `5` nhịp chém liên hoàn
  - Sát thương `22 → 34 dmg`/nhịp (`110 → 170` tổng); hồi `4% Max HP` mỗi mục tiêu đang `Frozen` (tối đa `28% Max HP`)
- **Timeline 5 nhịp:**
  - `0–110 ms` (**Wind-up**): Chéo hai song đao phát hào quang tuyết, vòng gió nhỏ cuộn dưới chân.
  - `110–460 ms` (**Active**): Lốc tuyết `ice/blizzard-vortex` bao quanh kết hợp loạt vệt chém chéo liên tục `melee/dagger-flurry` (`70 ms/nhịp`).
  - `460–520 ms` (**Hitstop & Flash**): Nhát chém kết thúc (nhịp 5) dừng `0.06s`, vòng hồi máu băng-ngọc `holy/heal-aoe` tỏa ra.
  - **Reaction:** Cắt nát đàn địch trong `r=58px`, cộng HP theo số địch đang `Frozen` (tối đa 7 địch = `28%`).
  - `520–1020 ms` (**Recovery**): Cánh hoa tuyết và dấu `+` xanh ngọc bay lên rồi tan đều.
- **Lớp VFX (`pixelfx`):** `melee/dagger-flurry` + `ice/blizzard-vortex` + `holy/heal-aoe` (recolor `#1d4b6e -> #8ae8ff -> #ffffff`).
- **Game Juice:** `hitstop=0.06s` (nhịp kết), `shake=4.0px`, SFX song đao chém nhanh liên thanh + tiếng gió bão dồn cao trào.
- **Combo / Khắc chế:** Kết liễu cực mạnh sau **Sóng Băng** — biến cụm quái đông thành nguồn hồi sinh tồn cho Sát Thủ.

---

## 4. Đề xuất Mở rộng Schema `SkillData` (`.tres`) trong Godot 4

Để dữ liệu Godot khớp trực tiếp với đặc tả `pixelfx` và 5 nhịp diễn hoạt, đề xuất bổ sung các trường `@export` sau vào `scripts/resources/skill_data.gd`:

```gdscript
# Timing & Game Juice (5-Beat Acting Timeline)
@export var windup_sec: float = 0.12
@export var active_sec: float = 0.24
@export var hitstop_sec: float = 0.055
@export var shake_px: float = 3.5

# pixelfx Sprite Sheet & Recolor Mapping
@export var vfx_sheet_id: String = ""            # vd: "ice/frost-nova"
@export var vfx_palette_hex: PackedStringArray   # ramp tối -> sáng để shader recolor

# Status & Cross-Skill Synergy
@export var status_id: String = ""               # "burn" | "frozen" | "exposed" | "holy_burn" | "stun"
@export var status_duration: float = 0.0
@export var synergy_trigger: String = ""         # "overcharge" | "burn" | "frozen"
@export var synergy_bonus: String = ""           # "overload_7" | "shatter_15pct" | "radius_30pct"
```

> **Gợi ý bước tiếp theo (tùy chọn):** Clone `patch-gg/pixelfx` vào thư mục công cụ ngoài `res://` (vd: `tools/pixelfx/` kèm `.gdignore`), chạy `node tools/sheets.mjs` để xuất sprite sheet thật cho nhóm hiệu ứng của 12 kỹ năng, rồi gắn vào `SkillVfxPlayer` + 12 file `.tres` trong Godot 4.
