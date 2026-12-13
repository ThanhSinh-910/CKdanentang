# Hướng dẫn Build & Chạy ứng dụng DNGO trên MacBook (iOS / macOS / Android)

Tài liệu này hướng dẫn thành viên dùng **MacBook (macOS)** kéo mã nguồn mới nhất (đã tích hợp đầy đủ **4 giao diện chuẩn Grab, bản đồ CartoDB + định tuyến OSRM, GPS thật `geolocator`, Firebase AI Logic**) để chạy trên **iPhone thật / iOS Simulator** và đóng gói file `.ipa`.

---

## Trả lời nhanh: Có bắt buộc dùng Xcode không? Dùng Codex được không?

### 1. Có bắt buộc cài Xcode không? → **CÓ (Bắt buộc)**
- **Apple bắt buộc mọi ứng dụng iOS phải được biên dịch (`xcodebuild`), ký số (`codesign`) và chạy giả lập bằng công cụ độc quyền bên trong Xcode trên macOS.** Không có app hoặc AI nào trên đời build được app iOS / file `.ipa` nếu máy Mac chưa cài Xcode.
- Tuy nhiên, bạn **chỉ cần mở giao diện Xcode đúng 1–2 lần đầu** (để đăng nhập Apple ID, chọn Team ký chứng chỉ và thêm `GoogleService-Info.plist`). Toàn bộ các lần chạy & build về sau đều dùng lệnh Terminal hoặc nhờ **Codex** làm thay!

### 2. Có dùng Codex trên MacBook để build iOS được không? → **CÓ (Rất tiện)**
- **Cách phối hợp chuẩn nhất:**
  1. Máy Mac **cài sẵn Xcode** (từ App Store) + **Flutter SDK**.
  2. Mở ứng dụng **Codex** trên MacBook tại thư mục `LT_DaNenTang_CK`.
  3. Nhờ **Codex** tự chạy kiểm tra môi trường (`flutter doctor`), cài Pods (`pod install`), tự sửa lỗi kiến trúc Apple Silicon M1–M4 nếu gặp phải, rồi chạy `flutter run` hoặc `flutter build ipa`!

> **Mẫu lệnh (Prompt) gửi cho thành viên copy dán thẳng vào Codex trên MacBook:**
> ```text
> Hãy kiểm tra flutter doctor trên máy Mac này, chạy flutter pub get, vào thư mục ios chạy pod install --repo-update (tự xử lý nếu thiếu CocoaPods hoặc lỗi kiến trúc chip Apple Silicon), sau đó build chạy thử ứng dụng DNGO trên iOS Simulator / iPhone đang cắm cáp. Nếu thiếu file GoogleService-Info.plist hoặc Signing Team trong Xcode thì báo rõ bước cần tôi bấm trong Xcode.
> ```

---

## Điều kiện cần có & Cấu hình đã sẵn sàng trong Repo

- **Máy tính:** MacBook chạy macOS (chip Intel hoặc Apple Silicon M1/M2/M3/M4), còn trống tối thiểu **15 GB** ổ cứng.
- **Công cụ cần có:**
  - **Xcode** (tải miễn phí từ App Store trên macOS).
  - **Flutter SDK** (`>= 3.9.2` Dart SDK).
  - **Git** & **CocoaPods** (`brew install cocoapods`).
- **Tài khoản & Thiết bị:**
  - **Apple ID** cá nhân (miễn phí — cài thử lên iPhone thật trong 7 ngày) hoặc **Apple Developer Program** (nếu cần xuất `.ipa` phát hành).
  - **iPhone** chạy **iOS 15.5 trở lên** + cáp USB/Type-C nếu chạy trên máy thật.
- **Những gì code đã cấu hình sẵn cho iOS (không cần sửa tay lại):**
  - [ios/Podfile](ios/Podfile): Đã đặt sẵn `platform :ios, '15.5'` và `use_frameworks! :linkage => :static` cho **Firebase Core / Auth / Firestore / Firebase AI Logic** và **Google ML Kit**.
  - [ios/Runner/Info.plist](ios/Runner/Info.plist): Đã khai báo đầy đủ quyền **Camera**, **Thư viện ảnh**, **Micro**, **Vị trí GPS (`NSLocationWhenInUseUsageDescription`)** và scheme mở **Google Maps (`comgooglemaps`)**, gọi điện (`tel`).

---

## Các bước thực hiện chi tiết trên MacBook

### Bước 1: Kéo mã nguồn mới nhất từ GitHub

Mở **Terminal** trên MacBook (`Cmd + Space` → gõ `Terminal`):

