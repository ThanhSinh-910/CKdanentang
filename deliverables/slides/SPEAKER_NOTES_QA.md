# Hướng Dẫn Thuyết Trình & Bộ Câu Hỏi Phản Biện (Speaker Notes & Q&A — DNGO)

- **Tổng thời lượng trình bày:** 10–12 phút (trung bình ~45–60 giây mỗi slide) + 5 phút hỏi đáp Hội đồng.
- **Tệp trình chiếu:** [`DNGO-Oral-Defense-Slides.html`](DNGO-Oral-Defense-Slides.html) (hỗ trợ phím `←` / `→` hoặc bản PDF `DNGO-Oral-Defense-Slides.pdf`).

---

## 1. Ghi Chú Thuyết Trình Theo Từng Slide (12 Slides)

- **Slide 01 (0:45) — Giới thiệu & Team:** Chào Hội đồng, giới thiệu tên đề tài **DNGO** — giải pháp đi chợ truyền thống 4 vai trò phát triển bằng Flutter, đồng bộ nguyên mẫu Figma `week-7` hỗ trợ cả Light & Dark Mode.
- **Slide 02 (0:50) — Vấn đề thực tiễn:** Nhấn mạnh 4 điểm nghẽn riêng biệt: Người mua mất sóng trong chợ, Tiểu thương thiếu tồn kho real-time, Shipper phải gom từ nhiều sạp trên 1 đơn, Ban quản lý thiếu số hóa thuế & mặt bằng.
- **Slide 03 (0:55) — Giải pháp hệ sinh thái:** Trình bày luồng đơn hàng khép kín trên sơ đồ 4 vai trò từ gợi ý Bếp AI đến đối soát ví COD và sổ thu chi chợ.
- **Slide 04 (0:50) — UI/UX Figma & Dark Mode:** Giới thiệu bảng token màu Emerald (`#047857`, `#064E3B`, `#F6F8F6`) qua `DngoThemeX`, cho Hội đồng thấy màn hình thật Light vs Dark và Trợ lý Bếp AI Streaming RAG.
- **Slide 05 (1:00) — Clean Architecture:** Nhấn mạnh tách bạch `presentation / domain / data`, `domain` thuần Dart đạt **95.18%** coverage, giúp viết test cực nhanh thông qua `GetIt` DI.
- **Slide 06 (0:55) — Cloud DB & Bảo mật RBAC:** Nêu bật 16 collections Firestore và cơ chế bảo vệ chống tự nâng quyền (`role`/`status`) cùng `changedKeysOnly()` trong 450 dòng `firestore.rules` và quy tắc `Default Deny`.
- **Slide 07 (1:00) — AI Kép & Đo trễ On-Device:** Điểm nhấn kỹ thuật! Giải thích vì sao chọn ML Kit On-Device kết hợp Gemini Streaming: AI Scanner đạt **100.00% (28/28)**, độ trễ trung bình **1.902 ms** (`P95 = 9.440 ms`), có badge `ms • On-Device` đo bằng `Stopwatch` ngay trên màn hình.
- **Slide 08 (0:55) — Offline-First SQLite:** Trình bày 4 bảng SQLite (`cart_local`, `sync_queue`, `cached_orders`, `cached_catalog`), `OfflineStatusBanner`, `SyncManager` retry tối đa 3 lần và chiến lược `ConflictResolver (Last-Write-Wins)`.
- **Slide 09 (0:55) — Seller, Shipper & Admin:** Lướt nhanh màn hình thực tế của 3 vai trò còn lại: Seller KPI & multi-tab order, Shipper gom đa sạp + COD, Admin thu thuế & xuất CSV **UTF-8 BOM** mở chuẩn Excel.
- **Slide 10 (1:00) — Testing & LCOV Coverage:** Trình bày trung thực số liệu kiểm chứng: **0** analyzer issues, **178/178** tests pass, độ phủ trên `coverage/lcov.info` (`metrics_snapshot.json`): Domain **95.18%**, AI Scanner **80.53%**, Admin Tax/Ledger **67.29%**, Offline Core **67.12%**, Shipper **62.83%**, Overall **28.67%** (do dự án chứa nhiều tệp UI màn hình lớn).
- **Slide 11 (0:45) — CI/CD & Production Builds:** Trình bày pipeline GitHub Actions + Fastlane, bản ký số `DNGO-v1.0.0-signed.apk` (`170.49 MB`) và `.aab` (`122.91 MB`) đã xác thực chữ ký `apksigner` & `jarsigner`, cùng cách quay video USB bằng `record_demo_usb.ps1`.
- **Slide 12 (0:30) — Kết luận & Q&A:** Tóm lược CLO1–CLO4, nêu hướng nâng cấp Cloud Functions FCM + VNPay IPN + TFLite nông sản Việt và mời Hội đồng đặt câu hỏi.

---

## 2. 10 Câu Hỏi Phản Biện Dự Kiến & Gợi Ý Trả Lời Chuẩn Xác

