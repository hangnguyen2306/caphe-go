# CàPhê Go

## Dự án là gì
- Ứng dụng đặt trước cho quán cà phê: “đặt trước, lấy liền”. App ở `app/`, máy chủ ở `api/`, tài liệu ở `docs/`.
- App hiện có: khung 4 tab (Trang chủ, Lịch sử, Điểm, Hồ sơ) và 12 màn theo `docs/dac-ta/man-hinh.md` (mỗi màn một file ở `app/lib/screens/`; chỉ Trang chủ có nội dung, các màn khác mới hiện tên màn), chế độ sáng và tối. Trang chủ lấy món thật từ `GET /api/v1/menu`: nút lọc theo nhóm, ô tìm tên, hiện hết món một lần, đủ 4 trạng thái (đang tải, có món, không tìm thấy, lỗi mạng); bấm món mở màn Chi tiết món. Chi tiết món lấy từ `GET /menu/{id}`: chọn size, đá, đường, số lượng, giá trên nút đổi theo (chỉ để xem), món tạm hết (404) thì khóa nút; bấm Thêm vào giỏ thì lưu vào giỏ. Giỏ hàng giữ trong máy (`app/lib/gio_hang.dart`, gắn với email đang đăng nhập; mỗi dòng: món, size, đá, đường, số lượng, không có giá), nút giỏ ở Trang chủ kèm số ly. Màn Giỏ hàng đổi số lượng 1–20, xóa món, nhập mã giảm giá; mọi số tiền lấy từ máy chủ qua xem trước tiền; nút Thanh toán mở màn Thanh toán (chỉ khi đã có giá). Màn Thanh toán: giờ lấy (hôm nay 6:30–21:00, sau bây giờ ≥ 10 phút, giờ Việt Nam), tiền mặt hoặc VietQR, ghi chú ≤ 200 ký tự; gửi `POST /orders` với một `Idempotency-Key` giữ nguyên tới khi thành công (đổi nội dung thì đổi mã), không gửi giá; đặt xong xóa giỏ, hiện mã đơn và nút "Theo dõi đơn". Màn Theo dõi đơn lấy từ `GET /orders/{id}`: mã đơn, trạng thái và các bước, món, giờ lấy, cách trả, tiền; đủ 4 trạng thái, kéo xuống để làm mới, làm mới mà mất mạng thì giữ dữ liệu cũ kèm "Chưa cập nhật". Thanh "Đơn đang làm" ở đầu Trang chủ: hỏi `GET /orders?status=` cho 4 trạng thái chưa xong, chỉ giữ đơn có giờ lấy hôm nay (giờ Việt Nam) vì máy chủ chưa có trạng thái "đã lấy"; lỗi thì ẩn thanh. Màn Theo dõi đơn tự cập nhật qua kênh WebSocket (`app/lib/api/kenh_bao_tin.dart`, chỉ khách): có tin thì đổi trạng thái ngay; mất kết nối hiện "Mất kết nối, đang nối lại…" và tự nối lại sau 1, 2, 4, 8, 15, 30 giây; 4401 thì đổi vé rồi nối lại; 4403/4400 thì thôi; rời màn thì ngắt. Chưa có: nút Hủy đơn, mã QR chuyển khoản. Ở bản debug, tab Hồ sơ có danh sách màn phụ để bấm thử (tạm, sẽ xóa). Thành phần dùng chung ở `app/lib/widgets/`. Màn Đăng nhập chạy thật: email, mã 6 số, nhớ đăng nhập (vé cất trong kho khóa của máy), Đăng xuất ở Hồ sơ; chưa đăng nhập thì mở màn Đăng nhập.
- App đã đặt được đơn (`POST /orders`); gọi `/menu`, `/menu/{id}`, `/orders/preview`, `POST /orders`, `GET /orders` (lọc trạng thái), `GET /orders/{id}` và 4 việc đăng nhập (xin mã, đăng nhập, đổi vé, đăng xuất). Form đặt trước tạm trước đây (không gửi đi đâu) đã bỏ khi Trang chủ lấy món thật. Địa chỉ quán trong app là giả.
- Nhân viên và chủ quán: tab chỉ có "Đơn của quán" và "Hồ sơ" (`app/lib/khung_chinh.dart`, theo `role` của vé; khách giữ 4 tab). Màn Đơn của quán (`app/lib/screens/don_cua_quan.dart`) lấy `GET /staff/orders?status=awaiting_accept,preparing,ready`, mỗi đơn có nút kế tiếp: "Nhận đơn" (`/accept`), "Báo xong" (`/ready`); Đã xong thì hết nút (chưa có trạng thái "Đã giao", cần đổi cơ sở dữ liệu, chờ quyết).
- Máy chủ thêm việc 13b (lọc đơn của quán theo trạng thái, ngăn bằng dấu phẩy; đơn Đã xong chỉ lấy giờ lấy hôm nay) và 14b (`POST /orders/{id}/ready`), mục cuối `docs/api.md`.
- Máy chủ đã làm 16 việc: thực đơn (có lọc, sắp xếp), xem một món (`GET /menu/{id}`), xem trước tiền và mã giảm giá (`POST /orders/preview`), ghi chú đơn (`note`, tối đa 200 ký tự), đăng nhập bằng mã 6 số gửi qua email, đặt, xem, hủy, nhận đơn, đặt lại, kênh báo tin trực tiếp WebSocket `ws://.../api/v1/live` (vé gửi ở tin đầu tiên; chỉ chủ đơn nhận tin đổi trạng thái; nối lại có ngay trạng thái hiện tại; mục "Báo tin trực tiếp" cuối `docs/api.md`; danh sách người nghe trong bộ nhớ một tiến trình), trang `/docs` (xem `docs/api.md`, `api/openapi.yaml`). App dùng kênh này ở màn Theo dõi đơn. **Chưa làm:** xóa tài khoản (chờ quyết), xem điểm, việc của chủ quán, tự hủy đơn VietQR quá 15 phút, thử gửi email với dịch vụ thật (mới thử với máy chủ SMTP giả).
- Một quán, chỉ bán mang đi, mở 6:30–21:00; người dùng: khách, nhân viên quầy, chủ quán. Không giao hàng, không nhiều chi nhánh.
- Nghiệp vụ: `docs/dac-ta/nghiep-vu.md`. Làm API hay màn hình nào thì đọc việc tương ứng trong `docs/use-case.md`. Thứ tự làm tính năng: cần tôi bổ sung.