```bash
# Nếu chưa từng tải dự án:
git clone https://github.com/Trieuoiu123/LT_DaNenTang_CK.git
cd LT_DaNenTang_CK

# Nếu đã có sẵn thư mục dự án trên MacBook, kéo code mới nhất về:
git pull origin main
```

**Kiểm tra:** Chạy `ls pubspec.yaml ios/Podfile` thấy hiện đủ cả 2 file là đúng thư mục gốc.

---

### Bước 2: Cài & kích hoạt Xcode + CocoaPods (làm 1 lần duy nhất)

1. Tải & cài **Xcode** từ **App Store** (hoặc dùng bản Xcode đã cài sẵn trên máy). Mở Xcode lên 1 lần để chấp nhận cài các thành phần hệ thống rồi đóng lại.
2. Mở Terminal (hoặc nhờ **Codex** chạy giúp):

```bash
sudo xcode-select --switch /Applications/Xcode.app/Contents/Developer
sudo xcodebuild -runFirstLaunch
sudo xcodebuild -license accept
brew install cocoapods
flutter doctor -v
```

**Kiểm tra:** Các mục **`[✓] Flutter`**, **`[✓] Xcode - develop for iOS and macOS`** và **`CocoaPods`** đều có dấu tích xanh `[✓]`.

---

### Bước 3: Tải thư viện Flutter & cài Pods cho iOS

*(Bước này có thể giao cho Codex tự chạy nếu muốn)*:

```bash
flutter pub get
cd ios
pod install --repo-update
cd ..
```

**Kiểm tra:** Dòng cuối Terminal báo `Pod installation complete!` và không có lỗi đỏ `ERROR`.

---

### Bước 4: Gắn cấu hình Firebase iOS (`GoogleService-Info.plist`)

> Trên repo hiện đã cấu hình sẵn Firebase cho Android & Web. Để Firebase Auth, Cloud Firestore và Firebase AI Logic chạy trên iPhone, làm 1 lần như sau:

