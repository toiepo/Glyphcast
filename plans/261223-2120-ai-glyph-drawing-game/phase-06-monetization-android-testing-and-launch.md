# Phase 06: Kiếm tiền, Closed Test, Retrain AI & Phát hành Google Play

## Context Links
- Overview: [plan.md](plan.md)
- Phase trước: [phase-05-pixel-art-16x16-audio-and-juice.md](phase-05-pixel-art-16x16-audio-and-juice.md)
- Lộ trình gốc: [project-roadmap.md](../../docs/project-roadmap.md)

## Overview
- **Ưu tiên:** Cao (mốc phát hành v1.0)
- **Trạng thái:** Planned
- **Ước lượng:** ~2 tuần (khởi động Closed Test sớm để chạy song song bộ đếm 14 ngày của Google Play)
- **Mục tiêu:** Chuyển sang Gradle Build Template để tích hợp **Remove Ads IAP** & **Rewarded Ads**, chạy **Closed Testing (12 testers / 14 ngày liên tục)**, **retrain lại `glyph_model.json` từ dữ liệu vẽ thật** của testers (mục tiêu `≥ 98%`!), tối ưu ASO + video marketing và xuất **`.aab` Production v1.0**.

## Key Insights
- **Chính sách Google Play:** Tài khoản cá nhân mới bắt buộc Closed Testing tối thiểu **12 testers trong 14 ngày liên tục** trước khi mở Production. Nên bật kênh test ngay khi xong Phase 04–05 để không phải ngồi chờ rỗng.
- **Lợi thế của dữ liệu thật từ testers:** Chỉ cần `12` người chơi mỗi người phát sinh `50–100` nét vẽ thử (opt-in trong bản Closed Test), bạn đã có thêm **`600–1,200` mẫu vẽ ngón cái đa thiết bị** → retrain Phase 01 sẽ đẩy AI từ `~93%` lên **`> 98%`** thực chiến trước ngày launch!

## Requirements
### Chức năng (Functional)
- **Rewarded Ads (tùy chọn 100%):** (1) Hồi sinh 1 lần/màn (60% HP + đẩy lùi quái), (2) Nhân đôi Vàng cuối màn, (3) Đổi lại 3 thẻ tăng cường (1 lần/lượt).
- **One-time IAP:** SKU `remove_ads_once` (`$2.99–$4.99`) — khi đã mua (`no_ads_purchased == true`), mọi nút thưởng nhận ngay không cần xem video.
- **Nút Khôi phục giao dịch (Restore Purchases)** trong Settings (bắt buộc cho Google Play UX).
- **Thu thập nét vẽ ẩn danh (chỉ bật trong bản Closed Test opt-in, tắt hẳn ở Production):** ghi file JSON cục bộ cho tester gửi lại hoặc nút Export log để retrain model.
- **Release signing:** tạo `release.keystore` riêng (không dùng `debug.keystore`), sao lưu mật khẩu an toàn ngoài Git.

### Phi chức năng (Non-Functional)
- Đáp ứng API level & yêu cầu 64-bit (`arm64-v8a`) hiện hành của Google Play.
- Chạy ổn định trên ≥ 2 kích thước màn hình (16:9 và 19.5:9 / 20:9 có notch) và máy cấu hình thấp.
- Chính sách quyền riêng tư (Privacy Policy URL) rõ ràng do có tích hợp SDK quảng cáo.

## Architecture
- `autoload/billing_manager.gd`: wrapper `GodotGooglePlayBilling` (graceful fallback khi chạy PC debug).
- `autoload/ads_manager.gd`: wrapper Rewarded Ads (interface `show_rewarded(placement, on_rewarded)`).
- Gradle Build Template (`gradle_build/use_gradle_build=true` với OpenJDK 17 + Android SDK đã cài sẵn ở máy).

## Related Code Files
- **Tạo mới:** `autoload/billing_manager.gd`, `autoload/ads_manager.gd`, `docs/privacy-policy.md`, `docs/store-listing-aso.md`, `tools/build-release-aab.ps1`.
- **Sửa đổi:** `export_presets.cfg` (bật `use_gradle_build=true`, release keystore, tăng `version/code`), `project.godot` (autoload mới), `resources/ml/glyph_model.json` (bản retrain v2 từ dữ liệu Closed Test), `scripts/ui/settings_panel.gd` (nút Remove Ads & Restore Purchases), `scripts/ui/result_picker/perk_picker` (nút Revive / x2 Gold / Reroll).

