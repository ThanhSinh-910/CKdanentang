# Lộ Trình Nâng Cấp Sản Phẩm DNGO Lên Chuẩn Thương Mại Thực Tế (100%)

> **Đánh giá hiện trạng:** Dự án **DNGO Market** hiện đạt khoảng **80–85%** mức độ hoàn thiện của một sản phẩm đi chợ hộ thương mại thực tế (tương đương ShopeeFood / GrabMart cho chợ truyền thống).
> **Nền tảng đã hoàn thành & kiểm thử xanh:** Đủ 4 vai trò (`Người mua`, `Người bán`, `Shipper`, `Quản lý chợ`), Clean Architecture + BLoC/Cubit, Offline-first SQLite, On-Device ML Kit AI Scanner, bản đồ `flutter_map`, Firestore RBAC (`firestore.rules`), luồng đăng ký/chờ duyệt realtime & tự động cấp gian hàng đối tác trên Cloud Firestore (Spark 0đ), Flash Sale / Combo bữa ăn / Nhận tại chợ, thông báo realtime, `flutter analyze` **0 lỗi**, và **122/122 unit & widget tests passed**.

Tài liệu này tổng hợp toàn bộ **15–20% hạng mục còn lại** để đưa DNGO tiệm cận **100% sản phẩm thật**, sắp xếp theo mức độ ưu tiên, chi phí (`0đ` vs thương mại hóa) và danh sách file cần nâng cấp trong mã nguồn.

---

## Tổng Quan Lộ Trình Theo Giai Đoạn

| Giai đoạn | Mục tiêu cốt lõi | Chi phí | Tác động thực tế |
| :--- | :--- | :--- | :--- |
| **Giai đoạn A** *(Nhóm 1)* | Xóa hoàn toàn phụ thuộc `mock_server.js`, 100% chạy Cloud thật | **0đ** (Firebase Spark + Cloudinary Free) | App chạy độc lập mọi nơi, dữ liệu thật đồng bộ đa thiết bị |
| **Giai đoạn B** *(Nhóm 2 & 3)* | Thanh toán VietQR, Live Map Shipper, Voucher, Chat có ảnh, Sạp ruột | **0đ** (Firestore + VietQR + OpenStreetMap) | Trải nghiệm mua – bán – giao giống app thương mại nhất |
| **Giai đoạn C** *(Nhóm 4)* | Đăng nhập Google 1 chạm, Push ngoài màn hình khóa, UX cao cấp, Deploy Web/APK | **0đ** (Firebase Hosting + FCM) | Sẵn sàng phát link public cho giảng viên & người dùng thật test |
| **Giai đoạn Scale** *(Nhóm 5)* | Webhook ngân hàng tự động, eKYC, Crashlytics/Analytics vận hành | Theo lưu lượng (Blaze / Partner API) | Sẵn sàng mở rộng kinh doanh & đối soát tài chính tự động |

---

## Nhóm 1: Xóa Sạch Phụ Thuộc `mock_server.js` — 100% Cloud Thật *(Ưu tiên số 1 • 0đ)*

Mục tiêu: Tắt hoàn toàn `mock_server.js` local mà **100% tính năng của cả 4 vai trò vẫn hoạt động bình thường trên Cloud**.

- [x] **1.1. Upload ảnh thật lên Cloud (Cloudinary Free Tier — miễn phí 25GB/tháng)**
  - **Hiện trạng:** `NhomNguyenLieuService.uploadImages` trong `lib/core/services/nhom_nguyen_lieu_service.dart` đang gọi `POST /upload/multiple` về server local.
  - **Hướng nâng cấp:** Tích hợp upload trực tiếp lên Cloudinary qua HTTPS (Unsigned Upload Preset — không cần Cloud Functions), trả về link ảnh HTTPS và lưu vào Firestore cho: ảnh sản phẩm tiểu thương, ảnh đại diện user/gian hàng, ảnh đánh giá của người mua và ảnh bằng chứng giao hàng của Shipper.
- [x] **1.2. Chuyển nốt nút "Đánh giá" & "Mua lại" sang Firestore-first**
  - **Hiện trạng:** `lib/feature/buyer/order/presentation/order_detail/screen/order_detail_page.dart` đang gọi trực tiếp `ReviewApiService` (REST) khi gửi đánh giá, và `order_detail_cubit.dart` gọi `CartApiService` khi bấm "Mua lại".
  - **Hướng nâng cấp:** Nối sang `ReviewRepository` (đã có `FirebaseReviewDataSource`) và `AddToCartUseCase` / `CartRepository` để lưu đánh giá và thêm lại giỏ hàng 100% trên Cloud Firestore.
