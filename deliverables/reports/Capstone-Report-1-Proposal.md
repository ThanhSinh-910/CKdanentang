# Milestone Report 1: Project Proposal & UI/UX Prototype

- **Course:** Cross-Platform Mobile App Development (`VKU-MOB2026`)
- **Project Name:** **DNGO — Nền tảng Đi Chợ Online Kết Nối Chợ Truyền Thống**
- **Milestone:** Report 1 — Proposal, Business Requirements & Figma Prototype (`Deadline: Week 4`, Weight: `10%`)
- **Official Figma Design (540 frames):** <https://www.figma.com/design/zPZxAIZr4lOW5qGup9dEiY/week-7?node-id=51-8924>
- **Giảng viên hướng dẫn:** TS. Nguyễn Thành Tuấn (Dr. Nguyen Thanh Tuan)
- **Team Members & Contribution Matrix:**

| STT | Họ và Tên | MSSV | Vai trò phụ trách | Tỷ lệ đóng góp |
| --- | --- | --- | --- | --- |
| 1 | Trần Khim Bá Triều | `23IT287` | Trưởng nhóm, Kiến trúc Clean Architecture, Bếp AI Streaming RAG & On-Device ML Kit, CI/CD | `25%` |
| 2 | Nguyễn Thành Sinh | `23IT.B188` | Cơ sở dữ liệu Cloud Firestore, Bảo mật `firestore.rules`, Động cơ Offline-First SQLite & Đồng bộ | `25%` |
| 3 | Trần Văn Định | `23IT.B042` | Hệ thống UI/UX Figma `week-7` Light/Dark Mode, Phân hệ Người mua & Tiểu thương, Bản đồ OSRM | `25%` |
| 4 | Nguyễn Thanh Long | `23IT.B120` | Phân hệ Shipper COD & Quản lý chợ (Thuế/Sổ thu chi CSV), Kiểm thử tự động & Đóng gói phát hành | `25%` |

---

## 1. PROJECT MOTIVATION & PROBLEM STATEMENT

### 1.1 Context & Practical Problem Space
Tại Việt Nam, chợ truyền thống (như Chợ Hàn, Chợ Cồn tại Đà Nẵng hoặc Chợ Bến Thành tại TP.HCM) vẫn chiếm tỷ trọng lớn trong thói quen mua thực phẩm tươi sống hằng ngày. Tuy nhiên, cả bốn nhóm chủ thể trong hệ sinh thái chợ đang gặp nhiều điểm nghẽn vận hành:

1. **Người nội trợ & nhân viên văn phòng bận rộn:** Không có đủ thời gian đi chợ giờ cao điểm sáng sớm; khó ước lượng đúng định lượng nguyên liệu cho bữa ăn gia đình 3–5 người hoặc không nhớ danh sách món cần mua khi đến quầy sạp.
2. **Tiểu thương sạp chợ truyền thống:** Chủ yếu bán hàng theo kinh nghiệm, thiếu công cụ quản lý tồn kho, dễ hụt hàng giờ cao điểm, chưa có kênh tiếp nhận đơn online đa kênh và thanh toán minh bạch.
3. **Đội ngũ Shipper giao nhận nội khu chợ:** Một đơn đi chợ thường phải gom hàng từ nhiều sạp (rau, thịt, cá) trong cùng một khu chợ trước khi giao tới một địa chỉ; thiếu checklist gom sạp và công cụ đối soát tiền thu hộ COD minh bạch.
4. **Ban Quản lý chợ (Admin):** Gặp khó khăn trong việc theo dõi vị trí quầy sạp trên mặt bằng thực tế, xét duyệt đối tác mới, thu thuế gian hàng định kỳ và lưu vết sổ thu chi minh bạch.

Ứng dụng **DNGO** được đề xuất như một giải pháp đa nền tảng (**Android / iOS / Web** trên Flutter) tích hợp **AI đa phương thức** (Gemini Streaming + RAG danh mục chợ và On-Device Google ML Kit), **bản đồ số hóa OSRM + CartoDB**, và cơ chế **Offline-First SQLite** đảm bảo vận hành ổn định ngay cả tại các khu vực chợ phủ sóng di động yếu.

### 1.2 Target User Personas & Typical User Stories