1. Đăng nhập [Firebase Console](https://console.firebase.google.com/project/dngo-market-app/overview) bằng tài khoản Google chung của nhóm (project **DNGO Market** — `dngo-market-app`).
2. Bấm **+ Add app (Thêm ứng dụng)** → chọn biểu tượng **iOS**.
3. Nhập **Apple bundle ID** là `com.dngo.app` *(nếu bị trùng ở Bước 5 khi dùng Apple ID miễn phí, hãy dùng đúng Bundle ID riêng bạn đặt ở Bước 5)* → bấm **Register app**.
4. Tải file **`GoogleService-Info.plist`** về máy MacBook và copy vào thư mục **`ios/Runner/`**.
5. Mở Xcode ở Bước 5 → chuột phải vào thư mục **Runner** (cùng cấp `Info.plist`) → **Add Files to "Runner"...** → chọn `GoogleService-Info.plist` (tích chọn **Copy items if needed** nếu hiện).
6. Mở file `GoogleService-Info.plist`, lấy 2 dòng `API_KEY` và `GOOGLE_APP_ID` để truyền khi chạy/build iOS:
   ```bash
   --dart-define=FIREBASE_IOS_API_KEY=<API_KEY> --dart-define=FIREBASE_IOS_APP_ID=<GOOGLE_APP_ID> --dart-define=FIREBASE_IOS_BUNDLE_ID=com.dngo.app
   ```

*(Lưu ý: Không cần nhập khóa `GEMINI_API_KEY` thủ công nữa vì dự án đã tích hợp **Firebase AI Logic**; trên Firebase Console chỉ cần bật sẵn mục **AI Logic**).*

---

### Bước 5: Chọn Team ký chứng chỉ trong Xcode (bắt buộc với iOS)

Mở file workspace bằng lệnh (lưu ý mở **`.xcworkspace`**, tuyệt đối **không** mở `.xcodeproj`):

```bash
open ios/Runner.xcworkspace
```

Trong cửa sổ Xcode:
1. Thanh trái chọn **Runner** (biểu tượng xanh trên cùng).
2. Cột **TARGETS** chọn **Runner**.
3. Chọn tab **Signing & Capabilities**.
4. Tích chọn **Automatically manage signing**.
5. Mục **Team**: Chọn tài khoản **Apple ID** của bạn (bấm **Add an Account...** nếu chưa đăng nhập).
6. Nếu dòng **Bundle Identifier** (`com.dngo.app`) báo lỗi đỏ *"is not available"* khi dùng Apple ID miễn phí, hãy đổi sang tên riêng (ví dụ: `com.nhomdngo.app`) và dùng đúng tên này ở Bước 4 + cờ `FIREBASE_IOS_BUNDLE_ID`.

**Kiểm tra:** Mục Signing hiện chứng chỉ hợp lệ, không còn dấu chấm than đỏ.

---

### Bước 6: Chạy thử trên iPhone thật hoặc iOS Simulator

#### Cách A: Chạy trên iOS Simulator (máy ảo iPhone ngay trên MacBook)

```bash
open -a Simulator
flutter devices
flutter run \
  --dart-define=FIREBASE_IOS_API_KEY=<API_KEY> \
  --dart-define=FIREBASE_IOS_APP_ID=<GOOGLE_APP_ID> \
  --dart-define=FIREBASE_IOS_BUNDLE_ID=com.dngo.app
```

#### Cách B: Cài & chạy trực tiếp trên iPhone thật (khuyên dùng để test Camera AI + GPS thật)

1. Cắm iPhone vào MacBook qua cáp → trên iPhone bấm **Tin cậy (Trust)**.
2. Trên iPhone (**iOS 16+**), vào **Cài đặt → Quyền riêng tư & Bảo mật → Chế độ nhà phát triển (Developer Mode)** → gạt **Bật** và khởi động lại iPhone.
3. Trên MacBook kiểm tra thiết bị:
   ```bash
   flutter devices
   ```
4. Chạy build lên iPhone (thay `<DEVICE_ID>` bằng ID thiết bị hiện ra ở lệnh trên):
   ```bash
   flutter run -d <DEVICE_ID> --release \
     --dart-define=FIREBASE_IOS_API_KEY=<API_KEY> \
     --dart-define=FIREBASE_IOS_APP_ID=<GOOGLE_APP_ID> \
     --dart-define=FIREBASE_IOS_BUNDLE_ID=com.dngo.app
   ```
5. Lần đầu mở app DNGO trên iPhone (nếu dùng Apple ID miễn phí), iPhone sẽ hỏi xác nhận: vào **Cài đặt → Cài đặt chung → Quản lý VPN & Thiết bị** → chọn email Apple ID → bấm **Tin cậy (Trust)**.

---

### Bước 7: Xuất file `.ipa` (hoặc build macOS / Android APK trên Mac)

- **Xuất `.ipa` iOS** (cần tài khoản Apple Developer có phí hoặc provisioning development):
  ```bash
  flutter build ipa --release \
    --dart-define=FIREBASE_IOS_API_KEY=<API_KEY> \
    --dart-define=FIREBASE_IOS_APP_ID=<GOOGLE_APP_ID> \
    --dart-define=FIREBASE_IOS_BUNDLE_ID=com.dngo.app
  ```
  File xuất ra nằm tại `build/ios/ipa/dngo.ipa`. (Hoặc trong Xcode chọn **Product → Archive**).

- **Chạy bản Desktop macOS ngay trên MacBook:**
  ```bash
  flutter run -d macos
  ```

- **Build file Android `.apk` ngay trên MacBook** (nếu máy có cài Android Studio):
  ```bash
  flutter build apk --release
  ```

---

## Lỗi thường gặp trên MacBook & Cách xử lý nhanh

1. **Lỗi `ffi` hoặc xung đột Ruby khi chạy `pod install` trên Mac chip M1/M2/M3/M4:**
   - **Cách sửa:** Cài CocoaPods qua Homebrew (`brew install cocoapods`) rồi chạy lại:
     ```bash
     cd ios && pod install --repo-update && cd ..
     ```
2. **Lỗi `The sandbox is not in sync with the Podfile.lock` sau khi pull code mới (`firebase_ai`, `geolocator`...):**
   - **Cách sửa:**
     ```bash
     flutter clean
     flutter pub get
     cd ios && rm -rf Pods Podfile.lock && pod install --repo-update && cd ..
     ```
3. **Lỗi `IPHONEOS_DEPLOYMENT_TARGET` nhỏ hơn `15.5` (từ `firebase_ai` hoặc `google_mlkit`):**
   - **Cách sửa:** Trong Xcode → **Runner → General → Minimum Deployments** đặt thành **`15.5`**.
4. **Mở app bị hỏi thiếu quyền Camera hoặc GPS hoặc văng khi vào bản đồ:**
   - **Cách sửa:** Kiểm tra file [ios/Runner/Info.plist](ios/Runner/Info.plist) đã có `NSCameraUsageDescription` và `NSLocationWhenInUseUsageDescription`, đồng thời đảm bảo `GoogleService-Info.plist` nằm trong **Runner → Build Phases → Copy Bundle Resources** của Xcode.
