# API CàPhê Go: các việc app nhờ server làm

Đã duyệt ngày 2026-12-10. **Chưa có mã**: máy chủ hiện chỉ có `GET /api/v1/health`. Dựa trên [use-case.md](use-case.md) và [erd.md](erd.md).

Chữ **cần hỏi chủ quán** là chỗ chưa có thông tin, không đoán.

## Khuôn chung

| | Khuôn |
|---|---|
| Địa chỉ | Mọi địa chỉ bắt đầu bằng `/api/v1` |
| Thành công | `{"data": ...}` |
| Lỗi | `{"error": {"code": "MA_LOI", "message": "Câu tiếng Việt cho khách đọc"}}`. Lỗi ở từng ô thì thêm `"fields": {"email": "Email không đúng dạng"}` |
| Mã lỗi (`code`) | Chữ in hoa nối gạch dưới, để app nhận ra lỗi nào; câu tiếng Việt để hiện cho khách |
| Đăng nhập | Việc cần đăng nhập gửi kèm thẻ đăng nhập (header `Authorization`) |
| Tên trường | Giống tên cột trong `erd.md`. Tiền là số nguyên đồng, giờ có múi giờ |
| Tiền | Server tính. App không gửi giá, chỉ hiển thị số server trả về |
| Danh sách | Trả đầy đủ một lần. Chưa chia trang (không có `page`, `limit`, `meta`), để bài 5.3 |
| Đơn người khác | Khách xem hay hủy đơn không phải của mình nhận "không tìm thấy" (404) |

**Lỗi chung cho mọi việc cần đăng nhập:**

| Mã | Khi nào | Lời báo |
|---|---|---|
| `UNAUTHENTICATED` | Chưa đăng nhập hoặc thẻ hết hạn | "Bạn cần đăng nhập lại." |
| `FORBIDDEN` | Sai vai trò | "Bạn không có quyền làm việc này." |
| `VALIDATION_FAILED` | Thiếu hoặc sai dữ liệu gửi lên | Lời báo theo từng ô trong `fields` |
| `SERVER_ERROR` | Lỗi phía máy chủ | "Máy chủ đang gặp sự cố, thử lại sau." |

## 1. Đăng nhập và tài khoản

| # | Việc | Địa chỉ | Ai | App gửi lên | Server trả về | Lỗi riêng |
|---|---|---|---|---|---|---|
| 1 | Gửi mã 6 số qua email (use case 1) | `POST /api/v1/auth/otp` | Ai cũng gọi được | `email` | `{sent: true}` | `INVALID_EMAIL`: email sai dạng. `OTP_TOO_MANY`: gửi quá dày (giới hạn: cần hỏi chủ quán) |
| 2 | Đăng nhập bằng mã | `POST /api/v1/auth/login` | Ai cũng gọi được | `email`, `code` | `access_token`, `refresh_token`, `user` (`id`, `email`, `role`). Email mới thì tạo tài khoản (đề xuất) | `OTP_WRONG`: sai mã. `OTP_EXPIRED`: hết hạn. `OTP_LOCKED`: sai quá nhiều lần (hạn và số lần: cần hỏi chủ quán) |
| 3 | Làm mới thẻ đăng nhập | `POST /api/v1/auth/refresh` | Đã có thẻ | `refresh_token` | Thẻ mới | `REFRESH_INVALID`: thẻ sai, hết hạn hoặc đã thu hồi, phải nhập mã lại |
| 4 | Đăng xuất | `POST /api/v1/auth/logout` | Mọi người đã đăng nhập | `refresh_token` | `{}` | Bấm hai lần vẫn thành công |
| 5 | Xóa tài khoản (use case 2) | `DELETE /api/v1/me` | Khách | `code` (mã 6 số mới xin ở việc 1, đề xuất) | `{deleted: true}` | `OTP_WRONG`, `OTP_EXPIRED`. `HAS_OPEN_ORDERS`: còn đơn chưa lấy (cần hỏi chủ quán). Gọi lần hai vẫn báo thành công |

## 2. Thực đơn

| # | Việc | Địa chỉ | Ai | App gửi lên | Server trả về | Lỗi riêng |
|---|---|---|---|---|---|---|
| 6 | Xem thực đơn (use case 3) | `GET /api/v1/menu` | Khách; chưa đăng nhập xem được không: cần hỏi chủ quán, đề xuất cho xem | Không gì | Danh sách nhóm, mỗi nhóm có các món đang bán. Mỗi món: `id`, `name`, `description`, `base_price`, `image_url`, và `options` chia theo size, đá, đường (kèm `extra_price`). Món ẩn thì không có. Kèm các luật của quán: giờ mở cửa, tối thiểu 10 phút, tối đa 20 ly | Chỉ lỗi chung |
| 7 | Đặt lại đơn cũ: hỏi món nào còn bán (use case 8) | `GET /api/v1/orders/{id}/reorder` | Khách (đơn của mình) | Không gì | `available`: các dòng còn bán, tùy chọn cũ, **giá hiện tại**. `unavailable`: tên món không còn, kèm lý do. Không tạo đơn | `ORDER_NOT_FOUND`. Đơn đã hủy có đặt lại được không: cần hỏi chủ quán |

## 3. Đơn của khách

