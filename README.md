# Glyphcast

**Glyphcast (v3.0)** là game **2D Action RPG / Arena Survival** phát triển độc lập bằng **Godot 4.8 (GDScript)** cho **Android (Google Play)** & PC.

| Thuộc tính | Thông số hiện tại (v3.0) |
|---|---|
| **Thể loại** | 2D Action RPG-lite / Arena Survival |
| **Nền tảng** | Android (`build/glyphcast-debug.apk`) & PC (Windows) |
| **Engine** | Godot **4.8** (GDScript, Data-driven `.tres`) |
| **Màn hình** | **Ngang 16:9** — base `480×270` (`canvas_items`, pixel snap, chữ sắc nét độ phân giải thật) |
| **Đồ họa & UI** | **UI Pixel Art 9-slice**, chân dung 3/4, 12 huy hiệu chiêu tròn, **10 Sprite Sheet hoạt họa**, **3 Biome hầm ngục** & **15 VFX `patch-gg/pixelfx` (MIT)** |
| **Âm thanh** | **Nhạc nền 16-bit Dark Fantasy tự sinh (3 bài: Hall / Combat / Boss)** + 11 hiệu ứng SFX (0 bản quyền) |

---

## Tính năng Hoàn thiện (v3.0)

1. **Sảnh chính Tương tác (Sanctuary Hall):** Điều khiển trực tiếp nhân vật đi lại (Joystick / WASD) giữa **Cổng Hầm Ngục** (Bắc), **Khu Chọn Anh Hùng** (Trái — 3 tướng động trên bệ đá) và **Cửa Hàng & Lò Rèn** (Phải — bán 6 trang bị vĩnh viễn + Bình Hồi Sinh + nâng cấp).
2. **3 Anh hùng, 3 Nội tại & 3 Kiểu Đánh Thường riêng biệt:**
   - **Runebreaker** (*Tro Tàn Dư Âm* `+15 MP` khi `AWAKENED`): Tia phép tự bám nhẹ (`homing`).
   - **Iron Paladin** (*Ý Chí Cận Vệ* `-12% dmg` cận chiến): Sóng Thánh Quang xuyên 2 mục tiêu.
   - **Frost Stalker** (*Bước Lạnh* `+20%` tốc đánh): Phóng song tiêu băng làm chậm nhẹ.
3. **12 Kỹ năng Độc bản (0 trùng lặp, thuần hệ phái) + 15 VFX `pixelfx`:**
   - *Runebreaker:* `Kết Giới Ấn Cổ`, `Cầu Lửa Tro Tàn`, `Chuỗi Sét`, `Tia Phá Ma`.
   - *Iron Paladin:* `Khiên Hoàng Gia`, `Búa Phá Giáp`, `Địa Chấn Thánh Quang`, `Lời Thề Bất Khuất`.
   - *Frost Stalker:* `Sóng Băng`, `Phi Đao Băng`, `Bóng Băng Ám Sát`, `Bão Tuyết Vô Ảnh`.
4. **Cảm giác Chiến đấu (Game Feel v3.0):** Ngọc **Vàng & Hồi máu nam châm**, hệ thống **Kill Combo (`>=10` thưởng `+10%` vàng)**, cảnh báo **`!` khi Boss đập chùy**, viền đỏ **Máu thấp**, Hitstop, Hit Flash, Camera Shake & Popup Cảnh Báo Boss 3/4.
5. **3 Biome Hầm Ngục & 10 Tầng Cốt truyện + Endless Abyss:** *Ngục Tro Tàn* (T1–4), *Cổng Sắt & Thư Viện* (T5–7), *Ngai Ấn Cổ & Endless* (T8–10+).

---

## Chạy thử, Test Tự động & Xuất APK

- **Chạy trên PC:** `.\tools\run-pc.ps1`
- **Chạy bộ Automated QA (6 suite, `198` assertions):**
  ```powershell
  powershell -ExecutionPolicy Bypass -File .\tools\run-tests.ps1
  ```
- **Xuất Android Debug APK (ký sẵn):** `.\tools\build-android.ps1` *(thêm `-Install` để cài qua ADB)*

---

## Mục lục Tài liệu (`./docs/`)

| Tài liệu | Nội dung chính |
|---|---|
| [character-and-skill-bible.md](docs/character-and-skill-bible.md) | Thiết kế 3 nhân vật, 12 kỹ năng độc bản, Boss & sơ đồ Mermaid |
| [skill-design-pixelfx-spec.md](docs/skill-design-pixelfx-spec.md) | Đặc tả 5 nhịp & ánh xạ `patch-gg/pixelfx` |
| [story-bible.md](docs/story-bible.md) | Kịch bản cốt truyện 10 tầng & thoại Boss |
| [project-overview-pdr.md](docs/project-overview-pdr.md) | GDD gốc & định hướng sản phẩm |
| [project-roadmap.md](docs/project-roadmap.md) | Lộ trình phát triển & trạng thái hiện tại |
