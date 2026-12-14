# Báo cáo Mốc 1 (M1): Đề xuất Dự án, Yêu cầu Nghiệp vụ & Prototype — DNGO

## 1. Giới thiệu & Đề xuất dự án (Project Proposal)
- **Tên dự án:** DNGO — Nền tảng Đi Chợ Online Kết Nối Chợ Truyền Thống.
- **Công nghệ cốt lõi:** Flutter (Dart), BLoC/Cubit, Clean Architecture, GetIt, Firebase Auth, Cloud Firestore, SQLite (`sqflite`), Google ML Kit (On-Device AI), Gemini AI.
- **Mục tiêu:**
  1. Giúp người nội trợ đặt mua thực phẩm tươi sống từ các sạp chợ truyền thống gần nhà chỉ trong vài bước, có trợ lý gợi ý thực đơn và công cụ quét ảnh/danh sách nguyên liệu ngay cả khi không có mạng.
  2. Hỗ trợ tiểu thương số hóa quầy sạp, theo dõi tồn kho, xác nhận đơn và doanh thu theo thời gian thực.
  3. Kết nối đội ngũ Shipper nhận đơn đa sạp theo chợ, cập nhật lộ trình giao hàng và đối soát tiền thu hộ (COD) minh bạch.
  4. Giúp Ban Quản lý chợ theo dõi sơ đồ sạp hàng (`flutter_map`), xét duyệt đối tác, thu thuế tiểu thương và quản lý sổ thu chi công khai.

---

## 2. Phân tích yêu cầu nghiệp vụ (Business Requirements)

### 2.1 Yêu cầu chức năng (Functional Requirements)

| Mã | Tên chức năng | Vai trò | Trạng thái |
| --- | --- | --- | --- |
| **FR-01** | Đăng ký, đăng nhập & tự động phân luồng theo 4 vai trò (`nguoi_mua`, `nguoi_ban`, `nguoi_giao_hang`/`shipper`, `quan_ly_cho`) | Tất cả | Hoàn thiện (Firebase Auth + RBAC + Local Session) |
| **FR-02** | Chọn Khu vực / Chợ & xem danh sách Sạp hàng, Danh mục, Nguyên liệu | Người mua | Hoàn thiện (Firestore + SQLite Cache) |
| **FR-03** | Trợ lý AI nấu ăn gợi ý món ăn & nguyên liệu theo bối cảnh | Người mua | Hoàn thiện (Gemini 2.5 Flash + Local Fallback) |
| **FR-04** | **Quét AI On-Device (ML Kit Image Labeling & OCR danh sách đi chợ)** | Người mua | Hoàn thiện (`google_mlkit_*` + Semantic Matcher) |
| **FR-05** | Tìm kiếm nguyên liệu / món ăn & lưu lịch sử tìm kiếm | Người mua | Hoàn thiện |
| **FR-06** | Giỏ hàng thông minh hỗ trợ thao tác Offline & tự đồng bộ khi có mạng | Người mua | Hoàn thiện (`cart_local` + `sync_queue` + `SyncManager`) |
| **FR-07** | Thanh toán đơn hàng (COD / VNPay), theo dõi trạng thái & hủy đơn offline | Người mua | Hoàn thiện |
| **FR-08** | Đánh giá gian hàng & Chat realtime giữa Người mua và Sạp hàng | Người mua / Bán | Hoàn thiện (Firestore `reviews`, `chat_rooms`) |
| **FR-09** | Dashboard tiểu thương: KPI doanh thu, đơn mới, cảnh báo sắp hết hàng | Người bán | Hoàn thiện |
| **FR-10** | Quản lý nguyên liệu & đơn hàng của gian hàng (CRUD) | Người bán | Hoàn thiện |
| **FR-11** | Bản đồ sơ đồ chợ (`flutter_map`) & cập nhật thông tin sạp hàng | Quản lý chợ | Hoàn thiện |
| **FR-12** | Quản lý danh sách tiểu thương, xét duyệt đối tác & thông tin chợ | Quản lý chợ | Hoàn thiện |
| **FR-13** | Nhận đơn theo chợ, gom hàng đa sạp, cập nhật tọa độ giao hàng & đối soát ví COD | Shipper | Hoàn thiện (`ShipperMainScreen` + `cod_settlements`) |
| **FR-14** | Thu thuế gian hàng theo kỳ, lưu biên lai, xuất CSV & quản lý Sổ Thu Chi chợ | Quản lý chợ | Hoàn thiện (`AdminTaxScreen` + `tax_receipts` + `market_ledger`) |

