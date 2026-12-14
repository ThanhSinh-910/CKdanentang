# Milestone Report 3: AI Integration, Offline Engine & Automated Testing

- **Course:** Cross-Platform Mobile App Development (`VKU-MOB2026`)
- **Project Name:** **DNGO — Nền tảng Đi Chợ Online Kết Nối Chợ Truyền Thống**
- **Milestone:** Report 3 — AI Capabilities, Offline-First Sync & Quality Profiling (`Deadline: Week 11`, Weight: `15%`)
- **Verified Metrics Source:** `deliverables/metrics_snapshot.json` & `deliverables/builds/CHECKSUMS.txt`
- **Giảng viên hướng dẫn:** TS. Nguyễn Thành Tuấn (Dr. Nguyen Thanh Tuan)
- **Team Members & Contribution Matrix:**

| STT | Họ và Tên | MSSV | Vai trò phụ trách | Tỷ lệ đóng góp |
| --- | --- | --- | --- | --- |
| 1 | Trần Khim Bá Triều | `23IT287` | Trưởng nhóm, Clean Architecture, Bếp AI Streaming RAG & On-Device ML Kit, CI/CD | `25%` |
| 2 | Nguyễn Thành Sinh | `23IT.B188` | Cơ sở dữ liệu Cloud Firestore, Bảo mật `firestore.rules`, Động cơ Offline-First SQLite & Đồng bộ | `25%` |
| 3 | Trần Văn Định | `23IT.B042` | Hệ thống UI/UX Figma `week-7` Light/Dark Mode, Phân hệ Người mua & Tiểu thương, Bản đồ OSRM | `25%` |
| 4 | Nguyễn Thanh Long | `23IT.B120` | Phân hệ Shipper COD & Quản lý chợ (Thuế/Sổ thu chi CSV), Kiểm thử tự động & Đóng gói phát hành | `25%` |

---

## 1. ARTIFICIAL INTELLIGENCE CAPABILITIES & BENCHMARKS

### 1.1 Dual-Track AI Architecture
1. **On-Device Vision & OCR (`google_mlkit_image_labeling` + `google_mlkit_text_recognition`):**
   - Hoạt động 100% cục bộ trên thiết bị, không cần API key hay Internet.
   - Kết hợp `IngredientSemanticMatcher` để ánh xạ nhãn tiếng Anh (`Chicken breast`, `Pork belly`, `Tomato`, `Shrimp`...) hoặc văn bản OCR ghi chú tiếng Việt (ví dụ: `"500g thịt ba chỉ bò, 2 bó rau muống, 1kg tôm sú"`) thành từ khóa nguyên liệu chuẩn kèm bóc tách định lượng/đơn vị và đối chiếu với danh mục hàng đang bán trên chợ (hoặc SQLite offline cache).
   - Tích hợp `Stopwatch` đo thời gian suy luận thực tế (`inferenceLatencyMs` trong `AiScanResultEntity`) và hiển thị trực tiếp badge **`<ms> ms • On-Device`** trên `AiScannerScreen`.
2. **Cloud Streaming LLM + Catalog RAG (`firebase_ai` / Gemini 2.5 Flash):**
   - Trợ lý Bếp AI trên trang chủ Người mua sử dụng `generateContentStream` hiển thị phản hồi theo từng từ (Streaming token-by-token), truy xuất ngữ cảnh nguyên liệu thật của sạp hàng (RAG) để đề xuất mâm cơm kèm nút **Thêm nguyên liệu vào giỏ**; tự động chuyển về bộ tri thức dự phòng nội bộ khi mất mạng.

### 1.2 Measured Benchmark Results (`ai_benchmark_test.dart`)
Chạy trực tiếp trên bộ kiểm thử `test/feature/buyer/ai_scanner/ai_benchmark_test.dart` (28 ca kiểm thử thực phẩm song ngữ Việt–Anh và bóc tách OCR đơn vị):