| # | Việc | Địa chỉ | Ai | App gửi lên | Server trả về | Lỗi riêng |
|---|---|---|---|---|---|---|
| 8 | Đặt đơn mang đi (use case 5) | `POST /api/v1/orders` | Khách | `request_id`, `pickup_at`, `payment_method` (`cash` hoặc `vietqr`), `voucher_code` (nếu có), `items`: mỗi dòng `product_id`, `size`, `ice`, `sugar`, `quantity`. **Không có giá nào** | Tạo mới: 201. Gửi lại cùng `request_id`: 200 và trả đơn cũ. Đơn gồm `id`, `order_code`, `status`, `items` (tên, tùy chọn, `unit_price`, `quantity`, `line_amount`), `subtotal_amount`, `discount_amount`, `total_amount`, `pickup_at`, `payment_method`, `payment_deadline_at` (chỉ VietQR) | `EMPTY_CART`: giỏ trống. `QUANTITY_INVALID`: ngoài 1–20. `PRODUCT_UNAVAILABLE`: có món hết hoặc ẩn, kèm tên món, không tạo đơn nào. `OPTION_INVALID`: tùy chọn không có. `PICKUP_OUTSIDE_HOURS`: ngoài 6:30–21:00. `PICKUP_TOO_SOON`: sớm hơn 10 phút. `VOUCHER_INVALID`: voucher sai, hết hạn hoặc hết lượt (chi tiết: cần hỏi chủ quán). `REQUEST_ID_REUSED`: cùng `request_id` nhưng nội dung khác |
| 9 | Xem danh sách đơn của tôi (use case 7) | `GET /api/v1/orders` | Khách | Không gì | **Toàn bộ** đơn của khách, mới nhất trước. Mỗi đơn có `id`, `order_code`, `status`, `total_amount`, `pickup_at`, `created_at`. App tự chia "đang xử lý" và "lịch sử" theo `status` | Chỉ lỗi chung |
| 10 | Xem chi tiết một đơn | `GET /api/v1/orders/{id}` | Khách (đơn của mình); nhân viên và chủ quán xem được mọi đơn | Không gì | Đầy đủ như việc 8, thêm `cancel_reason`, `cancelled_at`, `accepted_at` | `ORDER_NOT_FOUND` |
| 11 | Hủy đơn (use case 6) | `POST /api/v1/orders/{id}/cancel` | Khách (đơn của mình). Quầy có được hủy không: cần hỏi chủ quán | Không gì | Đơn với `status: cancelled`, `cancel_reason: customer`. Hủy lại đơn đã hủy: vẫn 200, trả đơn đó | `ORDER_NOT_FOUND`. `ORDER_ALREADY_PREPARING`: "Quán đã bắt đầu pha, không hủy được". `ORDER_CANCELLED_TIMEOUT`: đơn đã bị tự hủy vì quá 15 phút |
| 12 | Xem điểm (use case 9) | `GET /api/v1/me/points` | Khách | Không gì | `{points: 120}`; chưa có điểm thì 0 | Chỉ lỗi chung |

## 4. Quầy (nhân viên; chủ quán cũng làm được)

| # | Việc | Địa chỉ | Ai | App gửi lên | Server trả về | Lỗi riêng |
|---|---|---|---|---|---|---|
| 13 | Xem đơn chờ nhận (use case 10) | `GET /api/v1/staff/orders` | Nhân viên, chủ quán | Không gì | Các đơn `awaiting_accept`, xếp theo `pickup_at`, đủ món và tùy chọn. Đơn VietQR chưa trả chưa hiện | Chỉ lỗi chung |
| 14 | Nhận đơn | `POST /api/v1/orders/{id}/accept` | Nhân viên, chủ quán | Không gì | Đơn với `status: preparing`, `accepted_at` | `ORDER_NOT_FOUND`. `ORDER_CANCELLED`: "Đơn đã bị hủy". `ORDER_ALREADY_ACCEPTED`: "Đã có người nhận" (bấm lại hay hai người cùng bấm đều ra lỗi này; đơn không nhận hai lần). `ORDER_NOT_READY`: đơn VietQR chưa trả tiền |

## 5. Chủ quán

| # | Việc | Địa chỉ | Ai | App gửi lên | Server trả về | Lỗi riêng |
|---|---|---|---|---|---|---|
| 15 | Xem thực đơn để quản lý (use case 11) | `GET /api/v1/owner/products` | Chủ quán | Không gì | Mọi món kể cả món ẩn, kèm `is_visible` và danh sách nhóm để chọn | Chỉ lỗi chung |
| 16 | Thêm món | `POST /api/v1/owner/products` | Chủ quán | `category_id`, `name`, `description`, `base_price`, `image_url`, `options` (size, đá, đường, `extra_price`) | Món vừa tạo | `PRICE_INVALID`: giá không phải số hoặc ≤ 0. `CATEGORY_NOT_FOUND`. `NAME_REQUIRED` |
| 17 | Sửa món, đổi giá, tạm ẩn | `PATCH /api/v1/owner/products/{id}` | Chủ quán | Chỉ các trường muốn đổi, ví dụ `base_price`, `is_visible` | Món sau khi sửa. Đơn cũ giữ giá cũ | `PRICE_INVALID`, `PRODUCT_NOT_FOUND`. Hai người sửa cùng lúc: cần hỏi chủ quán |
| 18 | Xem danh sách voucher | `GET /api/v1/owner/vouchers` | Chủ quán | Không gì | Toàn bộ voucher kèm số lần đã dùng (đề xuất, use case chưa nói rõ) | Chỉ lỗi chung |
| 19 | Tạo voucher (use case 12) | `POST /api/v1/owner/vouchers` | Chủ quán | `voucher_code`, `discount_type`, `discount_value`, `starts_at`, `ends_at`, `max_uses` (các trường này cần hỏi chủ quán) | Voucher vừa tạo | `VOUCHER_CODE_TAKEN`: trùng mã. `VOUCHER_INVALID`: thiếu hoặc sai thông tin, ghi rõ ô nào. Bấm lưu hai lần: lần hai báo trùng mã, không tạo hai voucher |
| 20 | Xem báo cáo ngày (use case 13) | `GET /api/v1/owner/reports/daily?date=2026-12-10` | Chủ quán | `date` theo giờ Việt Nam, bỏ trống là hôm nay | Các con số của ngày đó; ngày không có đơn thì toàn số 0 (số nào, đơn hủy có tính không: cần hỏi chủ quán) | `DATE_INVALID`: ngày sai dạng |

## Không phải địa chỉ để app gọi

- **Tự hủy đơn VietQR quá 15 phút (use case 14):** việc server tự chạy, không có địa chỉ.
- **Đã có sẵn:** `GET /api/v1/health`.
- **Chưa làm (mục "Để sau" của use case):** báo đơn xong, "đã lấy", xác nhận đã nhận tiền chuyển khoản, đăng ký thông báo đẩy, xem tổng tiền trước khi đặt, hoàn tiền.

## Điểm cần nhớ khi làm

