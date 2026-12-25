# Quy trình lặp Builder + Independent QA/Visual Reviewer (Cách 3)

Tài liệu này mô tả cách vận hành vòng lặp tự review và cải tiến liên tục cho **Glyphcast** bằng 2 vai tách biệt (**Builder** và **Reviewer**) nhằm tránh lỗi bỏ sót do một agent tự code và tự duyệt.

---

## 1. Phân vai rõ ràng

### Vai 1 — Builder (Chỉ xây dựng & sửa lỗi)
- Triển khai **1 lát cắt tính năng nhỏ gọn** mỗi vòng (mỗi file code `< 200` dòng, giữ nguyên quy tắc tách skill theo class).
- Sau khi sửa code, chạy nhanh kiểm tra logic:
  ```powershell
  powershell -ExecutionPolicy Bypass -File tools\run-tests.ps1
  ```
- Không tự chốt `DONE`. Chuyển kết quả + danh sách file đã sửa sang **Reviewer**.
- Khi nhận `CHANGES_REQUESTED`, sửa đúng từng lỗi theo mã vị trí (`file:line` / tên ảnh chụp) và gửi lại để duyệt.

### Vai 2 — Independent QA / Visual Reviewer (Chỉ đọc, kiểm tra & phản biện)
- **Không sửa code** trong lúc đang review.
- Chạy cổng kiểm chứng duy nhất:
  ```powershell
  powershell -ExecutionPolicy Bypass -File tools\qa-gate.ps1
  ```
- Mở đủ 5 ảnh chụp thật `960×540` trong `build/review_snapshots/` bằng `read_file`:
  - `01_hall.png` — Sảnh chính Sanctuary Hall & TopBar
  - `02_modal_heroes.png` — Modal chọn tướng
  - `03_modal_shop.png` — Modal cửa hàng
  - `04_modal_gate.png` — Modal cổng hầm ngục
  - `05_combat.png` — Đấu trường & HUD chiến đấu
- Đối chiếu **Checklist UI/UX**:
  1. Có chữ tiếng Việt bị cắt, mất dấu, hoặc khó đọc không?
  2. Có nút/khung nào đè lên nhau hoặc tràn khỏi vùng `480×270` (`960×540`) không?
  3. Modal có nằm gọn giữa màn hình và che đúng phía trên TopBar/Joystick không?
  4. Độ tương phản nền–chữ–viền có rõ ràng theo phong cách Pixel Art Dark Fantasy không?
  5. Nhân vật, quái, VFX và thanh HP/MP trong combat có hiển thị đầy đủ, không khung đen/trắng?
- Rà soát code đã thay đổi để tìm lỗi biên (`null` ref, object đã bị `free`, lệch timer/cooldown, `Engine.time_scale` không về `1.0`, rò node).
- Trả về đúng 1 trong 2 trạng thái:
  - `APPROVED` — `0` lỗi Critical/High, `qa-gate.ps1` xanh 100%.
  - `CHANGES_REQUESTED` — danh sách lỗi đánh số gồm mức độ (`Critical` / `High` / `Low`), vị trí (`file:line` hoặc tên ảnh), và đề xuất sửa cụ thể.

---

## 2. Điều kiện dừng & Checkpoint an toàn

- **Số vòng tối đa:** Tối đa **`4` vòng** Builder → Reviewer cho mỗi hạng mục (tránh lặp vô hạn và đốt quota).
- **Điều kiện hoàn thành (`DONE`):**
  1. Reviewer trả `APPROVED` với `0` lỗi Critical/High.
  2. `tools\qa-gate.ps1 -BuildApk` thoát với mã `0` (`QA_GATE: PASSED`).
- **Dừng sớm:** Nếu 2 vòng liên tiếp không còn phát hiện lỗi mới, chốt và báo cáo trạng thái.
- **Lưu ý checkpoint Git:** Hiện repo **chưa khởi tạo Git**. Khuyến nghị chạy `git init` (1 lần duy nhất) trước khi mở vòng lặp lớn để có thể tạo commit checkpoint sau mỗi vòng `APPROVED` và rollback tức thì nếu vòng sau phát sinh lỗi.

---

## 3. Bộ lệnh sẵn có

| Lệnh | Mục đích |
|---|---|
| `powershell -ExecutionPolicy Bypass -File tools\run-tests.ps1` | Chạy Auto QA Suite headless (nhanh, kiểm tra logic + 0 lỗi script) |
| `powershell -ExecutionPolicy Bypass -File tools\capture-screenshots.ps1` | Render OpenGL `960×540` và xuất 5 ảnh PNG vào `build/review_snapshots/` |
| `powershell -ExecutionPolicy Bypass -File tools\qa-gate.ps1` | Cổng kiểm chứng chuẩn (Test + Chụp ảnh) |
| `powershell -ExecutionPolicy Bypass -File tools\qa-gate.ps1 -SkipScreenshots` | Chỉ chạy test logic nhanh |
| `powershell -ExecutionPolicy Bypass -File tools\qa-gate.ps1 -BuildApk` | Đầy đủ: Test + Chụp ảnh + Build `build\glyphcast-debug.apk` |

---

## 4. Mẫu prompt `/teamwork` dùng ngay

Copy đoạn dưới đây vào chat để khởi động vòng lặp Cách 3 cho **Glyphcast v4.0**:

```text
/teamwork Thực hiện nâng cấp Glyphcast v4.0 (gồm 4 hạng mục: Trang bị & Túi đồ 24 ô, Rớt đồ từ quái/Boss có tia sáng theo phẩm chất, Cường hóa +0..+15 với tỉ lệ ??? từ +10 và Bùa bảo hộ, 5 Layout bản đồ có cây/tường/cột chặn đạn).

Tổ chức 2 vai tách biệt:
1. Builder: Làm lần lượt từng hạng mục (mỗi file < 200 dòng, giữ nguyên tách skill theo class). Xong mỗi hạng mục chạy `powershell -ExecutionPolicy Bypass -File tools\run-tests.ps1` rồi bàn giao cho Reviewer.
2. Independent QA/Visual Reviewer (chỉ đọc code, không tự sửa): Chạy `powershell -ExecutionPolicy Bypass -File tools\qa-gate.ps1`, mở cả 5 ảnh trong `build/review_snapshots/` bằng `read_file`, kiểm tra checklist UI tiếng Việt/tràn khung/tương phản và rà soát bug logic. Trả về `APPROVED` hoặc `CHANGES_REQUESTED` kèm `file:line` / tên ảnh.

Quy tắc dừng:
- Tối đa 4 vòng sửa cho mỗi hạng mục.
- Chỉ chuyển sang hạng mục tiếp theo khi Reviewer trả `APPROVED`.
- Khi hoàn tất cả 4 hạng mục, chạy `powershell -ExecutionPolicy Bypass -File tools\qa-gate.ps1 -BuildApk` và báo cáo kết quả cuối cùng.
```
