# Tóm Tắt Nhanh Đồ Án DNGO — Cẩm Nang Ôn Tập & Bảo Vệ (VKU-MOB2026)

> Tài liệu tóm gọn toàn bộ công nghệ, cách vận hành **AI – Online – Offline**, số liệu thực tế và kịch bản demo 4 vai trò để bạn đọc lướt trong 5 phút trước khi lên bảo vệ đồ án.

---

## 1. Thông Tin Chung & Liên Kết Chính Thức
- **Tên đề tài:** **DNGO** — Ứng dụng Đi chợ Online Đa nền tảng kết nối Chợ truyền thống
- **Học phần:** Phát triển Ứng dụng Di động Đa nền tảng (`VKU-MOB2026`)
- **Giảng viên hướng dẫn:** TS. Nguyễn Thành Tuấn (`Dr. Nguyen Thanh Tuan`)
- **Nhóm thực hiện (25% / thành viên):**
  1. Trần Khim Bá Triều — `23IT287`
  2. Nguyễn Thành Sinh — `23IT.B188`
  3. Trần Văn Định — `23IT.B042`
  4. Nguyễn Thanh Long — `23IT.B120`
- **GitHub Repository (`main`):** https://github.com/ThanhSinh-910/CKdanentang
- **Bản phát hành ký số (`v1.0.0`):** https://github.com/ThanhSinh-910/CKdanentang/releases/tag/v1.0.0

### Câu Mở Đầu 30 Giây Trước Hội Đồng
> *"Đồ án **DNGO** giống như **Grab dành riêng cho chợ truyền thống**, gom cả **4 vai trò** (**Người mua, Tiểu thương, Shipper, Quản lý chợ**) trong một ứng dụng **Flutter** đồng bộ giao diện **Figma `week-7`** hỗ trợ Light & Dark Mode. Điểm nổi bật gồm **Clean Architecture 3 tầng**, **AI kép** (On-Device ML Kit `~1.9 ms` + Bếp AI Gemini Streaming RAG đa lượt), cơ chế **Offline-First SQLite** tự đồng bộ khi mất sóng và bảo mật **Cloud Firestore RBAC** kèm **CI/CD ký số APK/AAB**."*

---

## 2. Frontend (Phần Giao Diện Người Dùng)
- **Công nghệ:** **Flutter** & **Dart** (1 bộ code chạy Android, iOS, Web).
- **Thiết kế:** Đồng bộ hệ thống thiết kế **Figma `week-7` (`node-id=51-8924`)** với bộ màu `DNGO Emerald` (`DngoThemeX`), đổi **Light Mode / Dark Mode** tức thì.
- **Kiến trúc Clean Architecture 3 tầng + BLoC/Cubit + GetIt:**
  - `presentation/` (UI + `Cubit`): vẽ màn hình và cập nhật trạng thái khi bấm nút; không đụng trực tiếp Firebase/SQLite.
  - `domain/` (Entities, UseCases, Repository interfaces): thuần Dart, không import Flutter/Firebase/SQLite (được kiểm tra tự động bằng `test/architecture/clean_architecture_test.dart`).
  - `data/` (Repositories & DataSources): lấy dữ liệu từ Firebase, SQLite, ML Kit, Gemini hoặc OSRM; tất cả nối qua **GetIt** (`lib/core/dependency/injection.dart`).
- **4 Vai Trò Trong Ứng Dụng:**
  1. **Người mua (`nguoimua`):** Chọn chợ, Bếp AI, Quét AI, Giỏ hàng Offline, Thanh toán COD/VietQR/VNPay, Bản đồ CartoDB + OSRM (dự phòng Haversine), Sổ địa chỉ, Chat realtime, Đánh giá sao.
  2. **Tiểu thương (`nguoiban`):** Dashboard KPI doanh thu ngày, cảnh báo tồn kho thấp (`< 10`), CRUD nguyên liệu, xác nhận/từ chối đơn.
  3. **Shipper (`shipper`):** Bật/tắt trực tuyến, lọc đơn theo chợ, checklist lấy hàng từng sạp (`pickedUpStalls`), đối soát ví COD (`cod_settlements`).
  4. **Quản lý chợ (`admin`):** Khung **4 tab** (`Tổng quan | Sơ đồ | Duyệt hồ sơ | Sổ chợ`): duyệt đối tác, sơ đồ lưới sạp chợ, thu thuế tháng (`tax_receipts`), sổ thu chi (`market_ledger`) và xuất **CSV UTF-8 BOM** mở chuẩn Excel tiếng Việt.

