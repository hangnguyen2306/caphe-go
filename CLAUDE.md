# CàPhê Go

## Dự án là gì
- Ứng dụng đặt trước cho quán cà phê: “đặt trước, lấy liền”. App ở `app/`, máy chủ ở `api/`, tài liệu ở `docs/`.
- App hiện có: màn giới thiệu, 4 món cố định trong mã, chọn số lượng (1–20), form đặt trước, dòng trạng thái máy chủ.
- Đơn đặt trước **chưa gửi đi và chưa lưu**; máy chủ mới có `GET /api/v1/health`. Địa chỉ quán trong app là giả.
- Một quán, chỉ bán mang đi, mở 6:30–21:00; người dùng: khách, nhân viên quầy, chủ quán. Không giao hàng, không nhiều chi nhánh.
- Nghiệp vụ: `docs/dac-ta/nghiep-vu.md`. Làm API hay màn hình nào thì đọc việc tương ứng trong `docs/use-case.md`. Thứ tự làm tính năng: cần tôi bổ sung.

## Công nghệ
- App: Flutter (Dart SDK ^3.14.0), Material 3 qua gói `material_ui`, gói `http`; mã tổ chức `vn.eduzy`.
- Nền tảng đã tạo: Android, iOS, web. Mới chạy thử trên máy ảo Android; web và iOS chưa kiểm tra.
- Máy chủ: Node.js 22 (`package.json` yêu cầu ≥ 22.9), Express 5, ES module.
- Công nghệ đã chốt (Flutter, Node.js/Express, PostgreSQL 16, Docker Compose): xem `docs/adr/001-chon-cong-nghe.md`; không tự đề xuất thay thế.
- Sơ đồ các khối: `docs/kien-truc.md`. Nơi triển khai: cần tôi bổ sung.

## Lệnh hay dùng
- Trong `app/`: `flutter run` (máy ảo: thêm `-d emulator-5554`), `flutter analyze`, `dart format lib test`.
- Máy này: nếu không nhận `flutter`, dùng `$env:USERPROFILE\develop\flutter\bin\flutter.bat` (PowerShell).
- Trong `api/`: `npm install`, `npm run dev` (cổng 3000, đọc `PORT` từ `.env`; mẫu ở `.env.example`).
- Đổi địa chỉ máy chủ: `flutter run --dart-define=API_BASE_URL=http://...`
- Kiểm thử: `flutter test` bị Windows chặn trên máy này, `widget_test.dart` đã lỗi thời; chưa có `npm test`.

## Quy ước mã
- Tên file, thư mục: chữ thường, tiếng Anh hoặc tiếng Việt không dấu. Dart: `dart format`, luật `flutter_lints`.
- Mã hiện đặt tên tiếng Việt không dấu (`MonAn`, `_kiemTraHoTen`), chú thích tiếng Việt có dấu.
- Màu chủ `mauChu` (#C2410C) chỉ khai báo ở `app/lib/theme.dart`; địa chỉ máy chủ ở `app/lib/config.dart`.
- Lỗi nhập liệu hiện bằng `errorText` dưới ô, không dùng hộp thoại; giao diện không được tràn ở rộng 360.
- Đặt tên tiếng Việt hay tiếng Anh cho mã mới, cách chia file và quản lý trạng thái: cần tôi bổ sung.

## Quy ước API
- Mọi đường dẫn bắt đầu bằng `/api/v1`.
- Trả lời thành công dạng JSON bọc trong `data`, ví dụ `{"data":{"status":"ok"}}`.
- `npm run dev` chỉ nghe ở `127.0.0.1`; máy ảo Android gọi qua `10.0.2.2`.
- Chỉ bản debug của app được gọi `http`; các bản khác phải dùng `https`.
- Định dạng lỗi, mã trạng thái, xác thực, phân trang, kiểu đặt tên trường: cần tôi bổ sung.

## Nhật ký làm việc
- 2026-12-01: đã có khung thư mục, app với các tính năng trên, máy chủ health; `flutter analyze` không lỗi.
- Repo chưa có commit nào.
- Ghi nhật ký ở đâu, khi nào, theo mẫu nào: cần tôi bổ sung.
- Quy ước commit, nhánh và cách dùng `docs/adr/`, `docs/ban-giao/`: cần tôi bổ sung.
- Khi trả lời: dễ hiểu, nói trước mỗi bước làm gì, giải thích từ chuyên môn trong ngoặc.

## Điều cấm
- Không tính tiền, giảm giá hay điểm ở app.
- Không ghi bí mật (mật khẩu, khóa, token) vào mã; không đọc `.env`, `key.properties`, `*.jks`.
- Không sửa `app/android/` và `app/ios/` khi chưa hỏi.
- Không tự thêm gói (`flutter pub add`, `npm install <gói>`, sửa `pubspec.yaml`, `package.json`) khi chưa hỏi.