- [x] **1.3. Chuyển các service thống kê, tìm kiếm & hồ sơ sang Firestore-first**
  - **`lib/core/services/revenue_service.dart`:** Tính doanh thu ngày/tuần/tháng của Seller trực tiếp từ collection `orders` trên Firestore theo `sellerIds` / `stallIds`.
  - **`lib/core/services/user_profile_service.dart`:** Đọc và cập nhật thông tin cá nhân (`fullName`, `phone`, `address`, `gender`, `avatarUrl`) trực tiếp trên document `users/{uid}`.
  - **`lib/core/services/search_service.dart`:** Tìm kiếm món ăn, nguyên liệu, gian hàng trực tiếp từ Firestore + lọc phía client mượt mà theo tên/danh mục/giá.
  - **`lib/core/services/market_manager_service.dart`:** Quản lý thông tin chợ, kiot, tiểu thương trực tiếp từ `markets` & `stalls` trên Firestore.
- [x] **1.4. Tiểu thương tự tạo Flash Sale & Combo thật trên Firestore**
  - **Hiện trạng:** Flash Sale / Combo trên Buyer Home hiện lấy từ dữ liệu showcase kết hợp danh mục.
  - **Hướng nâng cấp:** Tạo collection `deals` trên Firestore (`firestore.rules`: cho phép Seller chủ gian hàng tạo/sửa deal của sạp mình). Thêm màn hình/form **"Tạo Flash Sale giờ chót"** trong app Seller (chọn món, % giảm, khung giờ, số lượng giới hạn) → hiển thị realtime có đếm ngược trên trang chủ Người mua.

---

## Nhóm 2: Thanh Toán & Giao Hàng Chuẩn ShopeeFood / GrabMart *(0đ)*

Mục tiêu: Biến khâu thanh toán và theo dõi đơn hàng thành điểm nhấn thực tế nhất khi sử dụng hoặc demo.

- [x] **2.1. Thanh toán VietQR động (chuẩn thói quen tiểu thương & người Việt)**
  - **Hướng nâng cấp:** Trong `lib/feature/buyer/payment/presentation/screen/payment_page.dart` và `payment_cubit.dart`, bổ sung phương thức **Chuyển khoản VietQR**:
    - Sinh mã QR động (qua `img.vietqr.io`) tự điền sẵn số tài khoản nhận, **đúng số tiền tổng đơn** và **nội dung chuyển khoản `DNGO <MaDon>`**.
    - Hỗ trợ nút **"Lưu ảnh QR"** / **"Mở app Ngân hàng"** và nút **"Tôi đã chuyển khoản"** → cập nhật trạng thái đơn + bắn thông báo realtime cho Seller/Admin xác nhận 1 chạm.
- [x] **2.2. Theo dõi Shipper Realtime trên bản đồ (`flutter_map`)**
  - **Hiện trạng:** Dự án đã cài sẵn `flutter_map` và `latlong2` trong `pubspec.yaml`.
  - **Hướng nâng cấp:** Khi Shipper bật nhận đơn / đang giao (`dang_giao_hang`), app Shipper định kỳ cập nhật tọa độ vào `orders/{orderId}.shipperLocation` → màn hình `OrderDetailPage` của Người mua tự động lắng nghe stream Firestore, vẽ tuyến đường **Chợ → Shipper → Điểm giao**, kèm ước tính khoảng cách và thời gian dự kiến (ETA).
- [x] **2.3. Ghim vị trí nhận hàng trên bản đồ & tự tính phí ship theo km**
  - **Hướng nâng cấp:** Ở màn `payment_page.dart` / `edit_profile_page.dart`, cho phép Người mua chạm ghim vị trí nhà trên bản đồ OpenStreetMap (reverse geocoding qua `geocoding_service.dart` / Nominatim miễn phí). Tự động tính khoảng cách Haversine từ Chợ (`C01`, `DN01`, `DN02`) tới nhà khách để ra phí giao minh bạch theo km (vẫn giữ **0đ** khi chọn *Nhận tại chợ*).
- [x] **2.4. Bằng chứng giao hàng (Proof of Delivery) & Xác nhận thu hộ COD**
  - **Hướng nâng cấp:** Trước khi Shipper bấm "Hoàn thành giao hàng", yêu cầu chụp/chọn 1 ảnh bàn giao thực phẩm (upload Cloudinary, lưu `proofImageUrl`) và xác nhận tick *"Đã thu đủ tiền mặt COD"* (nếu đơn COD) để tránh tranh chấp giữa Khách – Tiểu thương – Shipper.

---

## Nhóm 3: Tính Năng Giữ Chân Người Dùng & Vận Hành Sàn Chợ Thật *(0đ)*

