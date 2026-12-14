# Milestone Report 2: Clean Architecture, Database Schema & Core Progress

- **Course:** Cross-Platform Mobile App Development (`VKU-MOB2026`)
- **Project Name:** **DNGO — Nền tảng Đi Chợ Online Kết Nối Chợ Truyền Thống**
- **Milestone:** Report 2 — Architecture, Cloud Database Schema & RBAC (`Deadline: Week 8`, Weight: `15%`)
- **Repository Baseline Tag:** `v1.0.0` (Local `HEAD`)
- **Giảng viên hướng dẫn:** TS. Nguyễn Thành Tuấn (Dr. Nguyen Thanh Tuan)
- **Team Members & Contribution Matrix:**

| STT | Họ và Tên | MSSV | Vai trò phụ trách | Tỷ lệ đóng góp |
| --- | --- | --- | --- | --- |
| 1 | Trần Khim Bá Triều | `23IT287` | Trưởng nhóm, Clean Architecture, Bếp AI Streaming RAG & On-Device ML Kit, CI/CD | `25%` |
| 2 | Nguyễn Thành Sinh | `23IT.B188` | Cơ sở dữ liệu Cloud Firestore, Bảo mật `firestore.rules`, Động cơ Offline-First SQLite & Đồng bộ | `25%` |
| 3 | Trần Văn Định | `23IT.B042` | Hệ thống UI/UX Figma `week-7` Light/Dark Mode, Phân hệ Người mua & Tiểu thương, Bản đồ OSRM | `25%` |
| 4 | Nguyễn Thanh Long | `23IT.B120` | Phân hệ Shipper COD & Quản lý chợ (Thuế/Sổ thu chi CSV), Kiểm thử tự động & Đóng gói phát hành | `25%` |

---

## 1. CLEAN ARCHITECTURE IMPLEMENTATION

Hệ thống DNGO áp dụng mô hình **Feature-first Clean Architecture** kết hợp **BLoC/Cubit** và **GetIt Dependency Injection** (`lib/core/dependency/injection.dart`):

1. **Presentation Layer (`presentation/`):**
   - Chứa các `Screen`, `Widget` theo bộ token Figma `DNGO Emerald` (`DngoThemeX`, Light & Dark Mode) và các `Cubit` / `State` bất biến (`Equatable`).
   - Không truy cập trực tiếp `CloudFirestore`, `FirebaseAuth` hoặc `sqflite`; mọi tác vụ nghiệp vụ đi qua `UseCase`.
2. **Domain Layer (`domain/`):**
   - Pure Dart (`entities/`, `repositories/`, `usecases/`).
   - Các `Entity` tiêu biểu: `AiChatEntity`, `AiScanResultEntity`, `CartItemEntity`, `OrderEntity`, `ShipperOrderEntity`, `ShipperWalletSummaryEntity`, `TaxOverviewSummaryEntity`, `StallTaxStatusEntity`, `TaxReceiptEntity`, `MarketLedgerEntryEntity`.
   - Độ phủ kiểm thử tự động hiện tại trên toàn bộ `domain/`: **95.18%** (`434 / 456` dòng trên 32 tệp, trích từ `deliverables/metrics_snapshot.json`).
3. **Data Layer (`data/` & `core/services/`):**
   - Hiện thực các Repository Contract từ `domain`, phối hợp nguồn dữ liệu **Cloud Firestore** (online), **SQLite** (`sqflite` cho offline persistence), **Google ML Kit** (on-device vision/OCR) và **Gemini AI / OSRM**.
   - Cơ chế đồng bộ hàng đợi (`SyncQueueService`, `SyncManager`, `ConflictResolver`) xử lý ngoại tuyến liền mạch.

---

## 2. DATABASE SCHEMA & SECURITY POLICIES

### 2.1 Cloud Firestore Schema (16 Collections / Subcollections + Local SQLite)
Tất cả 16 cấu trúc collection trong Cloud Firestore đã được thiết kế và kiểm soát trong `firestore.rules`:

