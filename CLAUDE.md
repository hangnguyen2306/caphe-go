# CàPhê Go

## Dự án là gì
- Ứng dụng đặt trước cho quán cà phê: “đặt trước, lấy liền”. App ở `app/`, máy chủ ở `api/`, tài liệu ở `docs/`.
- App hiện có: màn giới thiệu, 4 món cố định trong mã, chọn số lượng (1–20), form đặt trước, dòng trạng thái máy chủ.
- Đơn đặt trước trong app **chưa gửi đi và chưa lưu**: app chưa gọi API nào ngoài `/health`. Địa chỉ quán trong app là giả.
- Máy chủ đã làm 13 việc: thực đơn (có lọc, sắp xếp), đăng nhập bằng mã 6 số gửi qua email, đặt, xem, hủy, nhận đơn, đặt lại, trang `/docs` (xem `docs/api.md`, `api/openapi.yaml`). **Chưa làm:** xóa tài khoản (chờ quyết), xem điểm, việc của chủ quán, tự hủy đơn VietQR quá 15 phút, thử gửi email với dịch vụ thật (mới thử với máy chủ SMTP giả).
- Một quán, chỉ bán mang đi, mở 6:30–21:00; người dùng: khách, nhân viên quầy, chủ quán. Không giao hàng, không nhiều chi nhánh.
- Nghiệp vụ: `docs/dac-ta/nghiep-vu.md`. Làm API hay màn hình nào thì đọc việc tương ứng trong `docs/use-case.md`. Thứ tự làm tính năng: cần tôi bổ sung.

## Công nghệ
- App: Flutter (Dart SDK ^3.14.0), Material 3 qua gói `material_ui`, gói `http`; mã tổ chức `vn.eduzy`.
- Nền tảng đã tạo: Android, iOS, web. Mới chạy thử trên máy ảo Android; web và iOS chưa kiểm tra.
- Máy chủ: Node.js 22 (`package.json` yêu cầu ≥ 22.9), Express 5, ES module; gói `pg` (nối PostgreSQL), `swagger-ui-express` (trang `/docs`).
- Cơ sở dữ liệu: PostgreSQL 16 trong Docker Compose (`docker-compose.yml`), 12 bảng ở `api/db/schema.sql`; máy chủ nối bằng tài khoản `app_api` (quyền ở `api/db/quyen.sql`), không dùng tài khoản quản trị.
- Công nghệ đã chốt (Flutter, Node.js/Express, PostgreSQL 16, Docker Compose): xem `docs/adr/001-chon-cong-nghe.md`; không tự đề xuất thay thế.
- Sơ đồ các khối: `docs/kien-truc.md`. Nơi triển khai: cần tôi bổ sung.

## Lệnh hay dùng
- Trong `app/`: `flutter run` (máy ảo: thêm `-d emulator-5554`), `flutter analyze`, `dart format lib test`.
- Máy này: nếu không nhận `flutter`, dùng `$env:USERPROFILE\develop\flutter\bin\flutter.bat` (PowerShell).
- Cơ sở dữ liệu: ở thư mục gốc `docker compose up -d`. Nạp lại dữ liệu mẫu: xem `README.md`.
- Trong `api/`: `npm install`, `npm run dev` (cổng 3000). Cần `api/.env` gồm `PORT`, `HOST`, `DATABASE_URL`, `AUTH_SECRET`, và `SMTP_*`, `MAIL_FROM` để gửi email (mẫu ở `api/.env.example`). Lúc phát triển chạy thêm `node tools/dev-inbox.js` ở một cửa sổ khác: mã 6 số hiện ở đó, **không bao giờ ghi vào nhật ký server**. Trang thử API: `http://127.0.0.1:3000/docs`.
- Đổi địa chỉ máy chủ: `flutter run --dart-define=API_BASE_URL=http://...`
- Kiểm thử máy chủ (chưa có lệnh `npm test`): trong `api/` chạy `node --env-file=.env --test tests/logic.test.js tests/auth.test.js tests/query.test.js tests/menu-filter.test.js tests/pagination.test.js tests/orders-paging.test.js tests/auth-flow.test.js tests/roles.test.js`.
- Kiểm thử app: `flutter test` bị Windows chặn trên máy này, `widget_test.dart` đã lỗi thời.