| Vai trò hệ thống (`role`) | Đối tượng mục tiêu | Nhu cầu cốt lõi (Pain Points & Goals) | Typical User Story |
| --- | --- | --- | --- |
| **Người mua** (`nguoi_mua`) | Người nội trợ, nhân viên văn phòng, sinh viên (20–48 tuổi) | Lên thực đơn nhanh theo ngân sách; quét ảnh thực phẩm hoặc danh sách giấy khi đi chợ; mua hàng ngay cả khi mạng chập chờn | *"Là người nội trợ bận rộn, tôi muốn chụp ảnh ghi chú đi chợ bằng **Quét AI On-Device** để hệ thống tự khớp nguyên liệu từ sạp gần nhất và thêm vào giỏ ngay cả khi sóng 4G ở hầm chung cư yếu."* |
| **Tiểu thương** (`nguoi_ban`) | Chủ sạp thịt, cá, rau củ, gia vị trong chợ | Theo dõi đơn mới theo thời gian thực, cập nhật giá/tồn kho nhanh, cảnh báo sắp hết hàng (`stock < 10`) và đối soát doanh thu cuối ngày | *"Là chủ sạp gia cầm, tôi muốn nhận thông báo đơn mới tức thì, bấm Xác nhận/Từ chối rõ lý do và xem cảnh báo tồn kho thấp để nhập hàng kịp phiên chợ sáng."* |
| **Shipper** (`nguoi_giao_hang` / `shipper`) | Tài xế giao hàng gắn với từng khu chợ | Nhận đơn gần chợ, xem lộ trình gom hàng đa sạp theo checklist, chỉ đường GPS đến khách và đối soát tiền mặt COD rõ ràng | *"Là shipper tại Chợ Hàn, tôi muốn lọc đơn theo khu chợ đang trực, tick từng sạp đã lấy đủ đồ và xác nhận đối soát ví COD cuối ca với Ban Quản lý."* |
| **Quản lý chợ** (`quan_ly_cho`) | Cán bộ Ban Quản lý chợ truyền thống | Quản lý sơ đồ sạp trực quan (`flutter_map`), duyệt hồ sơ tiểu thương/shipper, thu thuế sạp hàng tháng & xuất CSV | *"Là Quản lý chợ, tôi muốn quản lý trạng thái thu thuế từng sạp theo tháng, in/xuất báo cáo CSV chuẩn UTF-8 cho Excel và xử lý khiếu nại đơn hàng trên một bảng điều khiển."* |

---

## 2. SYSTEM SCOPE & FUNCTIONAL SPECIFICATIONS

| # | Feature Category | Concrete Feature | Priority | Business Logic & Scope |
| --- | --- | --- | --- | --- |
| **FR-01** | Auth & RBAC | Đăng ký, đăng nhập & điều hướng tự động 4 vai trò (`nguoi_mua`, `nguoi_ban`, `shipper`, `quan_ly_cho`) | **P0** | Xác thực qua Firebase Auth + kiểm tra trạng thái duyệt `approved` trong Firestore `users/{uid}` trước khi mở giao diện đối tác |
| **FR-02** | Buyer Catalog | Chọn chợ, duyệt danh mục, xem chi tiết sạp, món ăn & nguyên liệu | **P0** | Truy vấn Firestore kết hợp bộ đệm SQLite cục bộ (`categories`, `ingredients`) giúp hiển thị tức thì khi mất mạng |
| **FR-03** | Generative AI | Trợ lý Bếp AI Streaming + RAG gợi ý thực đơn & nguyên liệu theo ngân sách | **P0** | `Gemini 2.5 Flash` stream từng token (`generateContentStream`) kèm ngữ cảnh sạp/giá thực tế và bộ phản hồi nội bộ fallback |
| **FR-04** | On-Device AI | Quét AI On-Device: Nhận diện ảnh nguyên liệu & Quét danh sách OCR | **P0** | Google ML Kit (`ImageLabeler`, `TextRecognizer`) chạy hoàn toàn ngoại tuyến + `IngredientSemanticMatcher` đo độ trễ `Stopwatch` (`ms`) |
| **FR-05** | Cart & Offline | Giỏ hàng đa gian hàng hỗ trợ Offline-First & tự động đồng bộ | **P0** | Lưu tức thì vào bảng `cart_local` và hàng đợi `sync_queue` (SQLite); `SyncManager` đồng bộ tối đa 3 lần retry với `ConflictResolver` (`Last-Write-Wins`) |
| **FR-06** | Map & Logistics | Ghim địa chỉ giao hàng & tính khoảng cách / phí ship tự động | **P1** | Hiển thị bản đồ CartoDB Voyager (`flutter_map`), tính lộ trình thực tế qua API OSRM kèm công thức Haversine dự phòng |
| **FR-07** | Payment & Orders | Thanh toán COD / VietQR / VNPay, hành trình đơn 5 trạng thái & hủy đơn offline | **P0** | Chuyển trạng thái hợp lệ `chua_xac_nhan → da_xac_nhan → dang_giao → hoan_tat / da_huy`, hiển thị `OrderTimelineWidget` |
| **FR-08** | Seller Portal | Dashboard KPI, quản lý sạp/nguyên liệu CRUD, xử lý đơn & cảnh báo tồn kho | **P0** | Tính tổng doanh thu trong ngày, lọc tab trạng thái đơn, cập nhật `stock` và ẩn/hiện nguyên liệu trên chợ |
| **FR-09** | Shipper Portal | Bật trực tuyến, nhận đơn đa sạp theo chợ, checklist gom hàng & ví COD | **P0** | `ShipperCubit` quản lý nhận đơn, đánh dấu `pickedUpStalls`, cập nhật tọa độ giao hàng GPS và gửi phiếu đối soát `cod_settlements` |
| **FR-10** | Admin Market & Tax | Duyệt đối tác, bản đồ sơ đồ sạp, thu thuế tháng, sổ thu chi & xuất CSV | **P0** | Thu thuế từng sạp (`tax_receipts`), ghi nhận thu/chi (`market_ledger`), xuất CSV UTF-8 BOM mở chuẩn trên Excel tiếng Việt |
| **FR-11** | Social & Support | Chat realtime Buyer–Seller (`chat_rooms`), Đánh giá sao (`reviews`) & Khiếu nại (`disputes`) | **P1** | Streaming tin nhắn theo phòng chat và tổng hợp điểm đánh giá gian hàng |
| **FR-12** | Theme & Cross-Platform | Material 3 Light / Dark Mode đồng bộ Figma & Responsive Desktop Web | **P1** | Tự động giữ khung tối đa `520px` trên màn hình `> 640px`, chuyển đổi Light/Dark Mode thời gian thực |