1. **Nhận đơn bấm lần hai** báo `ORDER_ALREADY_ACCEPTED` cả khi đúng người đó bấm lại, vì bảng `orders` không ghi ai đã nhận. Muốn phân biệt thì phải thêm cột (một migration).
2. **Xóa tài khoản (việc 5) mâu thuẫn với cơ sở dữ liệu:** `schema.sql` không cho xóa khách còn đơn (RESTRICT), còn nghiệp vụ chốt khách tự xóa được. Đề xuất: server bỏ tên và email của khách thay vì xóa dòng. **Chưa quyết**, cần chủ dự án chốt trước khi làm việc 5.
3. **`erd.md` chưa khớp `schema.sql`** (`orders.user_id` có thể trống, 6 trạng thái). Việc 8 và 9 theo `schema.sql`.
4. **Đường dẫn:** `/owner/...` cho việc của chủ quán, `/staff/...` cho quầy, việc dùng chung như `/orders/{id}/accept` để ở `/orders`.

## Lọc và sắp xếp

Đã làm ngày 2026-12-10, cho hai việc có danh sách: xem thực đơn (việc 6) và danh sách đơn của tôi (việc 9). Danh sách vẫn trả đầy đủ một lần, **chưa chia trang** (không có `page`, `limit`, `meta`).

**Cách gửi:** thêm vào địa chỉ, ví dụ `GET /api/v1/menu?category_id=2&sort=price`.

**Chỉ nhận đúng những cách dưới đây.** Tên lạ hoặc giá trị lạ đều bị từ chối. Mọi giá trị đi vào câu SQL đều là tham số, không ghép chuỗi.

### Xem thực đơn: `GET /api/v1/menu`

| Tên | Giá trị | Ý nghĩa |
|---|---|---|
| `category_id` | Số nguyên dương | Chỉ lấy món của nhóm này. Nhóm không có thật thì trả danh sách nhóm rỗng, không báo lỗi |
| `q` | Chữ, tối đa 100 ký tự | Tìm theo tên món, không phân biệt chữ hoa thường, khớp một phần tên. Để trống thì coi như không tìm. Chưa bỏ dấu: gõ `dau` không ra "dâu" |
| `sort` | `price` hoặc `name` | Sắp xếp món theo giá hoặc theo tên. Không gửi thì giữ thứ tự của quán |
| `order` | `asc` (mặc định) hoặc `desc` | Chiều sắp xếp. Chỉ dùng được khi có `sort` |

- Các cách này dùng chung được, ví dụ `?category_id=2&q=trà&sort=price&order=desc`.
- **Sắp xếp chỉ đổi thứ tự món trong từng nhóm.** Các nhóm vẫn theo thứ tự của quán.
- Nhóm nào không còn món khớp thì không hiện.
- Không gửi gì thì kết quả như trước.

### Danh sách đơn của tôi: `GET /api/v1/orders`

| Tên | Giá trị | Ý nghĩa |
|---|---|---|
| `status` | `awaiting_payment`, `awaiting_accept`, `preparing`, `ready` hoặc `cancelled` | Chỉ lấy đơn ở trạng thái này. Không gửi thì lấy mọi trạng thái |
| `sort` | `newest` (mặc định) hoặc `oldest` | Đơn mới nhất trước, hoặc cũ nhất trước, theo giờ đặt |

Ví dụ: `?status=cancelled&sort=oldest`.

### Lỗi

Gửi tên lạ, giá trị lạ, hoặc gửi một tên hai lần thì trả 400, theo khuôn lỗi chung, với `code` là `VALIDATION_FAILED` và từng ô sai ở `fields`:

```json
{"error": {"code": "VALIDATION_FAILED",
           "message": "Cách lọc hoặc sắp xếp chưa đúng, bạn kiểm tra lại nhé.",
           "fields": {"sort": "Giá trị chưa đúng. Chỉ nhận: price, name."}}}
```

| Gửi | Lời báo ở `fields` |
|---|---|
| `?sort=color` (cột lạ) | `sort`: "Giá trị chưa đúng. Chỉ nhận: price, name." |
| `?color=red` (tên lạ) | `color`: "Không có cách lọc hoặc sắp xếp này. Chỉ nhận: category_id, q, sort, order." |
| `?category_id=abc` | `category_id`: "Phải là một số nguyên dương." |
| `?order=desc` mà không có `sort` | `order`: "order cần đi kèm sort (price hoặc name)." |
| `?status=done` (ở `/orders`) | `status`: "Giá trị chưa đúng. Chỉ nhận: awaiting_payment, awaiting_accept, preparing, ready, cancelled." |
| `?sort=total_amount` (ở `/orders`) | `sort`: "Giá trị chưa đúng. Chỉ nhận: newest, oldest." |

Nhiều ô sai cùng lúc thì báo hết, mỗi ô một câu.

## Phân trang

Đã làm ngày 2026-12-10, **chỉ cho danh sách đơn của tôi** (`GET /api/v1/orders`, việc 9). Mục này thay phần "chưa chia trang" ở trên cho riêng việc đó. Thực đơn chỉ có khoảng 20 món nên vẫn trả đầy đủ một lần và **không** nhận `page`, `limit`. Danh sách đơn chờ nhận của quầy (việc 13) chưa chia trang.

### Gửi gì

| Tên | Giá trị | Ý nghĩa |
|---|---|---|
| `page` | Số nguyên từ 1 đến 1.000.000 | Trang cần lấy. Mặc định 1 |
| `limit` | Số nguyên từ 1 đến 100 | Số đơn mỗi trang. Mặc định **20**, tối đa **100** |

Dùng chung được với `status` và `sort` (xem mục "Lọc và sắp xếp"), ví dụ `?status=cancelled&sort=oldest&page=2&limit=10`. Đơn xếp theo giờ đặt, hai đơn cùng giờ thì xếp tiếp theo số đơn, nên thứ tự cố định và đi hết các trang không trùng, không sót.

### Trả gì

`data` vẫn là danh sách đơn của trang đó. Thêm `meta`:

```json
{"data": [ ... 3 đơn ... ],
 "meta": {"page": 2, "limit": 3, "total": 8, "total_pages": 3, "has_next": true}}
```

