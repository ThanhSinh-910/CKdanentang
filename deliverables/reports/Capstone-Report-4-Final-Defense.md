# Báo cáo Đồ án Cuối kỳ (Milestone 4 — Final Defense Report): DNGO

**TRƯỜNG ĐẠI HỌC CÔNG NGHỆ THÔNG TIN VÀ TRUYỀN THÔNG VIỆT – HÀN (VKU)**  
**Môn học:** Phát triển Ứng dụng Di động Đa nền tảng (`VKU-MOB2026`)  
**Tên đề tài:** **DNGO — Nền tảng Đi Chợ Online Kết Nối Chợ Truyền Thống**  
**Đồ án tổng hợp (Final Defense Report — Deadline: Week 13, Trọng số: 60%)**  
**Bản phát hành phần mềm:** `v1.0.0+1` (`DNGO-v1.0.0-signed.apk` / `DNGO-v1.0.0-signed.aab`)  
**Thiết kế Figma chính thức:** <https://www.figma.com/design/zPZxAIZr4lOW5qGup9dEiY/week-7?node-id=51-8924>

## Bảng phân công & Đóng góp Thành viên

| STT | Họ và Tên | MSSV | Vai trò & Phân hệ phụ trách | Tỷ lệ đóng góp |
| --- | --- | --- | --- | --- |
| 1 | Trần Khim Bá Triều | `23IT287` | Trưởng nhóm, Clean Architecture, Bếp AI Streaming RAG & On-Device ML Kit, CI/CD | `25%` |
| 2 | Nguyễn Thành Sinh | `23IT.B188` | Cơ sở dữ liệu Cloud Firestore, Bảo mật `firestore.rules`, Động cơ Offline-First SQLite & Đồng bộ | `25%` |
| 3 | Trần Văn Định | `23IT.B042` | Hệ thống UI/UX Figma `week-7` Light/Dark Mode, Phân hệ Người mua & Tiểu thương, Bản đồ OSRM | `25%` |
| 4 | Nguyễn Thanh Long | `23IT.B120` | Phân hệ Shipper COD & Quản lý chợ (Thuế/Sổ thu chi CSV), Kiểm thử tự động & Đóng gói phát hành | `25%` |

**Giảng viên hướng dẫn:** TS. Nguyễn Thành Tuấn (Dr. Nguyen Thanh Tuan)

---

## Tóm tắt (Abstract)

**Tiếng Việt:** Đồ án xây dựng ứng dụng di động đa nền tảng **DNGO** nhằm số hóa chuỗi cung ứng chợ truyền thống Việt Nam kết nối đồng thời bốn nhóm vai trò: **Người mua** (`nguoi_mua`), **Tiểu thương** (`nguoi_ban`), **Shipper** (`nguoi_giao_hang`/`shipper`) và **Ban Quản lý chợ** (`quan_ly_cho`). Ứng dụng phát triển bằng **Flutter & Dart** theo kiến trúc **Clean Architecture 3 tầng** kết hợp **BLoC/Cubit** và **GetIt**, đồng bộ giao diện từ nguyên mẫu **Figma `week-7` (`540 frames`)** hỗ trợ cả **Light Mode** và **Dark Mode**. Hệ thống nổi bật với kiến trúc **Offline-First SQLite** (`cart_local`, `sync_queue`, `SyncManager` retry tối đa 3 lần, `ConflictResolver` `Last-Write-Wins`), hệ thống **AI kép** gồm **Google ML Kit On-Device** (đo độ trễ `Stopwatch` đạt `100.00%` độ chính xác trên 28 mẫu, trung bình `1.902 ms`, P95 `9.440 ms`) và **Gemini 2.5 Flash Streaming + RAG**, bản đồ **CartoDB + OSRM** và lớp bảo mật **Cloud Firestore RBAC** trên 16 collections (`firestore.rules`). Toàn bộ hệ thống vượt qua **178 / 178 bài kiểm thử tự động**, **0 lỗi phân tích tĩnh**, và được ký số phát hành thành công (`DNGO-v1.0.0-signed.apk` và `DNGO-v1.0.0-signed.aab`).