### Non-Functional Specifications
- **Kiến trúc chuẩn:** Clean Architecture 3 tầng (`presentation / domain / data`) + `GetIt` Dependency Injection + `BLoC/Cubit`.
- **Thiết kế Figma đồng bộ:** Tuân thủ hệ màu DNGO Emerald (`#047857`, `#064E3B`, `#063426`, `#F6F8F6`, `#DCF6EA`, `#FFF0DA`, `#AE450D`), font **Roboto**, bo góc chuẩn `15px–24px`.
- **Bảo mật dữ liệu:** `firestore.rules` kiểm soát chặt quyền đọc/ghi theo `uid`, `role` và `isApproved()`, ngăn leo thang đặc quyền tại client.

---

## 3. TECH STACK & INITIAL ARCHITECTURE

| Thành phần (Layer) | Công nghệ lựa chọn | Phiên bản / Ghi chú kỹ thuật | Vai trò trong hệ thống |
| --- | --- | --- | --- |
| **Cross-Platform Framework** | Flutter & Dart SDK | Dart `^3.9.2`, Material 3 | Một codebase biên dịch cho Android APK/AAB, iOS và Web |
| **State Management & DI** | `flutter_bloc` + `equatable` + `get_it` | Cubit theo từng màn hình/luồng | Tách biệt trạng thái UI khỏi xử lý nghiệp vụ và dễ viết Unit Test |
| **Cloud Backend & Auth** | Firebase Auth + Cloud Firestore | NoSQL Realtime + 16 collections | Xác thực 4 vai trò, phân quyền RBAC qua `firestore.rules` |
| **Local Offline Database** | `sqflite` (`sqflite_common_ffi` cho test) + `shared_preferences` | 4 bảng lõi (`cart_local`, `sync_queue`, `cached_orders`, `cached_catalog`) | Vận hành giỏ hàng, lịch sử đơn và danh mục chợ không cần kết nối mạng |
| **On-Device & Cloud AI** | `google_mlkit_image_labeling`, `google_mlkit_text_recognition`, `firebase_ai` / Gemini 2.5 Flash | Chạy song song Cloud Streaming & Local ML Kit | Nhận diện ảnh nguyên liệu & OCR offline trên máy; Bếp AI Streaming + RAG |
| **Bản đồ & Định vị** | `flutter_map` + `geolocator` + OSRM | Tile CartoDB Voyager + GPS | Chọn vị trí chợ/giao hàng, vẽ sơ đồ sạp và tính khoảng cách giao |
| **UI/UX Prototype** | Figma (`week-7`) + HTML Prototype | `540` frames trên `node-id=51-8924` | Kim chỉ nam thống nhất layout 4 vai trò (Người mua, Tiểu thương, Shipper, Admin) |
| **CI/CD & Kiểm thử** | GitHub Actions + Fastlane + `mocktail` | `ci.yml` + `release.yml` + `flutter_test` | Phân tích tĩnh, chạy test tự động, đóng gói ký số phát hành |

---

## 4. PROTOTYPE & UI ALIGNMENT SNAPSHOT

Giao diện ứng dụng đã được đồng bộ hóa từ nguyên mẫu **Figma `week-7`** (`540 frames`) cho cả **Light Mode** và **Dark Mode**:

- **Figma Design URL:** <https://www.figma.com/design/zPZxAIZr4lOW5qGup9dEiY/week-7?node-id=51-8924>
- **Interactive HTML Prototype cục bộ:** `docs/prototype/index.html`
- **Ảnh chụp màn hình Flutter thực tế:** Xem bộ 10 ảnh độ phân giải cao trong `deliverables/screenshots/` (đại diện cả 4 vai trò: Đăng nhập Light/Dark, Trang chủ Buyer + Bếp AI, Quét AI On-Device ML Kit, Giỏ hàng Dark Mode, Đơn hàng Tiểu thương, Dashboard Shipper, Thu thuế & Điều hành Admin).
