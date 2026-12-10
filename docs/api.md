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