## Công nghệ
- App: Flutter (Dart SDK ^3.14.0), Material 3 qua gói `material_ui`, gói `http`, `web_socket_channel` (kênh báo tin trực tiếp), `flutter_secure_storage` (cất vé đăng nhập); mã tổ chức `vn.eduzy`.
- Nền tảng đã tạo: Android, iOS, web. Mới chạy thử trên máy ảo Android; web và iOS chưa kiểm tra.
- Máy chủ: Node.js 22 (`package.json` yêu cầu ≥ 22.9), Express 5, ES module; gói `pg` (nối PostgreSQL), `swagger-ui-express` (trang `/docs`), `ws` (kênh WebSocket, `api/src/http/live.js`).
- Cơ sở dữ liệu: PostgreSQL 16 trong Docker Compose (`docker-compose.yml`), 12 bảng ở `api/db/schema.sql`; máy chủ nối bằng tài khoản `app_api` (quyền ở `api/db/quyen.sql`), không dùng tài khoản quản trị.
- Công nghệ đã chốt (Flutter, Node.js/Express, PostgreSQL 16, Docker Compose): xem `docs/adr/001-chon-cong-nghe.md`; không tự đề xuất thay thế.
- Sơ đồ các khối: `docs/kien-truc.md`. Nơi triển khai: cần tôi bổ sung.

