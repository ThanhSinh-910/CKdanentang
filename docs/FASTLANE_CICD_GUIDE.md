# Hướng dẫn Đóng gói & Ký số Tự động qua Fastlane CI/CD

Dự án **DNGO** đã cấu hình đầy đủ quy trình đóng gói & ký số tự động (Code Signing & Automated Release) cho cả **Android (APK / AAB)** và **iOS (IPA)** bằng **Fastlane** kết hợp **GitHub Actions**.

---

## 1. Cấu trúc Fastlane & CI/CD trong kho mã nguồn

- Android Fastlane:
  - `android/Gemfile`: khai báo `gem "fastlane"`
  - `android/fastlane/Appfile`: cấu hình `package_name("com.dngo.app")`
  - `android/fastlane/Fastfile`:
    - `fastlane android test`: chạy `flutter analyze` và toàn bộ `flutter test`
    - `fastlane android build_release_apk`: tạo `android/key.properties` tạm từ biến môi trường, chạy `flutter build apk --release` và xác minh chữ ký bằng `apksigner` / `jarsigner`
    - `fastlane android build_release_aab`: build & xác minh chữ ký `app-release.aab`
    - `fastlane android release`: đóng gói ký số cả APK & AAB, đồng thời tự động upload lên Google Play Internal Track nếu có `PLAY_STORE_JSON_KEY_PATH`
- iOS Fastlane:
  - `ios/Gemfile`, `ios/fastlane/Appfile`, `ios/fastlane/Fastfile`:
    - `fastlane ios build_signed_ipa`: đồng bộ chứng chỉ App Store qua Fastlane `match` + App Store Connect API Key, chạy `pod install --repo-update`, `flutter build ipa --release` và tùy chọn đẩy TestFlight.
- GitHub Actions Workflows:
  - `.github/workflows/ci.yml`: kiểm tra Flutter Analyze, Flutter Test, Node syntax và Ruby syntax cho Fastfile/Appfile.
  - `.github/workflows/release.yml`: tự động chạy khi push tag `v*` (ví dụ `v1.0.0`) hoặc kích hoạt thủ công từ tab **Actions → Release CD**.

---

## 2. Tạo Keystore & Cấu hình GitHub Secrets cho Android

### Bước 1: Tạo Upload Keystore cục bộ (chỉ làm 1 lần)
```bash
keytool -genkeypair -v \
  -keystore upload-keystore.jks \
  -storetype PKCS12 \
  -keyalg RSA \
  -keysize 2048 \
  -validity 10000 \
  -alias dngo-release
```

### Bước 2: Mã hóa Base64 file keystore
- **Windows (PowerShell):**
  ```powershell
  [Convert]::ToBase64String([IO.File]::ReadAllBytes("upload-keystore.jks")) | Set-Clipboard
  ```
- **macOS / Linux:**
  ```bash
  base64 -w 0 upload-keystore.jks
  ```

### Bước 3: Thêm GitHub Repository Secrets
Vào **GitHub Repository → Settings → Secrets and variables → Actions**, thêm các biến sau:

| Tên Secret | Giá trị |
| :--- | :--- |
| `ANDROID_KEYSTORE_BASE64` | Chuỗi base64 của `upload-keystore.jks` |
| `ANDROID_KEY_ALIAS` | Alias đã đặt (ví dụ `dngo-release`) |
| `ANDROID_KEY_PASSWORD` | Mật khẩu khóa |
| `ANDROID_STORE_PASSWORD` | Mật khẩu keystore |

*(Tùy chọn cho iOS trên macOS runner)*: `APPLE_ID`, `APPLE_TEAM_ID`, `ITC_TEAM_ID`, `APP_STORE_CONNECT_API_KEY_ID`, `APP_STORE_CONNECT_ISSUER_ID`, `APP_STORE_CONNECT_API_KEY_B64`, `MATCH_GIT_URL`, `MATCH_PASSWORD`.

---

## 3. Phát hành phiên bản tự động

### Cách A: Đẩy Git Tag `v*` (phát hành kèm GitHub Release)
```bash
git tag v1.0.0
git push origin v1.0.0
```
GitHub Actions sẽ tự động chạy kiểm thử, giải mã keystore, chạy `bundle exec fastlane android release`, xác minh chữ ký và tạo **GitHub Release** đính kèm `app-release.apk` và `app-release.aab`.

### Cách B: Chạy thử trên GitHub Actions (`workflow_dispatch`)
Mở tab **Actions → Release CD (Fastlane Signed Build) → Run workflow**:
- Chọn `build_type` (`both`, `apk`, hoặc `aab`).
- Nếu chưa gắn keystore thật nhưng muốn kiểm chứng quy trình ký số trước, bật `allow_ephemeral_keystore = true`.

### Cách C: Chạy Fastlane cục bộ
```bash
cd android
bundle install
ANDROID_KEYSTORE_PATH=app/upload-keystore.jks \
ANDROID_KEY_ALIAS=dngo-release \
ANDROID_KEY_PASSWORD=*** \
ANDROID_STORE_PASSWORD=*** \
bundle exec fastlane android build_release_apk
```