| Trường | Ý nghĩa |
|---|---|
| `page` | Đang ở trang mấy |
| `limit` | Mỗi trang bao nhiêu đơn |
| `total` | Tổng số đơn **sau khi lọc** (lọc `status=cancelled` thì chỉ đếm đơn đã hủy) |
| `total_pages` | Tổng số trang (0 nếu không có đơn nào) |
| `has_next` | `true` nếu còn trang sau |

- Xin trang quá cuối vẫn trả 200: `data` rỗng, `has_next: false`, `total` vẫn đúng.
- Không có đơn nào thì `data` rỗng, `total: 0`, `total_pages: 0`.
- Tổng và trang được đọc cùng một lúc, nên khớp nhau dù có đơn mới chen vào giữa.

### Lỗi

Sai thì trả 400, theo khuôn lỗi chung, `code` là `VALIDATION_FAILED`, ô sai ở `fields`:

| Gửi | Lời báo ở `fields` |
|---|---|
| `?limit=101` (quá 100) | `limit`: "Mỗi trang tối đa 100 đơn, bạn xin ít hơn nhé." |
| `?limit=0`, `?limit=abc`, `?limit=1.5` | `limit`: "Số đơn mỗi trang phải là số nguyên từ 1 đến 100." |
| `?page=0`, `?page=-1`, `?page=abc` | `page`: "Số trang phải là số nguyên từ 1 trở lên." |
| `?page=1000001` | `page`: "Số trang quá lớn." |
| `?page=1&page=2` (gửi hai lần) | `page`: "Chỉ nhận một giá trị." |

## Đăng nhập

Đã làm ngày 2026-12-10 cho 4 việc đăng nhập (việc 1 đến 4). **Mục này thay các chi tiết tương ứng ở trên** khi hai bên khác nhau. Dùng các bảng `users`, `otp_codes`, `refresh_tokens` có sẵn.

Hai loại vé:

| Vé | Trường | Sống | Lưu ở server |
|---|---|---|---|
| Vé ngắn | `access_token` | **15 phút** | Không lưu. Gửi ở header `Authorization: Bearer <vé>` |
| Vé dài | `refresh_token` | **30 ngày** | Chỉ lưu **bản băm** (SHA-256), không lưu nguyên bản. Dùng một lần rồi đổi lấy cặp mới |

Mã 6 số cũng chỉ lưu bản băm (HMAC-SHA256 với khóa bí mật của máy chủ), nên ai đọc được cơ sở dữ liệu cũng không đọc ra mã.

### Xin mã: `POST /api/v1/auth/otp`

App gửi `{"email": "lan@example.com"}`. Mã 6 số sinh ngẫu nhiên, **sống 5 phút**, gửi tới email. Email viết hoa và thừa dấu cách được tự chuẩn hóa. Xin mã mới thì mã cũ không dùng được nữa.

**Luôn trả cùng một câu** (200), dù email sai dạng, đã có tài khoản hay chưa, để không ai dò được email nào có tài khoản:

```json
{"data": {"message": "Nếu email hợp lệ, mã đã được gửi."}}
```

(Việc này không còn trả `sent: true` hay lỗi `INVALID_EMAIL`.) Email gửi ở nền, nên gửi hỏng cũng không đổi câu trả lời.

**Giới hạn: mỗi email và mỗi IP chỉ được xin 5 lần trong 15 phút.** Lần thứ 6 trả 429, kèm header `Retry-After` (số giây phải chờ):

```json
{"error": {"code": "OTP_TOO_MANY",
           "message": "Bạn xin mã quá nhiều lần. Hãy thử lại sau 15 phút.",
           "retry_after_seconds": 899}}
```

- Đếm theo email nằm trong cơ sở dữ liệu (còn sau khi khởi động lại server). Đếm theo IP nằm trong bộ nhớ của server, tắt server là đếm lại từ đầu.
- IP là địa chỉ của kết nối, header `X-Forwarded-For` tự khai không được tin. Khi đặt server sau một máy chủ trung gian, cần cấu hình lại cách lấy IP.
- Lần xin bị từ chối không tạo mã. Lần xin với email sai dạng vẫn tính vào giới hạn theo IP.

### Xác nhận mã: `POST /api/v1/auth/login`

App gửi `{"email", "code"}`. Đúng mã thì tạo khách mới nếu email chưa có tài khoản, trả vé:

```json
{"data": {"access_token": "...", "refresh_token": "...", "expires_in": 900,
          "user": {"id": 3, "email": "lan@example.com", "role": "customer"}}}
```

| Tình huống | Trả về |
|---|---|
| Sai mã (lần 1 đến 4) | 400 `OTP_WRONG`: "Mã chưa đúng, bạn kiểm tra lại nhé." |
| **Sai lần thứ 5** | 429 `OTP_LOCKED`: "Bạn nhập sai quá nhiều lần, mã đã bị hủy. Hãy xin mã mới." Mã bị hủy: nhập đúng sau đó cũng không vào được |
| Mã quá 5 phút, đã dùng, hoặc chưa xin mã | 400 `OTP_EXPIRED`: "Mã đã hết hạn hoặc đã dùng rồi, bạn xin mã mới nhé." |
| Mã không phải 6 chữ số | 400 `VALIDATION_FAILED` |
| Email sai dạng | 400 `INVALID_EMAIL` |

### Đổi vé: `POST /api/v1/auth/refresh`

App gửi `{"refresh_token"}`. Mỗi lần đổi cấp **cặp vé mới** và **thu hồi vé dài cũ**.

**Vé dài đã thu hồi mà bị dùng lại** (dấu hiệu bị lộ vé) thì trả 401 `REFRESH_INVALID` và **thu hồi mọi phiên của người đó**, kể cả vé mới và vé ở máy khác; phải đăng nhập lại bằng mã. Phiên của người khác không bị ảnh hưởng. Vé hết hạn hoặc bịa chỉ trả 401, không thu hồi gì.

Vé ngắn đã cấp vẫn dùng được tới khi hết 15 phút, vì vé ngắn không lưu ở server.