**English:** **DNGO** is a cross-platform Flutter application designed to modernize Vietnam's traditional wet markets by unifying four user personas—Buyers, Stall Sellers, Shippers, and Market Administrators—within a single Material 3 Light/Dark ecosystem aligned with the 540-frame Figma prototype. Built with Clean Architecture (`presentation / domain / data`), BLoC/Cubit, GetIt, and Cloud Firestore RBAC (`16` secured collections/subcollections), DNGO introduces a resilient SQLite Offline-First queue with Last-Write-Wins conflict resolution and a dual-track AI architecture combining Cloud Streaming LLM (`Gemini 2.5 Flash` + Catalog RAG) with zero-cost On-Device Vision & OCR (`Google ML Kit`). Verified benchmarks achieve `100.00%` semantic/OCR accuracy across `28` cases (`1.902 ms` avg, `9.440 ms` P95), `178 / 178` passing automated tests (`95.18%` domain line coverage, `80.53%` AI scanner coverage, `0` analyzer issues), and verified signed Android release artifacts (`APK` and `AAB`).

---

## CHAPTER 1: INTRODUCTION & PROBLEM SPACE

### 1.1 Thực trạng và Bối cảnh Vận hành Chợ Truyền Thống
Chợ truyền thống là kênh phân phối thực phẩm tươi sống cốt lõi tại Việt Nam, nhưng phần lớn hoạt động giữa Người mua, Tiểu thương, Shipper và Ban Quản lý chợ vẫn diễn ra thủ công, thiếu dữ liệu tồn kho theo thời gian thực, thiếu công cụ đối soát tiền mặt COD và quản lý thu thuế sạp minh bạch.

### 1.2 Khó khăn của 4 Nhóm Chủ thể & Khoảng trống Giải pháp
- **Người mua:** Không có thời gian ra chợ giờ cao điểm; lúng túng khi lên thực đơn và định lượng nguyên liệu; dễ mất thao tác giỏ hàng tại khu vực sóng 4G yếu.
- **Tiểu thương:** Không nắm được cảnh báo sắp hết hàng; không có dashboard KPI doanh thu ngày và quản lý đơn hàng theo trạng thái.
- **Shipper:** Phải tự ghi nhớ điểm gom hàng qua nhiều sạp khác nhau trong một chợ; thiếu bảng đối soát tiền thu hộ COD với Ban Quản lý.
- **Ban Quản lý chợ:** Thiếu công cụ duyệt đối tác, sơ đồ bố trí sạp trực quan trên bản đồ, biên lai thu thuế định kỳ và sổ thu chi có thể xuất báo cáo CSV tiếng Việt chuẩn.

### 1.3 Mục tiêu Đề tài & Chuẩn đầu ra (VKU-MOB2026 CLOs)
- **CLO1:** Thiết kế giao diện đa nền tảng đáp ứng Responsive & Material 3 Light/Dark Mode chuẩn Figma `week-7`.
- **CLO2:** Triển khai Clean Architecture, State Management (`flutter_bloc`), Cloud Database & Bảo mật RBAC (`firestore.rules`).
- **CLO3:** Tích hợp khả năng nâng cao gồm On-Device AI (Google ML Kit), Streaming LLM + RAG, Offline-First SQLite Sync và Bản đồ OSRM.
- **CLO4:** Kiểm thử tự động toàn diện, đo lường coverage LCOV thực tế, thiết lập CI/CD và đóng gói ký số phát hành.

---

## CHAPTER 2: REQUIREMENTS ANALYSIS & MOBILE UI/UX DESIGN