1. **Hội đồng:** *Vì sao nhóm kết hợp cả Gemini 2.5 Flash lẫn Google ML Kit On-Device mà không dùng một loại AI duy nhất?*  
   **Trả lời:** Vì đặc thù đi chợ có hai nhu cầu đối lập: tư vấn thực đơn/ngân sách cần suy luận ngôn ngữ sâu (`Gemini Streaming + RAG`), trong khi chụp ảnh nguyên liệu hay quét danh sách đi chợ tại sạp lại cần phản hồi tức thì dưới 16ms, chi phí API bằng 0đ và chạy được cả khi mất sóng 4G (`Google ML Kit` trung bình `1.902 ms`).
2. **Hội đồng:** *Nếu người dùng cố tình sửa `role` thành `quan_ly_cho` khi gửi request đăng ký lên Firestore thì hệ thống chặn thế nào?*  
   **Trả lời:** Trong `firestore.rules`, quy tắc match `/users/{uid}` chỉ cho phép tạo tài khoản với trường hợp lệ và chặn tuyệt đối việc client thay đổi `role` hoặc đặt `status = 'approved'` nếu không có quyền `isAdmin()`.
3. **Hội đồng:** *Khi người mua vừa sửa số lượng trong giỏ hàng trên điện thoại đang offline, vừa mở tài khoản trên Web sửa cùng món đó trước khi điện thoại có mạng lại thì xử lý ra sao?*  
   **Trả lời:** Mỗi bản ghi trong `cart_local` và `sync_queue` đều gắn dấu thời gian `updatedAt`. Khi `SyncManager` đẩy hàng đợi lên, `ConflictResolver` áp dụng chiến lược **Last-Write-Wins (LWW)** so sánh mốc `updatedAt` để giữ phiên bản cập nhật sau cùng, tránh ghi đè mù quáng.
4. **Hội đồng:** *Vì sao tổng coverage dự án đạt 28.67% trong khi Domain lại đạt 95.18%?*  
   **Trả lời:** Theo cấu trúc thực tế trong `coverage/lcov.info` (`8767 / 30581` dòng trên 330 tệp), nhóm tập trung kiểm thử chuyên sâu vào toàn bộ tầng nghiệp vụ `domain` (95.18%), `ai_scanner` (80.53%), `admin_tax_ledger` (67.29%), `core_offline` (67.12%) và `shipper` (62.83%); phần còn lại chủ yếu là các màn hình UI phụ thuộc Firebase Runtime/Map tiles chưa tách mock toàn phần.
5. **Hội đồng:** *Làm sao nhóm test được SQLite (`sqflite`) trên Windows/CI Linux mà không cần Android Emulator?*  
   **Trả lời:** Nhóm khởi tạo `sqfliteFfiInit()` từ gói `sqflite_common_ffi` trong môi trường unit test để chạy engine SQLite thật trên bộ nhớ/tệp cục bộ với tốc độ mili-giây.
6. **Hội đồng:** *Vì sao Shipper lại cần checklist theo từng sạp thay vì xác nhận chung 1 lần?*  
   **Trả lời:** Đặc thù chợ truyền thống là một đơn hàng thường mua nhiều loại thực phẩm ở các quầy tách biệt (thịt, rau, cá). Trường `pickedUpStalls` và `markStallPickedUp` giúp Shipper đánh dấu từng sạp đã lấy đủ hàng trước khi bấm bắt đầu giao (`dang_giao`).
7. **Hội đồng:** *Xuất file CSV báo cáo thuế chợ có bị lỗi font tiếng Việt khi Ban Quản lý mở bằng Microsoft Excel không?*  
   **Trả lời:** Không, module `admin/tax_ledger` chèn sẵn ký tự **UTF-8 BOM (`\uFEFF`)** ở đầu luồng CSV trước khi chia sẻ/tải về, giúp Excel Windows/macOS nhận diện chính xác bảng mã UTF-8 tiếng Việt.
8. **Hội đồng:** *Ứng dụng có hoạt động được nếu người dùng không nhập Gemini API Key không?*  
   **Trả lời:** Có. Tính năng **Quét AI On-Device (ML Kit)** hoàn toàn không cần API key; còn **Trợ lý Bếp AI** có cơ chế chuyển sang bộ gợi ý thực đơn & RAG nội bộ (Local Fallback) ngay khi chưa cấu hình key hoặc thiết bị ngoại tuyến.
9. **Hội đồng:** *Nhóm đã làm gì để bảo mật khóa ký số `upload-keystore.jks` không bị lộ lên GitHub?*  
   **Trả lời:** Cả `android/app/upload-keystore.jks` và `android/key.properties` đều được đưa vào `.gitignore`, không commit vào lịch sử Git; khi build trên CI/CD (`release.yml`), keystore được giải mã động từ GitHub Secrets.
10. **Hội đồng:** *Vì sao nhóm lại đo `Stopwatch` bên trong Repository thay vì đo ở UI Widget?*  
    **Trả lời:** Đo tại `OnDeviceAiRepositoryImpl` phản ánh chính xác thời gian xử lý của thuật toán ML Kit + Semantic Matcher + đối chiếu danh mục mà không bị nhiễu bởi thời gian render khung hình UI, đồng thời cho phép lưu thẳng `inferenceLatencyMs` vào Entity để kiểm chứng trong automated benchmark test.