### Đăng xuất: `POST /api/v1/auth/logout`

App gửi `{"refresh_token"}`. Vé dài bị thu hồi. Không cần vé ngắn, để đăng xuất được cả khi vé ngắn đã hết hạn. Bấm hai lần, hoặc vé lạ, vẫn trả 200 và **không** bị coi là "dùng lại vé", nên không thu hồi phiên khác.

### Việc cần đăng nhập

Thiếu vé ngắn, vé hết hạn, vé giả hoặc ký sai đều trả 401 `UNAUTHENTICATED`: "Bạn cần đăng nhập lại." Vai trò lấy từ cơ sở dữ liệu, không tin vai trò ghi trong vé.

### Cấu hình (biến môi trường, mẫu ở `api/.env.example`)

| Biến | Dùng cho |
|---|---|
| `AUTH_SECRET` | Khóa ký vé ngắn và băm mã 6 số. Ít nhất 32 ký tự ngẫu nhiên, giữ bí mật |
| `SMTP_HOST`, `SMTP_PORT`, `SMTP_SECURE`, `SMTP_USER`, `SMTP_PASS`, `MAIL_FROM` | Gửi email. `SMTP_SECURE=true` cho cổng 465; để trống cho cổng 587 (tự nâng cấp STARTTLS). Không mã hóa thì chỉ gửi tới máy này |

**Không ghi mã 6 số, vé hay mật khẩu vào nhật ký.** Lúc phát triển, chạy `node tools/dev-inbox.js` ở một cửa sổ riêng: nó nhận email do server gửi và in ra cửa sổ đó (đặt `SMTP_HOST=127.0.0.1`, `SMTP_PORT=2525`).

### Tự kiểm tra bản băm

File `docs/du-lieu/kiem-ma-bam.sql` chỉ đọc: đếm dòng không phải bản băm 64 ký tự trong `otp_codes` và `refresh_tokens` (phải bằng 0) và cho xem 10 dòng mới nhất mỗi bảng.

## Phân quyền

Ba vai trò: **khách** (`customer`), **nhân viên** (`staff`), **chủ quán** (`owner`). Mục này chỉ ghi lại quy tắc đã chạy; các mục trên không đổi.

**Vai trò lấy từ đâu.** Thẻ đăng nhập chỉ dùng để biết *ai* đang gọi (số tài khoản). Mỗi lần gọi, máy chủ tra vai trò của tài khoản đó trong cơ sở dữ liệu. Vai trò nằm trong thẻ, trong header hay trong nội dung app gửi lên đều **bị bỏ qua**. Đổi vai trò hay xóa tài khoản có hiệu lực ngay, không phải chờ thẻ hết hạn.

**Hai loại từ chối.**

| Mã | Mã lỗi | Khi nào | Lời báo |
|---|---|---|---|
| 401 | `UNAUTHENTICATED` | Không có thẻ, thẻ sai chữ ký, hết hạn, hoặc tài khoản không còn | "Bạn cần đăng nhập lại." |
| 403 | `FORBIDDEN` | Đã đăng nhập nhưng sai vai trò | "Bạn không có quyền làm việc này." |
| 404 | `ORDER_NOT_FOUND` | Khách đụng đơn của người khác (xem, hủy, hỏi đặt lại). Trả lời y hệt đơn không có thật, để không lộ đơn có tồn tại | "Không tìm thấy đơn này." |

**Bảng quyền.** ✅ được, ⛔ 403, 🔍 chỉ đơn của mình (đơn người khác: 404), ➖ chưa có mã.

| # | Việc | Chưa đăng nhập | Khách | Nhân viên | Chủ quán |
|---|---|---|---|---|---|
| 1, 2 | Xin mã, đăng nhập | ✅ | ✅ | ✅ | ✅ |
| 3, 4 | Làm mới thẻ, đăng xuất | cần thẻ dài | ✅ | ✅ | ✅ |
| 5 | Xóa tài khoản | 401 | ➖ | ⛔ | ⛔ |
| 6 | Xem thực đơn | ✅ | ✅ | ✅ | ✅ |
| 7 | Hỏi đặt lại đơn cũ | 401 | 🔍 | ⛔ | ⛔ |
| 8 | Đặt đơn | 401 | ✅ | ⛔ | ⛔ |
| 9 | Danh sách đơn của tôi | 401 | 🔍 | ⛔ | ⛔ |
| 10 | Chi tiết một đơn | 401 | 🔍 | ✅ mọi đơn | ✅ mọi đơn |
| 11 | Hủy đơn | 401 | 🔍 | ⛔ | ⛔ |
| 12 | Xem điểm | 401 | ➖ | ⛔ | ⛔ |
| 13, 14 | Đơn chờ nhận, nhận đơn | 401 | ⛔ | ✅ | ✅ |
| 15–20 | Việc của chủ quán | 401 | ➖ ⛔ | ➖ ⛔ | ➖ ✅ |

Chốt tạm, chờ chủ quán xác nhận: nhân viên và chủ quán **không** đặt, hủy hay xem danh sách đơn hộ khách; quầy **chưa** được hủy đơn (xem việc 11); thực đơn cho xem khi chưa đăng nhập.

Bài kiểm tra: `api/tests/roles.test.js` (khách Lan, khách Bảo, nhân viên).

## Xem một món

Đã làm ngày 2026-12-15. Việc **6a**, đi kèm việc 6 "Xem thực đơn". Dùng cho màn Chi tiết món: tải lại một món cho mới nhất, kèm đủ tùy chọn.

| | |
|---|---|
| Địa chỉ | `GET /api/v1/menu/{id}` |
| Ai gọi được | Ai cũng gọi được, không cần đăng nhập (giống việc 6) |
| App gửi lên | Chỉ số món trong địa chỉ. Không có tham số nào khác (lọc và sắp xếp của việc 6 không áp dụng ở đây) |

Món xem được theo **cùng luật "còn bán" với thực đơn**: món bật `is_visible` **và** nhóm bật `is_active`; tùy chọn chỉ có khi còn bán (`is_available`).

**Trả về (200):**