## Quy ước mã
- Tên file, thư mục: chữ thường, tiếng Anh hoặc tiếng Việt không dấu. Dart: `dart format`, luật `flutter_lints`.
- Mã hiện đặt tên tiếng Việt không dấu (`MonAn`, `_kiemTraHoTen`), chú thích tiếng Việt có dấu.
- Màu chủ `mauChu` (#C2410C) chỉ khai báo ở `app/lib/theme.dart`; địa chỉ máy chủ ở `app/lib/config.dart`.
- Lỗi nhập liệu hiện bằng `errorText` dưới ô, không dùng hộp thoại; giao diện không được tràn ở rộng 360.
- Máy chủ chia ba phần trong `api/src/`: `http/` (nhận và kiểm dữ liệu), `logic/` (tính toán, luật của quán), `data/` (đọc ghi cơ sở dữ liệu). Tên hàm, tên trường, mã lỗi bằng tiếng Anh; chú thích tiếng Việt có dấu. Câu SQL luôn dùng tham số, không ghép chuỗi.
- Đặt tên cho mã Flutter mới và cách quản lý trạng thái trong app: cần tôi bổ sung.

## Quy ước API
- Mọi đường dẫn bắt đầu bằng `/api/v1`.
- Trả lời thành công dạng JSON bọc trong `data`, ví dụ `{"data":{"status":"ok"}}`.
- Máy chủ nghe ở `HOST` (mặc định `0.0.0.0`, để điện thoại cùng mạng gọi được; đặt `127.0.0.1` để chỉ gọi từ máy này). Máy ảo Android gọi qua `10.0.2.2`.
- Chỉ bản debug của app được gọi `http`; các bản khác phải dùng `https`.
- Lỗi dạng `{"error":{"code":"MA_LOI","message":"câu tiếng Việt","fields":{...}}}`; `code` bằng tiếng Anh viết hoa. Tên trường nối gạch dưới, khớp tên cột cơ sở dữ liệu. Tiền là số nguyên đồng; app không gửi giá.
- Xác thực: header `Authorization: Bearer <access_token>` lấy từ `POST /api/v1/auth/login`. Đặt đơn dùng header `Idempotency-Key` (uuid) để gửi lại không tạo đơn thứ hai.
- Danh sách đơn của khách chia trang (`page`, mặc định `limit` 20, tối đa 100, kèm `meta`); thực đơn (~20 món) và danh sách chờ nhận của quầy trả đầy đủ một lần. Lọc, sắp xếp: chỉ nhận các tên đã khai báo, lạ thì báo lỗi 400.
- Đăng nhập: mã 6 số sống 5 phút, sai 5 lần thì hủy mã, xin tối đa 5 lần / 15 phút (mỗi email và mỗi IP); vé ngắn 15 phút, vé dài 30 ngày (chỉ lưu bản băm); vé dài đã thu hồi mà bị dùng lại thì thu hồi mọi phiên của người đó. Chi tiết ở mục "Đăng nhập" cuối `docs/api.md`. Số liệu là đề xuất, chủ quán chưa trả lời; đổi ở `authRules` trong `api/src/logic/rules.js`.

## Nhật ký làm việc
- 2026-12-01: đã có khung thư mục, app với các tính năng trên, máy chủ health; `flutter analyze` không lỗi.
- 2026-12-10: máy chủ có thực đơn, đăng nhập, đặt và xử lý đơn, lọc và sắp xếp, trang `/docs`; 49 bài kiểm tra tự động đạt. Cơ sở dữ liệu PostgreSQL đã có từ trước đó.
- Repo đã có commit trên nhánh `main`. Chỉ đẩy lên GitHub khi người dùng bảo; repo là công khai, không đưa bí mật hay thông tin cá nhân vào Git.
- Ghi nhật ký ở đâu, khi nào, theo mẫu nào: cần tôi bổ sung.
- Quy ước commit, nhánh và cách dùng `docs/adr/`, `docs/ban-giao/`: cần tôi bổ sung.
- Khi trả lời: dễ hiểu, nói trước mỗi bước làm gì, giải thích từ chuyên môn trong ngoặc.

## Điều cấm
- Không tính tiền, giảm giá hay điểm ở app.
- Không ghi bí mật (mật khẩu, khóa, token) vào mã; không đọc `.env`, `key.properties`, `*.jks`.
- Không sửa `app/android/` và `app/ios/` khi chưa hỏi.
- Không tự thêm gói (`flutter pub add`, `npm install <gói>`, sửa `pubspec.yaml`, `package.json`) khi chưa hỏi.
