# Hướng Dẫn Kích Hoạt AI Thật 100% Cho DNGO (0đ • 5 Phút)

DNGO sử dụng kiến trúc **Gemini AI 3 tầng** (`AiGatewayService`) với model mặc định `gemini-3.8-flash` (tự dự phòng `gemini-3.5-flash-lite`), dùng chung cho **Bếp AI**, **Quét AI Hybrid Vision/OCR** và màn hình **Cài đặt & Kiểm tra AI** trên cả **Android** và **Web**.

> **Lưu ý chi phí:** Cả 3 cách bên dưới đều **0đ hoàn toàn** và **không cần thẻ Visa** (không cần nâng cấp Firebase Blaze).

---

## Cách 1: Bật Firebase AI Logic (1 phút • Firebase Spark 0đ)

1. Mở [Firebase Console](https://console.firebase.google.com/) → chọn dự án **`dngo-market-app`**.
2. Ở menu trái, chọn **Build → AI Logic** (hoặc **Firebase AI**).
3. Bấm **Get started** → chọn **Gemini Developer API** (gói miễn phí Spark) và hoàn tất kích hoạt.
4. *(Bắt buộc khi đổi Firestore rules)* Deploy lại `firestore.rules` để bật đồng bộ `dietaryProfile`:
   ```bash
   firebase deploy --only firestore:rules
   ```

---

## Cách 2: Deploy Cloudflare Worker Proxy (3 phút • Chuẩn thương mại 0đ)

Cách này giúp **giấu 100% `GEMINI_API_KEY` trên server**, xác thực người dùng bằng Firebase Auth token và giới hạn tần suất (rate-limit) chuẩn sản phẩm thương mại (Free Tier 100.000 lượt/ngày).

1. Tạo API Key miễn phí tại [Google AI Studio](https://aistudio.google.com/apikey) — từ **28/05/2026**, key mới mặc định là **Authorization key dạng `AQ....`** (an toàn hơn, đồng thời DNGO vẫn hỗ trợ key `AIza...` cũ và gửi qua header `x-goog-api-key`).
2. Mở terminal tại thư mục `workers/ai-proxy/`:
   ```bash
   cd workers/ai-proxy
   npx wrangler login
   npx wrangler secret put GEMINI_API_KEY
   npx wrangler deploy
   ```
3. Sau khi deploy xong, Wrangler sẽ in ra URL dạng:
   `https://dngo-ai-proxy.<subdomain>.workers.dev`
4. Gắn URL này vào app theo 1 trong 2 cách:
   - **Ngay trong app (không cần build lại):** Vào **Tài khoản → Cài đặt & Kiểm tra AI**, dán URL vào ô **AI Proxy URL**, bấm **Kiểm tra kết nối AI** → **Lưu**.
   - **Hoặc khi build/run:**
     ```bash
     flutter run --dart-define=AI_PROXY_URL=https://dngo-ai-proxy.<subdomain>.workers.dev
     ```

---

## Cách 3: Dùng trực tiếp `GEMINI_API_KEY` dự phòng (30 giây • Demo nhanh)

> Từ 28/05/2026, Google AI Studio mặc định cấp **Authorization key dạng `AQ....`** (thay cho dạng `AIza...` cũ). DNGO gửi key qua HTTP header `x-goog-api-key` theo chuẩn mới của Google nên dùng tốt cho cả **`AQ....`** lẫn **`AIza...`**.

- **Cách A (Trong app):** Mở **Tài khoản → Cài đặt & Kiểm tra AI** (có ở cả 3 vai trò Người mua, Tiểu thương, Quản lý chợ) → dán `GEMINI_API_KEY` (`AQ....` hoặc `AIza...`) → bấm **Kiểm tra kết nối AI** → **Lưu**.
- **Cách B (Lúc chạy/build):**
  ```bash
  flutter run --dart-define=GEMINI_API_KEY=AQ.Ab8RN...
  ```

---

## Kiểm Chứng AI Đang Chạy Thật Trong App

1. Vào **Tài khoản → Cài đặt & Kiểm tra AI → Kiểm tra kết nối AI**: phải hiện thông báo xanh kèm kênh thực tế (`Gemini AI • Proxy`, `Gemini AI • Firebase`, hoặc `Gemini AI • Direct`), tên model và độ trễ `ms`.
2. Mở **Bếp AI**:
   - Nhắn câu hỏi tự nhiên, gửi ảnh tủ lạnh hoặc bấm nút **Micro** nói tiếng Việt → thấy chữ stream từng dòng và badge nguồn `Gemini AI • ...`.
   - Khi đang có mạng mà AI lỗi/chưa cấu hình, app **báo lỗi minh bạch** kèm 3 nút **Thử lại / Cài đặt AI / Dùng tạm Offline**.
3. Mở **Quét AI**:
   - Chụp hoặc chọn ảnh thực phẩm / tờ giấy ghi chú viết tay trên Android hoặc Web → badge hiển thị `ms • Gemini Cloud` kèm nhận diện tiếng Việt chi tiết & mẹo độ tươi.
   - Tắt mạng để kiểm tra fallback **ML Kit On-Device (Offline)** trên Android.
