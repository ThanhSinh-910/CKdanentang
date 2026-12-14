# Kịch bản Video Demo HD (3–5 Phút) — Ứng dụng DNGO (VKU-MOB2026)

- **Thiết bị quay đề xuất:** Điện thoại Android thật (bật USB Debugging) hoặc Android Emulator (`Medium_Phone_API_36`) chạy bản cài đặt Production-Signed [DNGO-v1.0.0-signed.apk](../builds/DNGO-v1.0.0-signed.apk).
- **Thời lượng mục tiêu:** 03:45 (nằm trong chuẩn 3–5 phút của hồ sơ bảo vệ VKU-MOB2026).
- **Tài khoản demo cả 4 vai trò:**
  - Người mua: `nguoimua` / `Dngo@123456`
  - Tiểu thương: `nguoiban` / `Dngo@123456`
  - Shipper: `shipper` / `Dngo@123456`
  - Quản lý chợ: `admin` / `Dngo@123456`

---

## Phân đoạn chi tiết (Timestamped Script)

### 00:00 – 00:35 | Mở đầu, Hệ sinh thái 4 vai trò & Đăng nhập + Dark Mode
1. Mở app **DNGO** từ màn hình chính Android, giới thiệu màn hình Đăng nhập theo bộ nhận diện Figma DNGO Emerald (`#047857`, `#063426`).
2. Chạm nút **Đổi giao diện Sáng / Tối** góc trên bên phải để chứng minh hỗ trợ tức thì **Material 3 Light & Dark Mode** (chuyển qua Dark Mode rồi quay lại Light Mode).
3. Đăng nhập tài khoản **Người mua** (`nguoimua` / `Dngo@123456`) → điều hướng tự động vào màn hình chính Buyer.

### 00:35 – 01:25 | Trải nghiệm Người mua, Trợ lý Bếp AI (Streaming LLM) & Bản đồ OSRM
1. Giới thiệu giao diện **Chợ Hàn / Chợ Bến Thành**, chọn địa chỉ từ Sổ địa chỉ hoặc ghim vị trí trên bản đồ tương tác (`CartoDB Voyager` + định tuyến OSRM tính khoảng cách km & phí ship minh bạch).
2. Nhập câu hỏi vào **Trợ lý Bếp AI** (*"Gợi ý mâm cơm gia đình 4 người tầm 150.000đ"*), nhấn gửi → quay cận cảnh câu trả lời **Streaming từng từ theo thời gian thực** (`generateContentStream`) kèm **RAG gợi ý nguyên liệu** có bán trực tiếp tại các sạp trong chợ.
3. Thử thao tác **Mâm cơm 1 chạm** / **Flash Sale cuối chợ** → bấm thêm vào Giỏ hàng.

### 01:25 – 02:10 | On-Device AI (Google ML Kit Image Labeling & OCR Offline)
1. Nhấn **Quét AI** trên Header → chuyển sang màn hình **Quét AI On-Device (Google ML Kit)**.
2. **Nhận diện ảnh:** Chụp hoặc chọn mẫu thực phẩm (vd: Cà chua / Thịt bò) → chỉ rõ huy hiệu độ trễ thực tế (**`ms • On-Device`**), nhãn tiếng Anh + tiếng Việt do `IngredientSemanticMatcher` suy luận offline ngay trên thiết bị, bấm **Thêm giỏ**.
3. **Quét danh sách đi chợ OCR:** Chuyển tab **Quét danh sách OCR**, nhập hoặc chụp ghi chú *"500g thịt ba chỉ bò, 2 bó rau muống, 1kg tôm sú"* → nhấn **Phân tích & Tìm nguyên liệu** → bóc tách đúng số lượng, đơn vị (`g`, `bó`, `kg`) và khớp ngay mặt hàng trong chợ.

### 02:10 – 02:50 | Offline-First Sync & Đặt hàng Thanh toán
1. Bật **Chế độ máy bay (Airplane Mode)** trên điện thoại → thanh **`OfflineStatusBanner`** lập tức xuất hiện ở đầu màn hình.
2. Thêm / cập nhật số lượng món trong **Giỏ hàng** khi đang ngoại tuyến → chứng minh dữ liệu lưu an toàn vào SQLite (`cart_local` + `sync_queue`).
3. Tắt chế độ máy bay → `SyncManager` tự động đồng bộ hàng đợi lên Cloud Firestore và áp dụng `ConflictResolver (Last-Write-Wins)`.
4. Mở **Thanh toán**, chọn phương thức **COD** hoặc **VietQR**, xác nhận đặt đơn `#DN...` và mở **Hành trình đơn hàng (`OrderTimelineWidget`)**.

### 02:50 – 03:45 | Chuỗi vận hành 3 vai trò còn lại (Tiểu thương → Shipper → Quản lý chợ)
1. **Tiểu thương (`nguoiban`):** Đăng nhập → xem KPI doanh thu hôm nay, cảnh báo tồn kho sắp hết (`< 10`), vào **Đơn hàng** xác nhận đơn vừa đặt.
2. **Shipper (`shipper`):** Đăng nhập → bật trạng thái **Trực tuyến**, lọc theo chợ, nhấn **Nhận đơn giao**, tick checklist lấy hàng từng sạp, mở chỉ đường GPS và xác nhận **Hoàn tất giao hàng + Đối soát COD**.
3. **Quản lý chợ (`admin`):** Đăng nhập → giới thiệu **Trung tâm Điều hành Chợ**: bật tắt Dark Mode trên Admin, mở **Duyệt đối tác**, **Sơ đồ chợ** và **Thu thuế gian hàng & Xuất CSV UTF-8 BOM**. Kết thúc demo.
