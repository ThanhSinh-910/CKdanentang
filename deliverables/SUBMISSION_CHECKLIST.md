# Danh Mục Nộp Hồ Sơ & Bảo Vệ Đồ Án Cuối Kỳ (VKU-MOB2026) — DNGO

Tất cả sản phẩm cốt lõi trong đồ án **DNGO (`v1.0.0+1`)** đã được xây dựng, đồng bộ giao diện từ **Figma `week-7` (`node-id=51-8924`)**, điền đầy đủ thông tin giảng viên (`TS. Nguyễn Thành Tuấn`) & 4 thành viên (`Trần Khim Bá Triều`, `Nguyễn Thành Sinh`, `Trần Văn Định`, `Nguyễn Thanh Long`), kiểm thử tự động (`178 / 178`), ký số phát hành và tổng hợp vào thư mục [`deliverables/`](.).  
**Lưu ý an toàn:** Không có thao tác `git commit`, `git push` hoặc tự động nộp bài nào được thực hiện.

---

## 1. Bảng Đối Chiếu 5 Sản Phẩm Bắt Buộc Khi Bảo Vệ (VKU-MOB2026)

| STT | Yêu cầu từ Cổng môn học VKU | Tệp / Thư mục đã tạo | Tình trạng & Số liệu xác thực |
| --- | --- | --- | --- |
| **1** | **Comprehensive Final Technical Report (PDF, 25–40 trang)** | [`Capstone-Report-4-Final-Defense.pdf`](reports/Capstone-Report-4-Final-Defense.pdf) (kèm `.html`, `.md`) | **27 trang A4** (`2,643,823 bytes`), đã điền đủ GVHD & 4 thành viên, 6 chương chuẩn VKU, sơ đồ SVG & 10 ảnh app thật |
| **2** | **Oral Defense Slide Deck (10–12 slides)** | [`DNGO-Oral-Defense-Slides.pdf`](slides/DNGO-Oral-Defense-Slides.pdf) & [`.html`](slides/DNGO-Oral-Defense-Slides.html) + [`SPEAKER_NOTES_QA.md`](slides/SPEAKER_NOTES_QA.md) | **Đúng 12 slides (16:9)** (`2,572,133 bytes`) + kịch bản nói 10–12 phút & 10 câu hỏi Q&A |
| **3** | **Production-Signed Release Binary (APK / AAB)** | [`DNGO-v1.0.0-signed.apk`](builds/DNGO-v1.0.0-signed.apk) & [`DNGO-v1.0.0-signed.aab`](builds/DNGO-v1.0.0-signed.aab) | `170.49 MB` (`apksigner` v2 Verified) & `122.91 MB` (`jarsigner` Verified), SHA-256 tại [`CHECKSUMS.txt`](builds/CHECKSUMS.txt) |
| **4** | **Clean GitHub Code Repository (`main` branch)** | Toàn bộ mã nguồn dự án | `flutter analyze`: **0 issues** • `flutter test`: **178 / 178 pass** • `upload-keystore.jks` & `key.properties` đã gitignore |
| **5** | **High-Definition Demo Video (3–5 phút trên thiết bị thật)** | [`DEMO_SCRIPT.md`](video/DEMO_SCRIPT.md) & [`record_demo_usb.ps1`](video/record_demo_usb.ps1) | Đã sẵn kịch bản 03:45 & script quay ADB USB (cài APK & quay trực tiếp trên máy OPPO thật) |