Mục tiêu: Đưa vào đúng những nghiệp vụ đặc trưng của chợ tươi sống truyền thống mà người dùng thật cần hàng ngày.

- [x] **3.1. Hệ thống Voucher / Mã giảm giá & Điểm thưởng đi chợ**
  - Tạo collection `vouchers` trên Firestore (Freeship đơn từ 150k, Giảm 15k cho khách mới, Mã giảm riêng của sạp).
  - Thêm ô chọn/nhập mã giảm giá ngay trên `payment_page.dart` để khấu trừ trước khi tạo đơn, đồng thời tích điểm thành viên sau mỗi đơn `da_giao`.
- [x] **3.2. "Sạp ruột" (Yêu thích) & Đặt lại thực đơn cũ trong 1 chạm**
  - Lưu danh sách `favoriteStallIds` trong `users/{uid}` để người nội trợ ghim 2–3 sạp thịt/cá/rau quen ngay đầu trang `HomeScreen`.
  - Thêm dải **"Hay mua gần đây"** giúp mua lại nhanh các nguyên liệu quen thuộc không cần tìm lại từ đầu.
- [x] **3.3. Nâng cấp Chat trực tiếp giữa Khách – Sạp (`ChatHubScreen`)**
  - **Nút "Hỏi sạp" trên trang chi tiết nguyên liệu/gian hàng:** Bấm vào tự mở phòng chat kèm thẻ thông tin món đang hỏi (*"Mớ này sáng nay còn tươi không cô?"*).
  - **Gửi ảnh chụp thực tế hàng trước khi đóng gói** (upload Cloudinary) để tạo niềm tin cho đồ tươi sống.
  - **Bộ câu trả lời nhanh cho Tiểu thương:** (*"Sạp đang cân & làm sạch cho bạn"*, *"Món này vừa hết, bạn đổi sang loại tương đương nhé"*).
- [x] **3.4. Sơ đồ chợ tương tác cho Người mua**
  - Kế thừa dữ liệu `AdminMapScreen` và collection `stalls`, mở bản đồ sạp (Khu Thịt, Khu Hải sản, Khu Rau củ, Khu Gia vị) cho Người mua: chạm vào từng kiot trên sơ đồ để xem đánh giá và vào mua thẳng tại sạp đó.
- [x] **3.5. Trung tâm Khiếu nại / Hoàn tiền đồ tươi (trong vòng 2 giờ)**
  - Tạo collection `disputes` cho phép Người mua gửi yêu cầu kèm ảnh nếu bị thiếu ký, giao nhầm món hoặc rau/cá không đạt chất lượng → Quản lý chợ duyệt hoàn tiền / cấp voucher đền bù ngay trên giao diện Admin.
- [x] **3.6. Công tắc "Đang mở sạp / Tạm nghỉ hết hàng"**
  - Seller có nút gạt trạng thái ngay tại trang chủ Seller (`tinh_trang: dang_mo_cua | tam_nghi`). Khi sạp đóng/nghỉ trưa, app Người mua hiển thị rõ nhãn *"Tạm nghỉ"* và khóa nút thêm vào giỏ để tránh đơn ảo.

---

## Nhóm 4: Độ Hoàn Thiện Chuẩn App Phát Hành (UX/UI & Triển Khai Public • 0đ)

Mục tiêu: Trải nghiệm mượt như app top store, dễ dùng cho cả người lớn tuổi đi chợ và có link public cho mọi người trải nghiệm ngay.

- [ ] **4.1. Đăng nhập Google 1 chạm (Google Sign-In)**
  - Dùng Firebase Auth Google Provider (miễn phí 100%) để khách mua hàng và tiểu thương không phải nhớ mật khẩu khi đăng nhập trên điện thoại mới.
- [x] **4.2. Cải thiện trải nghiệm người dùng cao cấp (UX Polish) + Bản đồ & GPS Thực Tế (0đ)**
  - **Chế độ "Chữ to dễ đọc":** Công tắc trong phần Cài đặt tăng `textScaler` (+18%) toàn app cho người nội trợ lớn tuổi (`AccessibilityService`).
  - **Skeleton / Shimmer Loading:** Khung xương mượt mắt (`ShimmerListSkeleton`, `ShimmerGridSkeleton`) cho danh sách đơn hàng, gian hàng.
  - **Offline Status Banner:** Hiển thị thanh trạng thái mềm khi mất mạng (kết hợp cache SQLite có sẵn) và báo *"Đã đồng bộ lại"* khi có mạng.
  - **Bản đồ Grab-style + GPS thật + OSRM Routing (0đ):** Ghim tâm bản đồ CartoDB Voyager, tìm đường bộ thực tế OSRM, nút "Vị trí của tôi" tự nhận chợ gần nhất, Sổ địa chỉ đồng bộ Firestore, Shipper phát GPS trực tiếp & mở Google Maps bằng tọa độ `lat,lng`.
  - **AI Đầu bếp Gemini Free Tier + Firestore RAG:** Hỗ trợ lọc theo ngân sách (`150k`, `200 nghìn`), số người ăn, mục tiêu ăn uống và gợi ý thẻ nguyên liệu thật thêm vào giỏ hàng 1 chạm.