```json
{"data": {"id": 4, "name": "Cà phê sữa đá", "description": "Cà phê phin pha sữa đặc.",
          "base_price": 29000, "image_url": null,
          "category": {"id": 1, "name": "Cà phê"},
          "options": {"size": [{"id": 25, "name": "M", "extra_price": 0}, {"id": 26, "name": "L", "extra_price": 10000}],
                      "ice": [...], "sugar": [...]},
          "rules": {"open_time": "06:30", "close_time": "21:00", "min_quantity": 1, "max_quantity": 20, "...": "..."}}}
```

Dạng món và `options` giống hệt trong thực đơn; thêm `category` và `rules` (số lượng 1 đến 20, giờ mở cửa...) để app không ghi cứng. Nhóm không có tùy chọn thì mảng rỗng. Giá và phụ thu (`extra_price`) chỉ để **hiển thị**; tiền thật vẫn do máy chủ tính khi đặt đơn.

**Lỗi riêng:**

| Mã | Khi nào | Lời báo |
|---|---|---|
| 404 `PRODUCT_NOT_FOUND` | Món không có thật, **bị ẩn (tạm hết)**, nhóm đã tắt, hoặc số món sai dạng (chữ, số âm, số quá lớn) | "Món này tạm hết hoặc không còn bán." |

- Mọi trường hợp trên trả **cùng một câu** y hệt nhau, để không ai dò được món ẩn nào có thật.
- Cơ sở dữ liệu chỉ có một cờ `is_visible` (công tắc "Tạm ẩn" của chủ quán), chưa có cờ "hết hàng" riêng. Nên "tạm hết" và "ẩn" là một. Có cần phân biệt hai việc này không: cần hỏi chủ quán.
- Mã `PRODUCT_NOT_FOUND` cũng là mã đã ghi cho việc 17 (chủ quán sửa món).
- Món đã mở ở màn Chi tiết mà sau đó bị ẩn: lần tải lại sẽ nhận 404 này, màn hiện "Món tạm hết".

## Xem trước tiền

Đã làm ngày 2026-12-15. Việc **8a**, đi kèm việc 8 "Đặt đơn". Dùng cho màn Giỏ hàng: hỏi máy chủ giá từng dòng, tạm tính, số tiền giảm của mã giảm giá và tổng, **trước khi** đặt đơn. App không tự cộng trừ tiền.

| | |
|---|---|
| Địa chỉ | `POST /api/v1/orders/preview` |
| Ai gọi được | Khách đã đăng nhập (giống việc 8). Nhân viên và chủ quán bị 403 |
| App gửi lên | `items`: mỗi dòng `product_id`, `size`, `ice`, `sugar` (tên lựa chọn, đúng như trong thực đơn), `quantity` (1 đến 20); và `voucher_code` (nếu có, không phân biệt chữ hoa thường). **Không có giá nào**; trường giá nếu gửi kèm bị bỏ qua. Không cần giờ lấy, cách trả hay `Idempotency-Key` |

Máy chủ tính thử bằng **đúng các hàm tính tiền của việc 8** (giá món theo thực đơn, phụ thu, kiểm món còn bán và tùy chọn, kiểm voucher). **Không tạo đơn, không khóa dòng và không giữ lượt của voucher.** Mỗi lần gọi là một lần tính mới, nên giá luôn là giá hiện tại của thực đơn.

**Trả về (200):**

```json
{"data": {"items": [{"product_id": 4, "product_name": "Cà phê sữa đá", "size_name": "L", "ice_name": "Ít đá",
                     "sugar_name": "50%", "unit_price": 39000, "quantity": 2, "line_amount": 78000}],
          "voucher_code": "GIAM20K",
          "subtotal_amount": 78000, "discount_amount": 20000, "total_amount": 58000}}
```

Tên trường các dòng giống đơn đã đặt ở việc 8. `voucher_code` là `null` khi không dùng mã, và là cách viết trong cơ sở dữ liệu dù khách gõ chữ thường. Giảm theo tiền không vượt tạm tính; giảm theo phần trăm làm tròn **xuống** đồng.

**Lỗi riêng** (dùng lại mã và câu của việc 8):

| Mã | Khi nào | Ví dụ lời báo |
|---|---|---|
| 409 `VOUCHER_INVALID` | Mã sai, ngừng áp dụng, chưa đến ngày, hết hạn, hết lượt | "Mã giảm giá đã hết hạn." |
| 409 `PRODUCT_UNAVAILABLE` | Có món hết hoặc ẩn; kèm `products` (số món và tên) | "Món đã hết hoặc không còn bán: ..." |
| 400 `OPTION_INVALID` | Size, đá, đường không có cho món đó | |
| 400 `EMPTY_CART`, `QUANTITY_INVALID` | Giỏ trống; số lượng ngoài 1 đến 20 | |
| 400 `VALIDATION_FAILED` | Dữ liệu gửi lên sai dạng | |
| 429 `VOUCHER_TOO_MANY` | Nhập sai mã quá nhiều lần; kèm header `Retry-After` và `retry_after_seconds` | "Bạn nhập sai mã giảm giá quá nhiều lần. Hãy thử lại sau 15 phút." |

**Giới hạn thử mã:** mỗi khách chỉ được nhập **sai 10 lần trong 15 phút**; lần thứ 11 trả 429. Số liệu là đề xuất, cần hỏi chủ quán (đổi ở `voucherRules` trong `api/src/logic/rules.js`).
- Chỉ đếm lần mã **sai** (`VOUCHER_INVALID`). Gọi không kèm mã, hoặc áp mã đúng rồi đổi số lượng nhiều lần, không bị tính.
- Đang bị khóa thì mọi lần gọi **có kèm mã** bị từ chối, kể cả mã đúng (để không ai dò được mã bằng cách thử liên tục). Gọi không kèm mã vẫn được.
- Đếm theo từng khách, lưu trong bộ nhớ của máy chủ: tắt máy chủ là đếm lại từ đầu, và chạy nhiều máy chủ thì mỗi máy đếm riêng.

**Lưu ý:** xem trước không giữ lượt, nên mã còn một lượt vẫn có thể bị người khác dùng mất giữa lúc xem trước và lúc đặt đơn. Khi đó việc 8 vẫn báo `VOUCHER_INVALID` và màn đặt đơn phải xử lý.