### 2.1 User Personas & Use Cases cho 4 Vai trò
1. **Người mua (`nguoi_mua`):** Chọn chợ/vị trí giao (`flutter_map` + OSRM), duyệt sạp/nguyên liệu, chat Bếp AI Streaming RAG, Quét AI On-Device (Ảnh & OCR), Giỏ hàng Offline, Thanh toán COD/VietQR/VNPay, Chat với sạp, Đánh giá sao.
2. **Tiểu thương (`nguoi_ban`):** Dashboard doanh thu hôm nay, cảnh báo tồn kho thấp (`< 10`), quản lý CRUD nguyên liệu, xác nhận/từ chối đơn có lý do, xem hành trình đơn hàng.
3. **Shipper (`shipper`):** Bật/tắt trạng thái Trực tuyến, lọc đơn theo khu chợ, nhận đơn gom nhiều sạp, tick checklist lấy hàng từng sạp, cập nhật tọa độ giao GPS, nộp đối soát COD (`cod_settlements`).
4. **Quản lý chợ (`quan_ly_cho`):** Trung tâm Điều hành Chợ, duyệt tài khoản đối tác (`pending -> approved`), cập nhật Sơ đồ chợ tương tác, thu thuế sạp hàng tháng (`tax_receipts`), Sổ thu chi (`market_ledger`), xuất CSV UTF-8 BOM, xử lý khiếu nại (`disputes`).

### 2.2 Đặc tả Yêu cầu Chức năng (`FR-01` – `FR-12`) & Phi chức năng (`NFR-01` – `NFR-05`)
(Xem chi tiết đầy đủ bảng đặc tả trong tài liệu HTML/PDF Chương 2.)

### 2.3 Hệ thống Design Tokens & Đồng bộ Figma `week-7`
- Palette chuẩn **DNGO Emerald**: Primary `#047857`, Deep Pine `#064E3B`, Header Gradient `#063426`, Mint Surface `#F6F8F6`, Mint Pill `#DCF6EA`, Accent Lime `#C9F68F`, Warm Amber Badge `#FFF0DA` / `#AE450D`, Border `#DEE7E2`.
- Hệ thống `DngoThemeX` (`ThemeExtension<DngoThemeX>`) hỗ trợ chuyển đổi Light Mode / Dark Mode đồng nhất trên Login, Signup, Buyer Home, AI Scanner, Cart, Checkout, Account, Seller Screens, Shipper Dashboard và Admin Portal.

---

## CHAPTER 3: SYSTEM DESIGN & CLEAN ARCHITECTURE

### 3.1 Clean Architecture & Dependency Injection (`GetIt`)
- Tách bạch nghiêm ngặt `presentation / domain / data` cho từng feature (`buyer/home`, `buyer/ai_scanner`, `buyer/cart`, `buyer/order`, `shipper`, `admin/tax_ledger`, `admin/home`, `seller/*`, `chat`, `login`, `signup`, `user`).
- Tầng `domain` thuần Dart đạt **95.18%** line coverage (`434 / 456` dòng trên 32 tệp).

### 3.2 Cloud Firestore (16 Collections/Subcollections) & SQLite Local Schema
- Cloud Firestore (`firestore.rules`): `users`, `markets`, `stalls`, `categories`, `dish_categories`, `dishes`, `ingredients`, `carts/{uid}/items`, `orders`, `cod_settlements`, `tax_receipts`, `market_ledger`, `reviews`, `chat_sessions` + `messages`, `deals`, `vouchers`, `disputes`, `chat_rooms` + `messages`.
- Local SQLite (`core/offline/`): `cart_local`, `sync_queue`, `cached_orders`, `cached_catalog`.

### 3.3 Bảo mật Row-Level Security (`firestore.rules` — 450 dòng)
- Chống tự nâng quyền `role` hoặc tự duyệt `status: approved` trên `users/{uid}`.
- Ràng buộc `changedKeysOnly` trên `orders/{orderId}` để mỗi vai trò chỉ được ghi các trường thuộc thẩm quyền chuyển trạng thái của mình.
- Khóa mặc định `match /{document=**} { allow read, write: if false; }`.