### 2.2 Yêu cầu phi chức năng (Non-Functional Requirements)
- **NFR-01 (Kiến trúc):** Tuân thủ nghiêm ngặt Clean Architecture — tầng `domain` thuần Dart không phụ thuộc Flutter/Firebase/SQLite; tầng `presentation` không gọi trực tiếp Firestore/Auth mà đi qua Cubit & UseCase.
- **NFR-02 (Hiệu năng Offline-First):** Dữ liệu danh mục, nguyên liệu, chi tiết đơn hàng, giỏ hàng và hàng đợi chat/hủy đơn hoạt động trơn tru khi mất mạng; tự động đồng bộ tối đa 3 lần retry với chiến lược `Last-Write-Wins` khi có mạng trở lại.
- **NFR-03 (Bảo mật):** Triển khai `firestore.rules` theo vai trò RBAC (`isOwner`, `isSeller`, `isAdmin`), ngăn người dùng tự nâng quyền `role`, không lưu API key bí mật trong mã nguồn Flutter client.
- **NFR-04 (Đa nền tảng & Responsive):** Vận hành ổn định trên Mobile (Android/iOS) và Web Desktop (khung responsive max-width `520px` khi màn hình `> 640px`).
- **NFR-05 (Chất lượng mã nguồn):** `flutter analyze` đạt 0 errors/warnings; 100% test Unit, Widget và Integration pass.

---

## 3. Luồng người dùng chính (User Flows)

```mermaid
flowchart TD
    Start["Mở App DNGO (SplashScreen)"] --> CheckSession{"Kiểm tra phiên đăng nhập"}
    CheckSession -- "Chưa đăng nhập" --> Login["Đăng nhập / Đăng ký (Firebase Auth)"]
    CheckSession -- "Đã đăng nhập" --> RoleCheck{"Phân quyền vai trò"}
    Login --> RoleCheck

    RoleCheck -- "nguoi_mua" --> BuyerMain["MainScreen (5 Tab)"]
    RoleCheck -- "nguoi_ban" --> SellerMain["SellerMainScreen (Dashboard / Hàng / Đơn)"]
    RoleCheck -- "nguoi_giao_hang" --> ShipperMain["ShipperMainScreen (Nhận đơn / Đang giao / Ví COD)"]
    RoleCheck -- "quan_ly_cho" --> AdminMain["AdminHomeScreen (Sơ đồ chợ / Thuế / Đối tác)"]

    BuyerMain --> AIHome["Trang chủ Trợ lý AI"]
    BuyerMain --> IngredientTab["Kho Nguyên liệu & Gian hàng"]
    AIHome --> AIScanner["Quét AI On-Device (ML Kit Image / OCR)"]
    IngredientTab --> AIScanner
    AIScanner --> MatchCatalog["Khớp nguyên liệu (Online / SQLite Offline)"]
    MatchCatalog --> Cart["Giỏ hàng (SyncQueue + ConflictResolver)"]
    Cart --> Checkout["Thanh toán -> Đơn hàng -> Đánh giá / Chat"]
```

---

## 4. Thiết kế Cơ sở dữ liệu Cloud Firestore (ERD)

```mermaid
erDiagram
    USERS ||--o{ STALLS : owns
    USERS ||--o{ ORDERS : places
    USERS ||--o{ REVIEWS : writes
    MARKETS ||--o{ STALLS : contains
    CATEGORIES ||--o{ INGREDIENTS : classifies
    STALLS ||--o{ INGREDIENTS : sells
    USERS ||--o{ CART_ITEMS : holds
    ORDERS ||--o{ REVIEWS : receives
    CHAT_ROOMS ||--o{ MESSAGES : contains

    USERS {
        string uid PK
        string username
        string fullName
        string role
        string phone
        string address
    }
    STALLS {
        string stallId PK
        string ownerId FK
        string marketId FK
        string name
        string position
    }
    INGREDIENTS {
        string id PK
        string name
        string categoryId FK
        string sellerId FK
        number finalPrice
        number stock
    }
    ORDERS {
        string orderId PK
        string buyerId FK
        array sellerIds
        number totalAmount
        string status
    }
```

---

## 5. Thiết kế UI/UX & Interactive Prototype
- **Figma Design Chính thức (540 frames, 4 vai trò + Android/Dark Mode):** [DNGO Week-7 Figma](https://www.figma.com/design/zPZxAIZr4lOW5qGup9dEiY/week-7?node-id=51-8924)
- **Interactive HTML Prototype (mở trực tiếp trên trình duyệt):** [`docs/prototype/index.html`](prototype/index.html)
- **Báo cáo M1 bản chuẩn VKU (Markdown + HTML + PDF):** [`deliverables/reports/Capstone-Report-1-Proposal.md`](../deliverables/reports/Capstone-Report-1-Proposal.md)
- Hỗ trợ chuyển nhanh tất cả các màn hình chính, bấm thử tính năng On-Device AI (Image Labeling & OCR) và bật/tắt trạng thái mạng để xem hoạt động của `SyncQueue` ngay trên giao diện mẫu.