---

## 3. Backend (Máy Chủ & Lưu Trữ Trên Mây)
Không phải tự thuê VPS riêng — toàn bộ Backend dùng **Firebase**:
- **Firebase Authentication:** Đăng nhập, đăng ký, quên mật khẩu cho 4 vai trò.
- **Cloud Firestore (`dngo-market-app`):** Lưu 16 collections/subcollections (`users`, `markets`, `stalls`, `categories`, `ingredients`, `dishes`, `carts/{uid}/items`, `orders`, `cod_settlements`, `tax_receipts`, `market_ledger`, `reviews`, `deals`, `vouchers`, `disputes`, `chat_rooms`, `chat_sessions`). Khi Người mua đặt đơn → Tiểu thương, Shipper và Admin thấy theo thời gian thực.
- **Bảo mật `firestore.rules`:** Đóng vai trò "bảo vệ gác cổng" ở server — cấm người dùng tự sửa `role` hay tự duyệt `status = 'approved'`, kiểm soát từng bước đổi trạng thái đơn qua `changedKeysOnly()` và khóa biên mặc định (`Default Deny`).

---

## 4. Dùng AI Gì? (Hệ Thống AI Kép)

| Nhánh AI | Công nghệ | Dùng để làm gì? | Điểm mạnh |
| --- | --- | --- | --- |
| **1. Quét AI On-Device** | **Google ML Kit** (`image_labeling` + `text_recognition`) + `IngredientSemanticMatcher` | Chụp ảnh thực phẩm hoặc chụp/dán danh sách đi chợ → dịch Anh–Việt, bóc số lượng (`500g`, `2 bó`, `1kg`) → khớp sạp chợ để thêm giỏ | Chạy trực tiếp trên chip điện thoại, **tốc độ `~1.9 ms`**, **0đ API**, **tắt mạng vẫn chạy** |
| **2. Trợ lý Bếp AI** | **Gemini 2.5 Flash Streaming + Catalog RAG** + **12 thực đơn nội bộ (`ChatAIService`)** | Hỏi gợi ý bữa ăn theo ngân sách, calo, tủ lạnh có sẵn, hỏi cách nấu chi tiết nhiều lượt & bấm **Thêm tất cả vào giỏ** | **RAG** bơm danh mục/giá thật từ Firestore vào prompt để AI không bịa; nếu mất mạng/thiếu key tự fallback sang bộ 12 món nội bộ |

---

## 5. Online & Offline Hoạt Động Như Thế Nào?

### Khi Có Mạng (Online — Cloud-First + Write-Through Cache)
- Đọc/ghi trực tiếp lên **Cloud Firestore** để 4 vai trò đồng bộ tức thì.
- Đồng thời âm thầm sao chép bản mới nhất (giỏ hàng, danh mục, đơn hàng) xuống cơ sở dữ liệu **SQLite** ngay trong máy (hoặc `SharedPreferences` trên Web) để sẵn sàng nếu lát nữa mất mạng.

### Khi Mất Mạng (Offline — `lib/core/offline/`)
1. **Phát hiện & Cảnh báo:** `ConnectivityService` (`connectivity_plus`) báo mất mạng → UI hiện thanh **`OfflineStatusBanner`**.
2. **Đọc từ máy:** Vẫn xem lại danh mục, sạp hàng, đơn hàng, giỏ hàng đã cache trong **SQLite**.
3. **Ghi vào "sổ chờ" (`sync_queue`):** Vẫn bấm thêm/sửa/xóa giỏ hàng (`cart_local`), hủy đơn (`order_cancel`), đánh giá (`review`), nhắn tin (`chat_message`) bình thường; mọi thao tác được ghi vào bảng `sync_queue` kèm dấu thời gian `clientUpdatedAt`. Quét AI & Bếp AI vẫn dùng bình thường.
4. **Tự đồng bộ & Xử lý xung đột khi có mạng lại:**
   - `SyncManager` tự kích hoạt chạy nền theo thứ tự **FIFO** (tối đa **`maxRetries = 3`** lần).
   - `ConflictResolver` áp dụng luật **Last-Write-Wins (LWW)**: so sánh `clientUpdatedAt` với `serverUpdatedAt` — **bên nào sửa sau cùng thì giữ bản đó** để điện thoại và Web luôn khớp dữ liệu.