## Lệnh hay dùng
- Trong `app/`: `flutter run --dart-define-from-file=env/dev.json` (máy ảo: thêm `-d emulator-5554`), `flutter analyze`, `dart format lib test`. Bản phát hành: `--dart-define-from-file=env/prod.json` (còn trống, điền ở bài 7.4; phải https). Xem `app/env/README.md`; không để bí mật trong `app/env`.
- Máy này: nếu không nhận `flutter`, dùng `$env:USERPROFILE\develop\flutter\bin\flutter.bat` (PowerShell).
- Cơ sở dữ liệu: ở thư mục gốc `docker compose up -d`. Nạp lại dữ liệu mẫu: xem `README.md`.
- Trong `api/`: `npm install`, `npm run dev` (cổng 3000). Cần `api/.env`: danh sách đủ biến và chú thích ở `api/.env.example` (bắt buộc `DATABASE_URL`, `AUTH_SECRET`; khi `NODE_ENV=production` thêm `SMTP_HOST`, `MAIL_FROM`). Server kiểm lúc khởi động (`findConfigProblems` ở `api/src/config.js`): thiếu hay sai thì in hết lỗi (không in giá trị) rồi dừng. Lúc phát triển chạy thêm `node tools/dev-inbox.js` ở một cửa sổ khác: mã 6 số hiện ở đó, **không bao giờ ghi vào nhật ký server**. Trang thử API: `http://127.0.0.1:3000/docs`.
- Đổi địa chỉ máy chủ: sửa `API_BASE_URL` trong `app/env/*.json` (đọc lúc build). Bản debug không kèm file thì dùng địa chỉ máy ảo; bản phát hành thiếu hoặc dùng http thì app mở màn báo lỗi cấu hình.
- Image Docker của API (Node 22, chạy bằng user `node`, HEALTHCHECK gọi `/api/v1/health`): trong `api/` chạy `docker build -t caphego-api .`, chạy bằng `docker run -p 3000:3000 --env-file .env caphego-api` (bí mật truyền lúc chạy; `.dockerignore` chặn `.env`, `tests`, `node_modules`...). Trong container, `DATABASE_URL` không được trỏ `localhost`. Server bắt SIGTERM/SIGINT để tắt gọn (`docker stop` < 1 giây).
- Kiểm thử máy chủ (chưa có lệnh `npm test`): trong `api/` chạy `node --env-file=.env --test tests/config.test.js tests/logic.test.js tests/auth.test.js tests/query.test.js tests/menu-filter.test.js tests/pagination.test.js tests/orders-paging.test.js tests/auth-flow.test.js tests/roles.test.js tests/menu-detail.test.js tests/order-preview.test.js tests/order-note.test.js tests/live.test.js tests/counter.test.js`.
- Kiểm thử app: trong `app/` chạy `flutter test` (127 bài ở `app/test/`: cấu hình build, lớp gọi máy chủ và đổi vé, định dạng giá, luật giờ lấy, giỏ hàng trong máy, màn Trang chủ, Chi tiết món, Giỏ hàng, Thanh toán, Theo dõi đơn, Đơn của quán, tab theo vai trò với máy chủ giả, và vài bài dùng trả lời thật của máy chủ).

## Quy ước mã
- Tên file, thư mục: chữ thường, tiếng Anh hoặc tiếng Việt không dấu. Dart: `dart format`, luật `flutter_lints`.
- Mã hiện đặt tên tiếng Việt không dấu (`MonAn`, `_kiemTraHoTen`), chú thích tiếng Việt có dấu.
- Màu (kể cả màu chủ `mauChu` #C2410C) và cỡ chữ chỉ khai báo ở `app/lib/theme.dart`; chỗ khác lấy từ `Theme.of(context)` hoặc `context.mauQuan`. Giá hiện bằng `dinhDangGia` (`29.000 đ`). Địa chỉ máy chủ ở `app/lib/config.dart`.
- Lỗi nhập liệu hiện bằng `errorText` dưới ô, không dùng hộp thoại; giao diện không được tràn ở rộng 360.
- Máy chủ chia ba phần trong `api/src/`: `http/` (nhận và kiểm dữ liệu), `logic/` (tính toán, luật của quán), `data/` (đọc ghi cơ sở dữ liệu). Tên hàm, tên trường, mã lỗi bằng tiếng Anh; chú thích tiếng Việt có dấu. Câu SQL luôn dùng tham số, không ghép chuỗi.
- App gọi máy chủ chỉ qua `ApiClient` (`app/lib/api/`): tự đính vé, gặp 401 thì đổi vé một lần rồi gọi lại; lỗi là `ApiLoi` mang câu tiếng Việt của máy chủ. Phiên đăng nhập ở `app/lib/phien.dart` (`PhienScope.cua(context)`).
- Mã giảm giá: nhập sai quá 10 lần / 15 phút (mỗi khách) thì bị khóa; chỉ đếm lần sai. Số liệu là đề xuất, đổi ở `voucherRules` trong `api/src/logic/rules.js`. Xem trước tiền không giữ lượt voucher.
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