## Implementation Steps
1. Cài đặt Gradle Build Template của Godot 4.8 và xác nhận build `.aab` trắng thành công với OpenJDK 17.
2. Tích hợp `GodotGooglePlayBilling` (`remove_ads_once` + restore) và SDK Rewarded Ads (test bằng **Ad Unit ID test của Google**, tuyệt đối không tự bấm quảng cáo thật).
3. Viết `docs/privacy-policy.md`, tạo key `release.keystore` (để ngoài repo!), cấu hình Google Play Console (Internal Testing → Closed Testing).
4. Mời ≥ 12 testers (ưu tiên bạn bè + cộng đồng indie/Godot) chạy **14 ngày liên tục**; thu thập phản hồi về: (a) độ nhạy vẽ 7 hình, (b) cân bằng HP/Vàng Màn 1–10, (c) crash/ANR/kẹt slow-mo.
5. **Retrain AI v2:** trộn nét vẽ thật từ testers vào `tools/ml/data/human_glyphs.json`, chạy lại pipeline Phase 01 → verify parity Phase 02 → cập nhật `glyph_model.json` nếu `human_holdout_recall` tăng rõ rệt và `junk FAR < 2%`.
6. Quay **3–5 clip dọc 15–30s** (TikTok / YouTube Shorts / Reels) khai thác cảnh vẽ ấn slow-mo nổ quái & `☆ GLYPH CLASH!`, hoàn thiện ASO (tiêu đề, mô tả ngắn/dài, 5–8 screenshot, feature graphic `1024×500`).
7. Xuất **`.aab` Production v1.0** (`tools/build-release-aab.ps1`), tắt mọi flag debug/collector và nộp duyệt Google Play Production.

## Todo List
- [ ] Cài Gradle Build Template & test build `.aab` với OpenJDK 17
- [ ] Tích hợp `billing_manager.gd` (Remove Ads + Restore) và `ads_manager.gd` (Test ID)
- [ ] Tạo `release.keystore` (sao lưu ngoài repo) & `docs/privacy-policy.md`
- [ ] Mở Closed Testing (≥ 12 testers, theo dõi đủ 14 ngày liên tục)
- [ ] Retrain `glyph_model.json` v2 từ nét vẽ thật & verify lại parity `< 1e-4`
- [ ] Quay 3–5 clip 15–30s + hoàn thiện ASO Store Listing
- [ ] Nộp Production Release **v1.0** (`.aab`)

## Success Criteria
- Đủ `14` ngày Closed Test với `≥ 12` testers, tỷ lệ crash-free **`≥ 99%`**.
- Sau retrain v2: `human_holdout_recall >= 96%`, `junk_false_accept_rate < 2%`.
- Giao dịch test `remove_ads_once`, Restore Purchases và cả 3 vị trí Rewarded Ads hoạt động không lỗi.
- Xuất `.aab` ký release keystore hợp lệ và pass kiểm tra trước phát hành trên Play Console.

## Risk Assessment
| Rủi ro | Khả năng | Giảm thiểu |
|---|---|---|
| Chậm tuyển đủ 12 testers | Trung bình | Tuyển sẵn từ cuối Phase 04 (cộng đồng Discord/Reddit r/AndroidGaming, r/godot) |
| Xung đột phiên bản Gradle/Kotlin khi bật `GodotGooglePlayBilling` | Trung bình | Test build `.aab` sớm ngay đầu Phase 06 trước khi sửa sâu UI; dùng đúng plugin bản tương thích Godot 4.8 |
| Quên tắt Ad Test ID hoặc flag thu thập nét vẽ khi nộp Production | Thấp | Kiểm tra bằng checklist pre-release trong `tools/build-release-aab.ps1` (grep `TEST_MODE` / `collector`) |
| Mất `release.keystore` | Thấp (nhưng chí mạng) | Bật **Play App Signing** trên Google Play Console và sao lưu keystore 2 nơi ngoài máy |

## Security & Performance Considerations
- Tuyệt đối không commit `release.keystore`, mật khẩu ký, hay AdMob App Secret vào Git.
- Tắt hoàn toàn logging tọa độ vẽ người dùng và `emulate_touch_from_mouse` trong bản Production.
- Tuân thủ Data Safety Form trên Google Play Console đúng với SDK quảng cáo/thanh toán đã tích hợp.

## Next Steps
- Sau khi phát hành **v1.0**, theo dõi review & retention ngày 1/ngày 7 để lên kế hoạch **v1.1** (hệ thống trang bị tối giản 3 ô rớt từ Boss, thêm 2–4 hình ấn chú mới, bảng xếp hạng Endless, Chương 2).