### 3.4 Động cơ Đồng bộ Offline-First & Phân giải Xung đột
- `ConnectivityService` phát trạng thái mạng thời gian thực tới `OfflineStatusBanner`.
- `SyncQueueService` xếp hàng tuần tự (FIFO), `SyncManager` thử lại tối đa 3 lần khi mạng phục hồi, `ConflictResolver` áp dụng `Last-Write-Wins` theo `updatedAt`.

---

## CHAPTER 4: ADVANCED CAPABILITIES & ARTIFICIAL INTELLIGENCE

### 4.1 Google ML Kit On-Device AI & Latency Telemetry
- `OnDeviceAiRepositoryImpl` sử dụng `google_mlkit_image_labeling` và `google_mlkit_text_recognition` kết hợp `IngredientSemanticMatcher` suy luận 100% ngoại tuyến và đo thời gian xử lý bằng `Stopwatch` (`AiScanResultEntity.inferenceLatencyMs`), hiển thị badge `<ms> ms • On-Device` trên giao diện `AiScannerScreen`.

### 4.2 Trợ lý Bếp AI (Gemini 2.5 Flash Streaming + Catalog RAG)
- Gửi ngữ cảnh sạp chợ & nguyên liệu thật vào prompt, stream token qua `generateContentStream`, tích hợp phản hồi nội bộ thông minh khi thiếu API key hoặc mất mạng.

### 4.3 Bản đồ Tương tác (CartoDB + OSRM) & Vận hành Tài chính Chợ
- `MapAddressPickerSheet` dùng `flutter_map` + tile CartoDB Voyager + API định tuyến OSRM (fallback Haversine).
- Admin xuất biên lai thuế và sổ thu chi chợ dưới dạng tệp CSV kèm UTF-8 BOM tương thích Microsoft Excel tiếng Việt.

---

## CHAPTER 5: TESTING, PERFORMANCE PROFILING & EVALUATION

- **Phân tích tĩnh:** `flutter analyze` — **0 issues**.
- **Tổng kiểm thử tự động:** **178 / 178 tests passed**.
- **Benchmark On-Device AI (`ai_benchmark_test.dart`):** `28 / 28` chính xác (**100.00%**), độ trễ trung bình **`1.902 ms`**, P95 **`9.440 ms`**.
- **Độ phủ LCOV (`coverage/lcov.info`):** `ai_scanner` **80.53%** (`546/678`), `all_domain` **95.18%** (`434/456`), `admin_tax_ledger` **67.29%** (`543/807`), `core_offline` **67.12%** (`298/444`), `shipper` **62.83%** (`845/1345`), `chat` **34.89%** (`164/470`), toàn dự án `overall` **28.67%** (`8767/30581` trên 330 tệp).
- **Ký số & Đóng gói phát hành:** `DNGO-v1.0.0-signed.apk` (`170.49 MB`, SHA-256 `681268735A30AA1B47BD884B7AF09BFF4FB257A053A225541C74E2115E0DBDBF`) và `DNGO-v1.0.0-signed.aab` (`122.91 MB`, SHA-256 `71AB3C05782144CAF4C2745640256F014E2536546AB89A7760BB648B821ED31B`).

---

## CHAPTER 6: CONCLUSION, LESSONS LEARNED & FUTURE WORK

Đề tài đã hoàn thành toàn bộ hệ sinh thái 4 vai trò cùng nền tảng kiến trúc Clean Architecture, Offline-First SQLite, AI kép On-Device/Streaming RAG và quy trình kiểm thử/đóng gói ký số đạt chuẩn bảo vệ VKU-MOB2026. Hướng phát triển tiếp theo bao gồm Cloud Functions cho thông báo đẩy FCM theo trạng thái đơn hàng, tích hợp cổng thanh toán VNPay Sandbox IPN Webhook, và huấn luyện mô hình TFLite chuyên biệt cho nông sản Việt Nam.