## Ghi chú đơn

Đã làm ngày 2026-12-15. Thêm trường **`note`** (ghi chú của khách, ví dụ "ít ngọt giúp em") vào **việc 8 "Đặt đơn"**. Mục này thêm vào bảng việc 8 ở trên, không thay phần nào khác.

| | |
|---|---|
| App gửi lên (thêm) | `note`: chữ, **tối đa 200 ký tự**, không bắt buộc. Máy chủ cắt khoảng trắng hai đầu; bỏ trống, chỉ có dấu cách hoặc không gửi thì lưu rỗng (`null`). App cũ không gửi `note` vẫn đặt được |
| Đơn trả về (thêm) | `note` ở việc 8 và việc 10 (chi tiết đơn); `null` nếu không ghi |
| Lỗi | 400 `VALIDATION_FAILED`, câu ở `fields.note`: "Ghi chú tối đa 200 ký tự." (quá 200 ký tự hoặc không phải chữ) |
| Gửi lại cùng `Idempotency-Key` | Ghi chú là một phần nội dung: khác ghi chú thì báo `REQUEST_ID_REUSED`. Rỗng và `null` coi như nhau |

- 200 ký tự tính theo **ký tự**, kể cả chữ có dấu và biểu tượng (mỗi cái là một).
- Cột `orders.note` có từ migration 002 (bước 1: cho phép rỗng). Không đổi cơ sở dữ liệu. `api/db/schema.sql` chưa ghi cột này; bước 2 và 3 của migration 002 chưa làm.
- Ghi chú chỉ để quán đọc, không ảnh hưởng giá hay tổng tiền.

## Báo tin trực tiếp

Đã làm ngày 2026-12-15. Kênh **WebSocket** để màn Theo dõi đơn biết ngay khi đơn đổi trạng thái, không phải kéo xuống làm mới. Chỉ **khách** dùng. Kênh chỉ báo tin; muốn xem đủ đơn (món, tiền) thì vẫn gọi việc 10.

### Nối kênh

| | |
|---|---|
| Địa chỉ | `ws://<máy chủ>:3000/api/v1/live` (máy ảo Android: `ws://10.0.2.2:3000/api/v1/live`). Bản thật dùng `wss://` |
| Gửi vé | Ngay khi nối được, **tin đầu tiên** app gửi phải là vé đăng nhập (vé ngắn, `access_token` của `POST /auth/login` hoặc `/auth/refresh`) |
| Dạng tin vé | `{"type":"auth","access_token":"<vé>","watch":[10,11]}` |
| `watch` | Không bắt buộc. Các số đơn app đang xem, **tối đa 20**. Server gửi ngay trạng thái hiện tại của các đơn này (chỉ đơn của chính người đó) |

- **Vì sao không gửi vé trên địa chỉ** (ví dụ `?token=...`): địa chỉ hay bị ghi vào nhật ký máy chủ và các máy trung gian. Trình duyệt (bản web của app) cũng không gửi được header `Authorization` khi mở WebSocket.
- Vé được kiểm như mọi việc khác: đúng chữ ký, còn hạn, tài khoản còn; vai trò đọc từ cơ sở dữ liệu, không tin vai trò ghi trong vé.
- Sau tin vé, app không cần gửi gì thêm; server bỏ qua các tin sau.
- Server hỏi thăm (ping) mỗi 30 giây; kết nối không trả lời thì bị dọn.

### Bị từ chối

Server gửi một tin lỗi (cùng khuôn lỗi của API) rồi **đóng kênh** với mã đóng riêng:

| Khi nào | Mã đóng | `error.code` | `error.message` |
|---|---|---|---|
| Quá 5 giây sau khi nối mà chưa gửi vé | 4401 | `UNAUTHENTICATED` | "Bạn cần gửi vé đăng nhập ngay khi nối kênh." |
| Tin đầu tiên không phải tin vé | 4401 | `UNAUTHENTICATED` | "Tin đầu tiên phải là vé đăng nhập: {"type":"auth","access_token":"..."}." |
| Vé sai, hết hạn, hoặc tài khoản không còn | 4401 | `UNAUTHENTICATED` | "Bạn cần đăng nhập lại." |
| Vé **hết hạn giữa chừng** (vé ngắn sống 15 phút) | 4401 | `UNAUTHENTICATED` | "Vé đăng nhập đã hết hạn, bạn nối lại bằng vé mới." |
| Tài khoản không phải khách (nhân viên, chủ quán) | 4403 | `FORBIDDEN` | "Bạn không có quyền làm việc này." |
| `watch` sai dạng (không phải danh sách số nguyên dương, quá 20 số) | 4400 | `VALIDATION_FAILED` | "\"watch\" phải là danh sách tối đa 20 số đơn (số nguyên dương)." |
| Máy chủ gặp sự cố | 1011 | `SERVER_ERROR` | "Máy chủ đang gặp sự cố, thử lại sau." |

Ví dụ tin lỗi: `{"type":"error","error":{"code":"UNAUTHENTICATED","message":"Bạn cần đăng nhập lại."}}`

**App nên làm:** gặp mã 4401 thì đổi vé (`POST /auth/refresh`) rồi nối lại; đổi vé cũng hỏng thì đưa khách về màn Đăng nhập. Mất kết nối (mất sóng, mã 1006) thì đợi vài giây rồi nối lại, mỗi lần đợi lâu hơn một chút. Gặp 4403 hoặc 4400 thì không nối lại.

### Các tin gửi xuống

Mọi tin là JSON, có `type`.

**1. `ready`**: vé đúng, kênh đã sẵn sàng. Nhắc lại các đơn app xin xem (đã bỏ số trùng).

```json
{"type":"ready","data":{"watch":[10,11]}}
```

**2. `order_status`**: trạng thái của một đơn. Chỉ **chủ đơn** nhận; khách khác không bao giờ nhận tin đơn của người khác.

```json
{"type":"order_status","event":"changed",
 "data":{"order_id":10,"order_code":"CGRT7WF","status":"preparing","cancel_reason":null}}
```