### Bộ Báo Cáo 4 Mốc (Milestones M1–M4)
- **M1 (Week 4, 10%):** [`Capstone-Report-1-Proposal.pdf`](reports/Capstone-Report-1-Proposal.pdf) (`4 trang`, `591,423 bytes`) + [`.md`](reports/Capstone-Report-1-Proposal.md) + [`.html`](reports/Capstone-Report-1-Proposal.html)
- **M2 (Week 8, 15%):** [`Capstone-Report-2-Architecture.pdf`](reports/Capstone-Report-2-Architecture.pdf) (`3 trang`, `476,235 bytes`) + [`.md`](reports/Capstone-Report-2-Architecture.md) + [`.html`](reports/Capstone-Report-2-Architecture.html)
- **M3 (Week 11, 15%):** [`Capstone-Report-3-AI-Testing.pdf`](reports/Capstone-Report-3-AI-Testing.pdf) (`2 trang`, `152,450 bytes`) + [`.md`](reports/Capstone-Report-3-AI-Testing.md) + [`.html`](reports/Capstone-Report-3-AI-Testing.html)
- **M4 (Week 13, 60%):** [`Capstone-Report-4-Final-Defense.pdf`](reports/Capstone-Report-4-Final-Defense.pdf) (`27 trang`, `2,643,823 bytes`)

---

## 2. Số Liệu Kỹ Thuật Đã Đo Đạc Thực Tế (`deliverables/metrics_snapshot.json`)

- **Phân tích tĩnh:** `0` lỗi/cảnh báo (`flutter analyze`).
- **Tổng kiểm thử tự động:** `178 / 178` tests passed (`flutter test --no-pub --coverage`).
- **Benchmark On-Device AI (`ai_benchmark_test.dart`):** `28 / 28` chính xác (**100.00%**), độ trễ trung bình **`1.902 ms`**, P95 **`9.440 ms`**.
- **Độ phủ dòng lệnh (`coverage/lcov.info`):**
  - `all_domain`: **95.18%** (`434 / 456` dòng, 32 tệp)
  - `ai_scanner`: **80.53%** (`546 / 678` dòng, 10 tệp)
  - `admin_tax_ledger`: **67.29%** (`543 / 807` dòng, 12 tệp)
  - `core_offline`: **67.12%** (`298 / 444` dòng, 6 tệp)
  - `shipper`: **62.83%** (`845 / 1345` dòng, 8 tệp)
  - `chat`: **34.89%** (`164 / 470` dòng, 7 tệp)
  - `overall` (toàn dự án gồm cả các màn hình UI): **28.67%** (`8767 / 30581` dòng, 330 tệp)

---

## 3. Những Việc Nhóm Cần Tự Thực Hiện Trước Khi Nộp Bài

1. **Quay Video Demo HD trên điện thoại Android thật (3–5 phút):**
   - Trên điện thoại OPPO đã cắm cáp USB, mở **Tùy chọn nhà phát triển → Gỡ lỗi USB (USB Debugging)** và bấm **Cho phép (Allow)** trên hộp thoại xác nhận RSA từ máy tính.
   - Chạy lệnh cài đặt bản APK ký số mới nhất và quay video demo:
     ```powershell
     & "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe" install -r deliverables\builds\DNGO-v1.0.0-signed.apk
     powershell -ExecutionPolicy Bypass -File deliverables\video\record_demo_usb.ps1
     ```
   - Thực hiện tuần tự theo kịch bản `03:45` tại [`deliverables/video/DEMO_SCRIPT.md`](video/DEMO_SCRIPT.md) với 4 tài khoản (`nguoimua`, `nguoiban`, `shipper`, `admin` — mật khẩu `Dngo@123456`).
2. **Kiểm tra Firebase Console & GitHub thủ công:**
   - Đảm bảo tệp [`firestore.rules`](../firestore.rules) đã được bấm **Publish** trên Firebase Console (Firestore Database → Rules).
   - Nếu chạy GitHub Actions release tự động (`.github/workflows/release.yml`), cấu hình GitHub Secrets tương ứng cho keystore (`KEYSTORE_BASE64`, `KEYSTORE_PASSWORD`, `KEY_ALIAS`, `KEY_PASSWORD`) — **tuyệt đối không** thêm `android/app/upload-keystore.jks` hay `android/key.properties` lên Git.
   - Tự kiểm tra `git status`, `git diff`, thực hiện `git add`, `git commit`, `git push origin main` và nộp bài thủ công lên cổng học tập VKU.