- **Total Benchmark Cases:** `28 / 28` passed
- **Semantic & OCR Accuracy:** **`100.00%`** (`correct=28`)
- **Average Pipeline Latency:** **`1.902 ms`**
- **P95 Latency:** **`9.440 ms`**
- **Analyzer Diagnostics:** **`0` issues** (`flutter analyze --no-pub`)
- **API Cost for On-Device Track:** **$0 / request** (zero cloud inference cost)

---

## 2. OFFLINE-FIRST SYNCHRONIZATION ENGINE

Hệ thống lưu trữ cục bộ (`lib/core/offline/`) xây dựng trên `sqflite` (`sqflite_common_ffi` trong môi trường kiểm thử Desktop/CI) với 4 bảng lõi:
- `cart_local`: lưu trạng thái giỏ hàng theo thời gian thực khi mất mạng.
- `sync_queue`: hàng đợi bất đồng bộ cho các thao tác (`add_to_cart`, `update_qty`, `remove_item`, `cancel_order`, `send_chat`).
- `cached_orders` & `cached_catalog`: lưu đơn hàng và danh mục nguyên liệu/chợ để duyệt mượt ngay khi không có Internet.

### Conflict Resolution & Reliability Strategy
- Khi thiết bị mất kết nối, `ConnectivityService` phát tín hiệu hiển thị thanh `OfflineStatusBanner` đồng thời ghi thao tác vào `sync_queue` với `updatedAt` (timestamp cục bộ) và bộ đếm `retryCount`.
- Khi mạng khôi phục, `SyncManager` tự động kích hoạt xả hàng đợi theo FIFO với giới hạn tối đa **3 lần retry**.
- Xung đột dữ liệu giữa client và server được `ConflictResolver` phân giải theo chiến lược **`Last-Write-Wins (LWW)`** dựa trên dấu thời gian chuẩn hóa.

---

## 3. AUTOMATED TEST SUITE & PERFORMANCE PROFILING

### 3.1 Automated Test Results & Exact LCOV Coverage Breakdown
Sau khi hoàn tất mã nguồn, lệnh `flutter test --no-pub --coverage` đạt **178 / 178 tests passed** (0 thất bại, 0 bị bỏ qua), sinh tệp `coverage/lcov.info` với số liệu đo đạc thực tế như sau:

| Scope / Module | Lines Covered / Total | Line Coverage (%) | Số tệp |
| --- | --- | --- | --- |
| **AI Scanner (`ai_scanner`)** | `546 / 678` | **`80.53%`** | 10 files |
| **All Domain Layers (`all_domain`)** | `434 / 456` | **`95.18%`** | 32 files |
| **Admin Tax & Ledger (`admin_tax_ledger`)** | `543 / 807` | **`67.29%`** | 12 files |
| **Offline Sync Core (`core_offline`)** | `298 / 444` | **`67.12%`** | 6 files |
| **Shipper Module (`shipper`)** | `845 / 1345` | **`62.83%`** | 8 files |
| **Realtime Chat (`chat`)** | `164 / 470` | **`34.89%`** | 7 files |
| **Toàn bộ mã nguồn (`overall` — gồm cả UI screens)** | `8767 / 30581` | **`28.67%`** | 330 files |

### 3.2 Production Release Artifacts & Verification
- **Signed APK:** `deliverables/builds/DNGO-v1.0.0-signed.apk` — `178,773,509 bytes` (**`170.49 MB`**), `apksigner` Verified (v2 scheme), SHA-256: `681268735A30AA1B47BD884B7AF09BFF4FB257A053A225541C74E2115E0DBDBF`.
- **Signed App Bundle (AAB):** `deliverables/builds/DNGO-v1.0.0-signed.aab` — `128,883,851 bytes` (**`122.91 MB`**), `jarsigner` Verified, SHA-256: `71AB3C05782144CAF4C2745640256F014E2536546AB89A7760BB648B821ED31B`.