| Trường | Ý nghĩa |
|---|---|
| `event` | `changed`: đơn **vừa đổi** trạng thái. `current`: trạng thái **hiện tại**, gửi ngay sau `ready` cho từng đơn trong `watch` (lúc mới nối và mỗi lần nối lại) |
| `data.order_id` | Số đơn (dùng cho việc 10) |
| `data.order_code` | Mã đơn để đọc ở quầy |
| `data.status` | Trạng thái mới: `awaiting_payment`, `awaiting_accept`, `preparing`, `ready`, `cancelled` |
| `data.cancel_reason` | Chỉ có khi `cancelled`: `customer` (khách hủy) hoặc `payment_timeout` (quá 15 phút chưa chuyển khoản); còn lại `null` |

Tin **không có** tiền, món hay thông tin cá nhân.

**Khi nào có tin `changed`:**

| Việc | Ai làm | Tin cho chủ đơn |
|---|---|---|
| Nhận đơn (việc 14) | Nhân viên, chủ quán | `status: preparing` |
| Hủy đơn (việc 11) | Khách | `status: cancelled`, `cancel_reason: customer`. Hủy lại đơn đã hủy: không đổi gì, không có tin |

Tin chỉ gửi **sau khi** thay đổi đã ghi vào cơ sở dữ liệu. Các việc chưa làm (tự hủy đơn VietQR quá 15 phút, báo đơn xong) khi làm xong cũng sẽ gửi tin theo cùng khuôn này.

### Nối lại thì không mất tin

- Trong lúc mất kết nối, server **không giữ** tin cũ để gửi bù. Thay vào đó, mỗi lần nối lại app gửi lại `watch`, và server gửi ngay **trạng thái hiện tại** (`event: current`) của các đơn đó.
- Đơn trong `watch` mà không có, hoặc của người khác, thì server **im lặng bỏ qua**: không báo lỗi, để không lộ đơn đó có tồn tại hay không.
- Nếu đơn đổi đúng lúc server đang đọc trạng thái hiện tại, app nhận tin `changed` mới và **không** nhận thêm tin `current` cũ hơn cho đơn đó.

### Giới hạn

- Danh sách người đang nghe nằm trong bộ nhớ của **một** tiến trình server. Chạy nhiều tiến trình (nhiều máy chủ) thì phải đổi sang kênh dùng chung, ví dụ LISTEN/NOTIFY của PostgreSQL.
- Mỗi tin app gửi lên tối đa 4 KB.
- Gói thêm: `ws` (phần máy chủ WebSocket, đã được chủ dự án đồng ý). Không đổi cơ sở dữ liệu, không sửa `api/db/schema.sql`.
- Tự kiểm: `node --env-file=.env --test tests/live.test.js` trong `api/` (Lan nhận tin đơn của Lan, Bảo không nhận; đơn thử tạo trong giao dịch rồi hủy, không để lại dữ liệu).

## Đơn của quán: lọc trạng thái và báo xong

Đã làm ngày 2026-12-15, cho màn "Đơn của quán" của nhân viên. Thêm **việc 13b** (lọc việc 13 theo trạng thái) và **việc 14b** (báo đơn xong). Các việc 13, 14 ở trên giữ nguyên.

| # | Việc | Địa chỉ | Ai | App gửi lên | Server trả về | Lỗi riêng |
|---|---|---|---|---|---|---|
| 13b | Đơn của quán theo trạng thái | `GET /api/v1/staff/orders?status=awaiting_accept,preparing,ready` | Nhân viên, chủ quán | `status`: một hoặc nhiều trạng thái, **ngăn bằng dấu phẩy**. Chỉ nhận `awaiting_accept`, `preparing`, `ready`. **Không gửi thì như việc 13**: chỉ đơn Chờ nhận | Như việc 13: các đơn đủ món và tùy chọn, xếp theo `pickup_at` | 400 `VALIDATION_FAILED`, câu ở `fields.status` |
| 14b | Báo đơn xong | `POST /api/v1/orders/{id}/ready` | Nhân viên, chủ quán | Không gì | Đơn với `status: ready` | `ORDER_NOT_FOUND`. `ORDER_NOT_PREPARING` (409): "Đơn chưa được nhận nên chưa báo xong được." `ORDER_ALREADY_READY` (409): "Đơn này đã báo xong rồi." (bấm lại hay hai người cùng bấm đều ra lỗi này; đơn không đổi hai lần). `ORDER_CANCELLED` (409): "Đơn đã bị hủy." |

- **Chuỗi trạng thái ở quầy:** Chờ nhận → (việc 14 "Nhận đơn") → Đang pha → (việc 14b "Báo xong") → Đã xong. Đơn VietQR chưa trả tiền (`awaiting_payment`) không hiện ở quầy.
- **Đơn Đã xong chỉ hiện trong ngày:** ở việc 13b, đơn `ready` chỉ lấy đơn có giờ lấy **hôm nay** (giờ Việt Nam). Lý do: chưa có trạng thái "đã giao/đã lấy" (mục "Để sau"), nên không có cách nào đưa đơn đã xong ra khỏi danh sách; không có luật này thì danh sách dài mãi. Đơn Chờ nhận và Đang pha thì hiện hết, kể cả ngày cũ, vì quầy còn việc phải làm với chúng. Khi có trạng thái "đã giao" thì bỏ luật này.
- **"Đã giao" chưa có:** muốn có phải thêm một trạng thái vào bảng `orders` (đổi cơ sở dữ liệu, sửa `schema.sql`), và liên quan việc cộng điểm. Cần chủ dự án quyết riêng.
- Báo xong cũng gửi tin cho chủ đơn qua kênh báo tin trực tiếp (`order_status`, `event: changed`, `status: ready`), như việc 14 và việc 11.
- Nhiều trạng thái dùng **dấu phẩy trong một tham số**, không gửi lặp tên: `?status=preparing&status=ready` vẫn báo lỗi "Chỉ nhận một giá trị." như các danh sách khác.
- Không đổi cơ sở dữ liệu, không sửa `api/db/schema.sql`. Tự kiểm: `node --env-file=.env --test tests/counter.test.js` trong `api/`.