| # | Collection / Subcollection Path | Vai trò nghiệp vụ chính |
| --- | --- | --- |
| 1 | `/users/{uid}` | Hồ sơ 4 vai trò (`role`), trạng thái duyệt (`status`), thông tin liên hệ |
| 2 | `/markets/{marketId}` | Thông tin khu chợ truyền thống, tọa độ tâm bản đồ & kích thước sơ đồ lưới |
| 3 | `/stalls/{stallId}` | Thông tin sạp hàng, vị trí trên sơ đồ chợ, liên kết tiểu thương `ownerId` |
| 4 | `/categories/{categoryId}` | Danh mục nhóm nguyên liệu (Thịt, Hải sản, Rau củ, Gia vị...) |
| 5 | `/dish_categories/{categoryId}` | Nhóm món ăn gợi ý |
| 6 | `/dishes/{dishId}` | Danh sách món ăn và công thức kèm thành phần nguyên liệu |
| 7 | `/ingredients/{ingredientId}` | Mặt hàng nguyên liệu đang bán tại các sạp (`gia_goc`, `phan_tram_giam`, `so_luong_ban`, `don_vi`) |
| 8 | `/carts/{uid}/items/{itemId}` | Giỏ hàng cá nhân hóa trên cloud đồng bộ cùng `cart_local` SQLite |
| 9 | `/orders/{orderId}` | Đơn hàng liên thông Người mua → Tiểu thương → Shipper (`items`, `stallIds`, `shipperId`, `status`) |
| 10 | `/cod_settlements/{settlementId}` | Phiếu đối soát tiền thu hộ COD giữa Shipper và Ban Quản lý chợ |
| 11 | `/tax_receipts/{receiptId}` | Biên lai thu thuế gian hàng hàng tháng của Ban Quản lý chợ |
| 12 | `/market_ledger/{entryId}` | Sổ thu chi minh bạch của chợ truyền thống |
| 13 | `/reviews/{reviewId}` | Đánh giá sao & nhận xét của người mua theo đơn hàng |
| 14 | `/chat_sessions/{sessionId}` + `/messages/{messageId}` | Lịch sử hội thoại với Trợ lý Bếp AI |
| 15 | `/deals/{dealId}`, `/vouchers/{voucherId}`, `/disputes/{disputeId}` | Khuyến mãi Flash Sale, mã giảm giá và quản lý khiếu nại đơn hàng |
| 16 | `/chat_rooms/{roomId}` + `/messages/{messageId}` | Phòng chat realtime giữa Người mua và Tiểu thương |

Cùng **4 bảng SQLite cục bộ** (`core/offline/`): `cart_local`, `sync_queue`, `cached_orders`, `cached_catalog`.

### 2.2 Row-Level Security Policies (`firestore.rules`)
Tệp `firestore.rules` (450 dòng) sử dụng các hàm kiểm tra bảo mật: `isSignedIn()`, `isOwner(uid)`, `isApproved()`, `isAdmin()`, `isSeller()`, `isShipper()`, `hasOnlyAllowedKeys()`, `changedKeysOnly()`:

- **`users/{uid}`:** Người dùng tự tạo tài khoản hợp lệ nhưng **không được tự sửa trường `role` hoặc nâng trạng thái `status`** thành `approved` nếu không phải `isAdmin()`.
- **`orders/{orderId}`:** Người mua chỉ tạo/đọc đơn của chính mình; Tiểu thương cập nhật đơn có `sellerIds`/`ma_gian_hang` thuộc quầy của mình; Shipper chỉ nhận đơn chưa có người nhận hoặc cập nhật đơn có `shipperId == request.auth.uid`; Quản lý chợ (`isAdmin()`) có toàn quyền giám sát.
- **`cod_settlements`, `tax_receipts`, `market_ledger`:** Chỉ `isShipper()` đã duyệt hoặc `isAdmin()` được phép tạo đối soát COD; riêng `tax_receipts` và `market_ledger` chỉ `isAdmin()` được ghi/sửa.
- **Default Deny Rule:** `match /{document=**} { allow read, write: if false; }` khóa tuyệt đối mọi collection không khai báo.

---

## 3. CORE FEATURE IMPLEMENTATION PROGRESS

- **Tag tiến độ:** `v1.0.0` • Phân tích tĩnh `flutter analyze`: **0 issues** • Tổng kiểm thử: **178 tests passed** • Bộ cài đặt ký số: `DNGO-v1.0.0-signed.apk` (`170.49 MB`) & `DNGO-v1.0.0-signed.aab` (`122.91 MB`).
- **Phân hệ hoàn thiện trên cả Light & Dark Mode:**
  - **Người mua (`nguoimua`):** Trang chủ Chợ + Flash Sale + Mâm cơm 1 chạm + Trợ lý Bếp AI Streaming/RAG (`03_buyer_home_light.png`, `05_buyer_home_dark.png`), Quét AI On-Device ML Kit (`04_buyer_ai_scanner_light.png`), Giỏ hàng Offline-First (`06_buyer_cart_dark.png`).
  - **Tiểu thương (`nguoiban`):** Quản lý Đơn hàng đa tab (`07_seller_orders_light.png`), Dashboard KPI & Doanh thu, Quản lý Kho nguyên liệu.
  - **Shipper (`shipper`):** Nhận đơn theo chợ, Checklist lấy hàng đa sạp, Ví & Đối soát COD (`08_shipper_home_light.png`).
  - **Quản lý chợ (`quan_ly_cho`):** Trung tâm Điều hành Chợ (`10_admin_home_dark.png`), Thu thuế gian hàng & Xuất CSV (`09_admin_tax_light.png`), Sơ đồ chợ tương tác & Duyệt đối tác.