---

## 6. Bộ Số Liệu Thực Tế Cần Nhớ Khi Bảo Vệ

| Hạng mục kiểm chứng | Kết quả thực tế |
| --- | --- |
| `flutter analyze` | **`0` issues** |
| `flutter test --no-pub --coverage` | **`178 / 178` tests passed** (`0` fail, `0` skip) |
| Benchmark AI On-Device (`28` ca) | **`100.00%` (`28/28`)** • Avg **`1.902 ms`** • P95 **`9.440 ms`** |
| Độ phủ **Domain (`all_domain`)** | **`95.18%`** (`434 / 456` dòng, 32 tệp) |
| Độ phủ **AI Scanner (`ai_scanner`)** | **`80.53%`** (`546 / 678` dòng, 10 tệp) |
| Độ phủ các phân hệ khác | Admin Tax **`67.29%`** • Offline **`67.12%`** • Shipper **`62.83%`** • Toàn repo **`28.67%`** (330 tệp) |
| Bản phát hành ký số (`v1.0.0+1`) | APK **`170.49 MB`** (`apksigner` v2 Verified) • AAB **`122.91 MB`** (`jarsigner` Verified) |
| Hồ sơ báo cáo (`deliverables/`) | 4 PDF (M1: 4p, M2: 3p, M3: 2p, **M4: 27 trang**) + **Slide 12 trang PDF** |

---

## 7. 7 Câu Hỏi Phản Biện Thường Gặp (Trả Lời Ngắn Gọn)
1. **Vì sao dùng cả Gemini lẫn ML Kit?** → Hỏi công thức cần AI ngôn ngữ (**Gemini + RAG**); chụp ảnh/quét giấy đi chợ cần nhanh (`1.9 ms`), `0đ` API và chạy khi mất mạng (**ML Kit On-Device**).
2. **Client tự sửa request thành `role: admin` thì sao?** → `firestore.rules` chặn ngay trên server, cấm tự sửa `role` hoặc `status = approved` nếu không phải Admin thật.
3. **Sửa giỏ khi offline trên điện thoại, đồng thời sửa trên Web thì sao?** → `ConflictResolver` dùng **Last-Write-Wins (LWW)** dựa vào `updatedAt` để giữ bản sửa mới nhất.
4. **Vì sao Domain phủ `95.18%` mà tổng dự án chỉ `28.67%`?** → Nhóm tập trung kiểm thử sâu tầng nghiệp vụ thuần Dart, AI và Offline Sync; phần còn lại của 330 tệp là màn hình UI phụ thuộc Firebase/Map/Camera runtime.
5. **Chạy test SQLite trên Windows/CI thế nào?** → Dùng `sqflite_common_ffi` (`sqfliteFfiInit()`) giả lập SQLite thật trong bộ nhớ với tốc độ mili-giây.
6. **Vì sao xuất CSV thuế chợ mở bằng Excel không lỗi tiếng Việt?** → Chèn sẵn **UTF-8 BOM (`\uFEFF`)** ở đầu file CSV.
7. **Không có Gemini API Key hay mất Internet thì Bếp AI có lỗi không?** → Không, hệ thống tự chuyển sang `ChatAIService` nội bộ (12 thực đơn Việt + danh mục chợ) và chạy bình thường.

---

## 8. Kịch Bản Demo Nhanh 3 Phút (4 Tài Khoản Mật Khẩu Chung `Dngo@123456`)
1. **`nguoimua` (Người mua):** Đổi Sáng/Tối ở Login → Đổi chợ → Mở **Bếp AI** hỏi món → bấm **Cách nấu chi tiết** → bấm **Thêm tất cả vào giỏ** → thử **Quét AI** (chỉ badge `ms • On-Device`) → vào Giỏ hàng & đặt đơn.
2. **`nguoiban` (Tiểu thương):** Xem KPI Doanh thu hôm nay, cảnh báo tồn kho → Xác nhận đơn hàng.
3. **`shipper` (Shipper):** Bật Trực tuyến → Nhận đơn theo chợ → Tick checklist từng sạp → Xem Ví COD.
4. **`admin` (Quản lý chợ):** Lướt **4 tab** (`Tổng quan | Sơ đồ | Duyệt hồ sơ | Sổ chợ`: Thu thuế & Xuất CSV).