- [ ] **4.3. Push Notification thật khi tắt ứng dụng (FCM)**
  - Kết hợp `firebase_messaging` + `flutter_local_notifications` để rung/báo chuông ngay cả khi app đang đóng/ở nền (đặc biệt quan trọng giúp Tiểu thương không lỡ đơn mới và Người mua biết ngay khi Shipper tới cổng).
- [x] **4.4. Cấu hình Deploy Web công khai (Firebase Hosting) & Đóng gói APK Release**
  - Đã cấu hình sẵn `hosting` (`build/web`, SPA rewrite) trong [firebase.json](file:///c:/Users/ACER/OneDrive/Desktop/LT_DaNenTang_CK/firebase.json) sẵn sàng chạy `flutter build web --release` + `firebase deploy --only hosting`.
  - Đã cấu hình ProGuard + `AndroidManifest.xml` + `Info.plist` (Camera + GPS) và đóng gói thành công `build/app/outputs/flutter-apk/app-release.apk`, kèm [IOS_MAC_BUILD_GUIDE.md](file:///c:/Users/ACER/OneDrive/Desktop/LT_DaNenTang_CK/IOS_MAC_BUILD_GUIDE.md).

---

## Nhóm 5: Giai Đoạn Thương Mại Hóa & Mở Rộng Quy Mô *(Khi Vận Hành Kinh Doanh Thật)*

Những hạng mục dưới đây phát sinh chi phí hạ tầng hoặc yêu cầu pháp lý, nên triển khai khi sản phẩm đi vào vận hành thương mại chính thức:

- [ ] **5.1. Nâng cấp Firebase Blaze / Backend Server cho Webhook tài chính tự động**
  - Tự động nhận callback gạch nợ tức thì từ **VNPay / MoMo / ZaloPay / Casso – VietQR Webhook** (không cần xác nhận tay).
  - Chạy cron job Cloud Functions tính hoa hồng sàn, đối soát công nợ COD của Shipper và xuất lệnh chuyển trả tiền định kỳ cho tiểu thương.
- [ ] **5.2. Định danh eKYC Tiểu thương & Shipper**
  - Xác thực CCCD, giấy phép an toàn thực phẩm (VSATTP), biển số xe Shipper và liên kết tài khoản ngân hàng chính chủ trước khi cho phép rút doanh thu.
- [ ] **5.3. Giám sát chất lượng & Phân tích dữ liệu vận hành**
  - Tích hợp **Firebase Crashlytics** để thu thập báo cáo crash theo thời gian thực trên thiết bị người dùng thật.
  - Tích hợp **Firebase Analytics** đo phễu chuyển đổi (Xem món → Thêm giỏ → Đặt đơn), tỷ lệ hủy đơn và khung giờ cao điểm theo từng chợ.

---

## Ghi Chú Kỹ Thuật Cho Nhóm Khi Triển Khai

1. **Nguyên tắc giữ chi phí 0đ ở Giai đoạn A–C:** Mọi thao tác đọc/ghi giữa app và database đều tận dụng `Cloud Firestore` (gói Spark miễn phí 50k đọc + 20k ghi/ngày), `FirebaseAuth`, `Firebase Hosting` và ảnh lưu qua `Cloudinary Free Tier` — hoàn toàn chưa cần kích hoạt Firebase Storage trả phí hay Cloud Functions Blaze.
2. **Bảo mật đi kèm mọi tính năng mới:** Bất kỳ collection mới nào (`deals`, `vouchers`, `disputes`, hoặc trường `shipperLocation`, `proofImageUrl` trong `orders`) đều phải cập nhật song song trong [firestore.rules](file:///c:/Users/ACER/OneDrive/Desktop/LT_DaNenTang_CK/firestore.rules) và Publish lại lên Firebase Console trước khi test thật.
3. **Kiểm thử bắt buộc sau mỗi Giai đoạn:** Luôn đảm bảo `flutter analyze --no-pub lib test integration_test` đạt `No issues found!` và viết unit/widget test bổ sung để giữ tỷ lệ `flutter test` **100% pass**.
