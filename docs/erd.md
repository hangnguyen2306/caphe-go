# Cơ sở dữ liệu CàPhê Go: các bảng và cách nối

Dành cho người chưa học lập trình. Cơ sở dữ liệu (nơi lưu thông tin lâu dài) giống một cuốn sổ cái gồm nhiều **bảng**; mỗi bảng là một trang sổ, mỗi **dòng** là một mục, mỗi **cột** là một ô thông tin. Tài liệu này chỉ mô tả, **chưa có mã SQL**.

Dựa trên [use-case.md](use-case.md) và [dac-ta/man-hinh.md](dac-ta/man-hinh.md). Công nghệ: PostgreSQL 16, xem [adr/001-chon-cong-nghe.md](adr/001-chon-cong-nghe.md).

## Cách đọc

- **Khóa chính (primary key, ký hiệu PK):** cột là **số riêng của từng dòng**, không dòng nào trùng.
- **Khóa ngoại (foreign key, ký hiệu FK):** cột **trỏ sang một dòng của bảng khác**, giống ghi “thuộc về đơn số 17”.
- **Một–nhiều (one-to-many):** một dòng ở bảng này ứng với nhiều dòng ở bảng kia. Ví dụ một khách có nhiều đơn.
- **Nhiều–nhiều (many-to-many):** hai bên đều có nhiều. Ví dụ một đơn có nhiều món và một món nằm trong nhiều đơn; phải có một bảng ở giữa để nối.
- **[ĐOÁN]**: tài liệu chưa nói, tôi đoán để viết tiếp. **Cần hỏi chủ quán**: chưa có thông tin.

## Quy ước chung

- **Tên bảng** viết tiếng Anh, số nhiều, chữ thường.
- **Tiền** lưu bằng **số nguyên, đơn vị đồng** (không dùng số thập phân, để khỏi sai số). Ví dụ 29.000đ lưu là 29000.
- **Giờ** lưu **kèm múi giờ** (timestamptz). Khi hiện cho khách thì đổi sang giờ Việt Nam.
- **Giá và tùy chọn được lưu lại tại lúc bán.** Dòng món của đơn chép lại tên món, size, đá, đường và giá lúc đó; sau này chủ quán đổi giá thì hóa đơn cũ không đổi theo.
- **Không có bảng giỏ hàng:** giỏ nằm trên điện thoại.
- **Bảng `otp_codes` không nối với `users`**, vì khách mới chưa có tài khoản khi nhận mã.
- Tiền, giảm giá, điểm do server tính; cơ sở dữ liệu chỉ lưu kết quả server đã tính.
- **Cách đặt tên cột:** chữ thường, nối bằng gạch dưới. Khóa chính luôn là `id`. Khóa ngoại có dạng `<tên bảng số ít>_id` (ví dụ `user_id`). Cột giờ kết thúc bằng `_at`. Cột đúng/sai bắt đầu bằng `is_` và “đúng” luôn mang nghĩa tốt (ví dụ `is_active`). Giá của **một** ly kết thúc bằng `_price`; số tiền **cộng lại** kết thúc bằng `_amount`.
- **Mọi bảng có `created_at`** (giờ tạo dòng); bảng nào sửa được thì có thêm `updated_at`.
- **Giờ mở cửa (6:30–21:00), giờ lấy phải cách giờ đặt ít nhất 10 phút, hạn trả VietQR 15 phút, số lượng tối đa 20 do server giữ; app lấy từ server (đề xuất).** Không có bảng riêng cho các con số này vì đã chốt đúng 12 bảng. Hiện app còn ghi cứng các số này trong mã, sẽ sửa ở bước làm app.
- **Email luôn viết chữ thường** trước khi lưu, ở cả `users` và `otp_codes`, để “A@x.com” và “a@x.com” không bị coi là hai email.

## Sơ đồ

```mermaid
erDiagram
    users |o--o{ orders : "đặt"
    users ||--o{ refresh_tokens : "giữ đăng nhập"
    users ||--o{ point_history : "có lịch sử điểm"
    users ||--o{ devices : "dùng điện thoại"
    users ||--o{ notifications : "nhận"
    users ||--o{ vouchers : "chủ quán tạo"
    categories ||--o{ products : "gồm"
    products ||--o{ product_options : "có tùy chọn"
    products ||--o{ order_items : "được bán trong"
    orders ||--|{ order_items : "gồm các món"
    vouchers |o--o{ orders : "được dùng cho"
    orders |o--o{ point_history : "sinh ra điểm"
    orders |o--o{ notifications : "gây ra"

    users {
        number id PK
        text email
        text role
    }
    otp_codes {
        number id PK
        text email
        text code_hash
    }
    refresh_tokens {
        number id PK
        number user_id FK
    }
    categories {
        number id PK
        text name
    }
    products {
        number id PK
        number category_id FK
        number base_price
    }
    product_options {
        number id PK
        number product_id FK
        number extra_price
    }
    orders {
        number id PK
        number user_id FK
        number voucher_id FK
        text status
        number total_amount
    }
    order_items {
        number id PK
        number order_id FK
        number product_id FK
        number unit_price
    }
    vouchers {
        number id PK
        number created_by_user_id FK
        text voucher_code
    }
    point_history {
        number id PK
        number user_id FK
        number order_id FK
    }
    devices {
        number id PK
        number user_id FK
    }
    notifications {
        number id PK
        number user_id FK
        number order_id FK
    }
```

Cách đọc nhanh: `||--o{` là “một bên đúng một dòng, bên kia không hoặc nhiều dòng”. `|o--o{` là “bên này có thể trống”, ví dụ đơn không dùng voucher.
`otp_codes` đứng một mình, không có đường nối: đó là chủ ý.

---

## 1. users: tài khoản

**Chứa gì:** mỗi người dùng một dòng, cho cả khách (customer), nhân viên quầy (staff) và chủ quán (owner).

| Cột | Ý nghĩa | Loại |
|---|---|---|
| id | Số riêng của tài khoản | **Khóa chính** |
| email | Email đăng nhập, không trùng, luôn chữ thường | |
| role | Vai trò: customer, staff hoặc owner | |
| created_at | Giờ tạo tài khoản | |
| updated_at | Giờ sửa gần nhất | |

**Nối sang bảng khác:** không trỏ đi đâu. Nhiều bảng khác trỏ vào đây.

**Ghi chú:**
- Điểm hiện có của khách **không lưu thành cột riêng**; lấy bằng cách cộng các dòng trong `point_history` (tránh lệch số).
- Nhân viên và chủ quán được cấp vai trò thế nào: cần hỏi chủ quán.
- Có cần lưu tên, số điện thoại khách không: cần hỏi chủ quán.

## 2. otp_codes: mã đăng nhập 6 số

**Chứa gì:** mã 6 số tạm thời gửi qua email (OTP: mật khẩu dùng một lần).

| Cột | Ý nghĩa | Loại |
|---|---|---|
| id | Số riêng của lần gửi mã | **Khóa chính** |
| email | Email nhận mã, luôn chữ thường (chỉ là chữ, không phải liên kết) | |
| code_hash | Mã 6 số đã mã hóa một chiều (băm, hash), không lưu mã nguyên văn | |
| expires_at | Giờ mã hết hạn | |
| attempts | Số lần đã nhập sai | |
| used_at | Giờ mã được dùng (trống nếu chưa dùng) | |
| created_at | Giờ gửi mã | |

**Nối sang bảng khác:** **không có khóa ngoại.** Khách mới chưa có dòng trong `users` khi nhận mã, nên bảng này chỉ nhớ email. Đăng nhập đúng mã thì máy chủ mới tạo hoặc tìm dòng `users`.

**Ghi chú:** mã sống bao lâu, sai mấy lần thì khóa: cần hỏi chủ quán. Bảng này không nối với `users` nên không tự xóa theo ai; mã đã hết hạn được dọn định kỳ.

## 3. refresh_tokens: thẻ giữ đăng nhập

**Chứa gì:** thẻ để khách khỏi nhập lại mã mỗi lần mở app. Mỗi thẻ ứng với một lần đăng nhập trên một máy.

| Cột | Ý nghĩa | Loại |
|---|---|---|
| id | Số riêng của thẻ | **Khóa chính** |
| user_id | Thẻ này của tài khoản nào | **Khóa ngoại** → `users` |
| token_hash | Thẻ đã mã hóa một chiều | |
| expires_at | Giờ hết hạn | |
| revoked_at | Giờ bị thu hồi (đăng xuất, xóa tài khoản) | |
| created_at | Giờ cấp | |

**Quan hệ:** `users` → `refresh_tokens` là **một–nhiều**: một tài khoản có nhiều thẻ (nhiều máy).

## 4. categories: nhóm món

**Chứa gì:** các nhóm để xếp món trên thực đơn, ví dụ cà phê, trà, bánh [ĐOÁN: tài liệu chưa nói về nhóm món].

| Cột | Ý nghĩa | Loại |
|---|---|---|
| id | Số riêng của nhóm | **Khóa chính** |
| name | Tên nhóm | |
| sort_order | Thứ tự hiện | |
| is_active | Còn dùng không | |
| created_at, updated_at | Giờ tạo, giờ sửa | |

**Nối sang bảng khác:** không trỏ đi đâu. `products` trỏ vào đây.

## 5. products: món

**Chứa gì:** mỗi món bán trên thực đơn một dòng, kèm giá hiện hành.

| Cột | Ý nghĩa | Loại |
|---|---|---|
| id | Số riêng của món | **Khóa chính** |
| category_id | Món thuộc nhóm nào | **Khóa ngoại** → `categories` |
| name | Tên món, ví dụ “Cà phê sữa” | |
| description | Mô tả ngắn [ĐOÁN] | |
| base_price | Giá hiện hành (đồng), ví dụ 29000 | |
| image_url | Đường dẫn ảnh [ĐOÁN] | |
| is_visible | Có hiện trên thực đơn không (món hết thì tắt) | |
| sort_order | Thứ tự hiện | |
| created_at, updated_at | Giờ tạo, giờ sửa | |

**Quan hệ:**
- `categories` → `products`: **một–nhiều** (một nhóm có nhiều món).

**Ghi chú:**
- Đổi `base_price` chỉ ảnh hưởng đơn mới; đơn cũ đã chép giá riêng (xem `order_items`).
- Một món chỉ hiện cho khách khi **cả** `is_visible` của món **và** `is_active` của nhóm đều bật. Tùy chọn chỉ hiện khi `is_available` bật. Như vậy chỉ có một cách hiểu “còn bán”.

## 6. product_options: tùy chọn của món

**Chứa gì:** các lựa chọn của một món: size M/L, mức đá, mức đường, và phụ thu nếu có.

| Cột | Ý nghĩa | Loại |
|---|---|---|
| id | Số riêng của tùy chọn | **Khóa chính** |
| product_id | Tùy chọn của món nào | **Khóa ngoại** → `products` |
| option_group | Loại: size, ice (đá) hoặc sugar (đường) | |
| name | Tên lựa chọn, ví dụ “M”, “L” | |
| extra_price | Phụ thu (đồng), mặc định 0 | |
| sort_order | Thứ tự hiện | |
| is_available | Còn bán không | |
| created_at, updated_at | Giờ tạo, giờ sửa | |

**Quan hệ:** `products` → `product_options`: **một–nhiều**.

**Ghi chú:** có những mức đá, đường nào và giá size L: cần hỏi chủ quán.

## 7. orders: đơn

**Chứa gì:** mỗi đơn đặt mang đi một dòng: ai đặt, giờ lấy, cách trả, tiền, trạng thái.

| Cột | Ý nghĩa | Loại |
|---|---|---|
| id | Số riêng của đơn | **Khóa chính** |
| order_code | **Mã đơn** khách đưa ở quầy, không trùng [ĐOÁN: dạng ngắn dễ đọc] | |
| user_id | Khách đặt đơn | **Khóa ngoại** → `users` (có thể trống) |
| voucher_id | Voucher đã dùng (trống nếu không dùng) | **Khóa ngoại** → `vouchers` |
| voucher_code | Mã voucher **lúc dùng** (chép lại). Trống nếu không dùng voucher | |
| voucher_discount_type | Loại giảm **lúc dùng** (chép lại) [ĐOÁN: phần trăm hay số tiền] | |
| voucher_discount_value | Mức giảm **lúc dùng** (chép lại) [ĐOÁN] | |
| request_id | **Mã yêu cầu** app tạo mỗi lần bấm “Đặt”, để gửi lại không tạo đơn thứ hai. Chỉ được một đơn cho mỗi cặp (khách, mã yêu cầu) | |
| status | Trạng thái: awaiting_payment (Chờ thanh toán), awaiting_accept (Chờ nhận), preparing (Đang pha), cancelled (Đã hủy). Sau này thêm ready (xong), picked_up (đã lấy) [ĐOÁN, vì use-case xếp ở “Để sau”] | |
| payment_method | cash (tiền mặt) hoặc vietqr | |
| pickup_at | Giờ khách lấy (kèm múi giờ) | |
| subtotal_amount | Tổng tiền các món (đồng) | |
| discount_amount | Tiền giảm do voucher (đồng) | |
| total_amount | Tổng khách phải trả (đồng) | |
| payment_deadline_at | Hạn trả VietQR: giờ đặt cộng 15 phút | |
| paid_at | Giờ xác nhận đã trả tiền (trống nếu chưa) | |
| accepted_at | Giờ nhân viên nhận đơn | |
| cancelled_at | Giờ hủy | |
| cancel_reason | Lý do hủy: customer (khách hủy) hoặc payment_timeout (quá 15 phút). Quầy có hủy được không: cần hỏi chủ quán | |
| created_at, updated_at | Giờ đặt, giờ sửa | |

**Quan hệ:**
- `users` → `orders`: **một–nhiều** (một khách nhiều đơn).
- `vouchers` → `orders`: **một–nhiều** (một voucher dùng cho nhiều đơn). Vì voucher có thể bị sửa sau này, đơn **chép lại** mã, loại và mức giảm lúc dùng (ba cột `voucher_...` ở trên), giống cách `order_items` chép giá món.
- Khi khách xóa tài khoản, đơn vẫn giữ để làm báo cáo nhưng cột `user_id` để trống [ĐOÁN; chủ quán chưa trả lời, xem use-case mục 2].

## 8. order_items: các dòng món trong đơn

**Chứa gì:** mỗi món khách đặt trong một đơn một dòng. **Bảng này chép lại tên, tùy chọn và giá tại lúc bán**, nên là “hóa đơn” không đổi dù thực đơn đổi.

| Cột | Ý nghĩa | Loại |
|---|---|---|
| id | Số riêng của dòng | **Khóa chính** |
| order_id | Thuộc đơn nào | **Khóa ngoại** → `orders` |
| product_id | Là món nào (để thống kê và để “đặt lại đơn cũ”) | **Khóa ngoại** → `products` |
| product_name | Tên món **lúc bán** (chép lại) | |
| size_name | Size lúc bán, ví dụ “M” (chép lại) | |
| ice_name | Mức đá lúc bán (chép lại) | |
| sugar_name | Mức đường lúc bán (chép lại) | |
| unit_price | Giá một ly **lúc bán**, đã gồm phụ thu size (đồng) | |
| quantity | Số lượng, từ 1 đến 20 | |
| line_amount | unit_price nhân quantity (đồng) | |
| created_at | Giờ tạo dòng | |

**Quan hệ:**
- `orders` → `order_items`: **một–nhiều** (một đơn có ít nhất một dòng món).
- `products` → `order_items`: **một–nhiều** (một món xuất hiện trong nhiều đơn).
- Gộp lại, `orders` và `products` là **nhiều–nhiều**, và `order_items` là bảng ở giữa nối hai bên.

**Ghi chú:**
- Không trỏ sang `product_options`; tùy chọn được chép thành chữ để không bị đổi khi chủ quán sửa tùy chọn.
- Khi “đặt lại đơn cũ”, tùy chọn được so khớp theo tên chữ. Nếu chủ quán đã đổi tên hoặc bỏ tùy chọn đó thì không khớp, màn Giỏ hàng phải báo cho khách chọn lại.
- `unit_price` đã gồm phụ thu size nên không tách riêng giá gốc và phụ thu.

## 9. vouchers: voucher giảm giá

**Chứa gì:** mỗi voucher chủ quán tạo một dòng.

| Cột | Ý nghĩa | Loại |
|---|---|---|
| id | Số riêng của voucher | **Khóa chính** |
| created_by_user_id | Chủ quán nào tạo | **Khóa ngoại** → `users` |
| voucher_code | Mã voucher, không trùng | |
| discount_type | Giảm theo phần trăm hay theo số tiền [ĐOÁN] | |
| discount_value | Mức giảm [ĐOÁN] | |
| starts_at, ends_at | Hạn dùng: từ lúc nào đến lúc nào [ĐOÁN] | |
| max_uses | Dùng tối đa mấy lần [ĐOÁN] | |
| is_active | Chủ quán còn cho dùng không (công tắc tắt tay) | |
| created_at, updated_at | Giờ tạo, giờ sửa | |

**Quan hệ:**
- `users` → `vouchers`: **một–nhiều** (một chủ quán tạo nhiều voucher).
- `vouchers` → `orders`: **một–nhiều** (xem bảng `orders`).
- Gộp lại, `users` và `vouchers` có quan hệ **nhiều–nhiều** qua `orders` (một khách dùng nhiều voucher, một voucher được nhiều khách dùng).

**Ghi chú:**
- Voucher gồm những gì, khách nhập hay chọn ở đâu, có gán riêng cho từng khách không: cần hỏi chủ quán. Các cột đánh [ĐOÁN] chỉ là chỗ để chờ câu trả lời.
- **Không có cột đếm số lần đã dùng.** Số lần đã dùng được đếm từ các đơn có `voucher_id` này, để không có hai nơi cùng giữ một con số.
- Voucher chỉ dùng được khi `is_active` bật **và** đang trong khoảng `starts_at`–`ends_at`.

## 10. point_history: lịch sử điểm

**Chứa gì:** mỗi lần cộng hoặc trừ điểm của khách một dòng. Điểm hiện có = cộng tất cả các dòng của khách.

| Cột | Ý nghĩa | Loại |
|---|---|---|
| id | Số riêng của dòng | **Khóa chính** |
| user_id | Điểm của khách nào | **Khóa ngoại** → `users` |
| order_id | Sinh ra từ đơn nào (trống nếu điều chỉnh tay) | **Khóa ngoại** → `orders` |
| points | Số điểm: dương là cộng, âm là trừ | |
| reason | Lý do: earned (được cộng), redeemed (đổi ly), refunded (hoàn), adjusted (chỉnh tay) [ĐOÁN] | |
| created_at | Giờ ghi | |

**Quan hệ:**
- `users` → `point_history`: **một–nhiều**.
- `orders` → `point_history`: **một–nhiều** (một đơn có thể vừa cộng vừa trừ điểm).

**Ghi chú:** cách tính điểm, bao nhiêu điểm đổi một ly, điểm cộng lúc nào, có hết hạn không: cần hỏi chủ quán. Nếu dòng có `order_id` thì `user_id` phải đúng là khách của đơn đó.

## 11. devices: điện thoại nhận thông báo

**Chứa gì:** mỗi điện thoại đã đăng ký nhận thông báo một dòng, để dịch vụ báo về điện thoại biết gửi tới đâu.

| Cột | Ý nghĩa | Loại |
|---|---|---|
| id | Số riêng của dòng | **Khóa chính** |
| user_id | Điện thoại này đang đăng nhập bằng tài khoản nào | **Khóa ngoại** → `users` |
| push_token | Địa chỉ nhận thông báo do dịch vụ cấp cho điện thoại, không trùng | |
| platform | android, ios hoặc web | |
| created_at | Giờ đăng ký | |
| last_seen_at | Lần cuối app mở | |

**Quan hệ:** `users` → `devices`: **một–nhiều** (một khách có thể có nhiều điện thoại).

## 12. notifications: thông báo

**Chứa gì:** mỗi thông báo gửi cho khách một dòng; chính là danh sách ở màn Thông báo. Cả màn này là [ĐOÁN] vì thông báo đẩy chưa được quyết.

| Cột | Ý nghĩa | Loại |
|---|---|---|
| id | Số riêng của thông báo | **Khóa chính** |
| user_id | Gửi cho ai | **Khóa ngoại** → `users` |
| order_id | Liên quan đơn nào (trống nếu không liên quan đơn) | **Khóa ngoại** → `orders` |
| type | Loại: đơn được nhận, đơn xong, đơn bị hủy [ĐOÁN] | |
| title, body | Tiêu đề và nội dung | |
| read_at | Giờ khách đọc; **trống nghĩa là chưa đọc** | |
| sent_at | Giờ đã nhờ dịch vụ gửi đi | |
| created_at | Giờ tạo | |

**Quan hệ:**
- `users` → `notifications`: **một–nhiều**.
- `orders` → `notifications`: **một–nhiều**.

**Ghi chú:** thông báo được gửi tới **mọi điện thoại** của khách trong `devices`, nên không có khóa ngoại sang bảng đó. Nhân viên có nhận thông báo khi có đơn mới không: cần hỏi chủ quán.

---

## Tất cả các chỗ nối

| Từ | Sang | Loại quan hệ |
|---|---|---|
| refresh_tokens.user_id | users | Một–nhiều |
| products.category_id | categories | Một–nhiều |
| product_options.product_id | products | Một–nhiều |
| orders.user_id | users | Một–nhiều (có thể trống) |
| orders.voucher_id | vouchers | Một–nhiều (có thể trống) |
| order_items.order_id | orders | Một–nhiều |
| order_items.product_id | products | Một–nhiều |
| vouchers.created_by_user_id | users | Một–nhiều |
| point_history.user_id | users | Một–nhiều |
| point_history.order_id | orders | Một–nhiều (có thể trống) |
| devices.user_id | users | Một–nhiều |
| notifications.user_id | users | Một–nhiều |
| notifications.order_id | orders | Một–nhiều (có thể trống) |
| orders và products | (qua order_items) | **Nhiều–nhiều** |
| users và vouchers | (qua orders) | **Nhiều–nhiều** |
| otp_codes | không nối với bảng nào | |

## Khi xóa một dòng thì các dòng liên quan xử lý thế nào

Có hai cách: **xóa theo** (xóa dòng này thì các dòng gắn với nó cũng bị xóa) hoặc **không cho xóa** (còn dòng gắn vào thì cơ sở dữ liệu từ chối). Nguyên tắc chung: **thứ gì đã nằm trong đơn thì không xóa, chỉ ẩn hoặc tắt**, để hóa đơn và báo cáo không mất.

| Xóa | Dòng liên quan | Xử lý | Ghi chú |
|---|---|---|---|
| **Một khách** | `orders` | **Giữ lại**, bỏ trống `user_id` | Để báo cáo không mất [ĐOÁN] |
| | `refresh_tokens`, `devices`, `notifications` | **Xóa theo** | Không còn ai dùng |
| | `point_history` | **Xóa theo** | Điểm mất cùng tài khoản [ĐOÁN, cần hỏi chủ quán] |
| | `otp_codes` | Không nối nên không tự xóa | Dọn riêng theo hạn, để email người đã xóa không nằm lại |
| | Khách còn đơn chưa lấy xong | **Không cho xóa** cho đến khi đơn xong [ĐOÁN] | Use-case mục 2 chưa có câu trả lời của chủ quán |
| | Tài khoản nhân viên, chủ quán | **Không cho tự xóa trong app** | Chủ quán còn voucher do mình tạo; việc này do chủ quán xử lý riêng |
| **Một món** | `order_items` đã trỏ tới món | **Không cho xóa**, chỉ tắt `is_visible` | Món đã bán thì phải giữ |
| | `product_options` của món chưa từng bán | **Xóa theo** | |
| | Hóa đơn cũ khi sửa hoặc xóa tùy chọn | Không ảnh hưởng | Tùy chọn đã chép thành chữ trong `order_items` |
| **Một nhóm món** | `products` còn trong nhóm | **Không cho xóa**, chỉ tắt `is_active` | |
| **Một đơn** | `order_items`, `point_history`, `notifications` | **Không cho xóa đơn**, chỉ chuyển sang Đã hủy | Giữ để báo cáo và đối chiếu tiền |
| **Một voucher** | Đơn đã dùng voucher | **Không cho xóa** nếu đã dùng, chỉ tắt `is_active` | Đơn cũ vẫn giữ mã và mức giảm đã chép |

## Luật chặn dữ liệu sai

Có ba lớp chặn: **cơ sở dữ liệu** (chặn cứng, không ai qua mặt được), **server** (kiểm tra những luật cần biết giờ hay biết nhiều dòng cùng lúc) và **app** (chặn sớm để khách đỡ chờ, nhưng không được tin).

| Chỗ | Luật | Chặn ở đâu |
|---|---|---|
| `order_items.quantity` | Từ 1 đến 20, không bao giờ bằng 0 | Cơ sở dữ liệu, server, app |
| Mọi cột tiền | Không âm; tổng cộng = tạm tính − giảm; giảm không vượt tạm tính; thành tiền = giá × số lượng | Cơ sở dữ liệu, server tính |
| `orders.order_code` | Không trùng | Cơ sở dữ liệu |
| `orders` (khách, `request_id`) | Không trùng: gửi lại cùng mã yêu cầu không tạo đơn thứ hai | Cơ sở dữ liệu |
| `users.email`, `otp_codes.email` | Đúng dạng email, chữ thường; `users.email` không trùng | Cơ sở dữ liệu, server |
| Các cột chọn trong danh sách: `role`, `status`, `payment_method`, `cancel_reason`, `option_group`, `platform`, `reason` | Chỉ nhận các giá trị đã liệt kê | Cơ sở dữ liệu |
| Một đơn | Có ít nhất một dòng món | Server, trong một lượt ghi duy nhất |
| Giờ lấy | Trong 6:30–21:00 và sau giờ đặt ít nhất 10 phút | Server (cơ sở dữ liệu không biết giờ mở cửa); app chặn sớm |
| Đơn Đã hủy | Phải có `cancelled_at` và `cancel_reason`; đơn Chờ nhận trở đi thì không được có | Cơ sở dữ liệu |
| Đơn VietQR và tiền mặt | Chỉ đơn VietQR mới có `payment_deadline_at` | Cơ sở dữ liệu |
| Chuyển trạng thái đơn | Đang pha thì khách không hủy được; đã hủy thì không nhận được nữa | Server |
| Voucher | `voucher_code` không trùng; `starts_at` trước `ends_at`; mức giảm > 0 (phần trăm thì ≤ 100); số lần đã dùng ≤ `max_uses` | Cơ sở dữ liệu, và server khóa dòng khi nhiều khách dùng cùng lúc |
| `otp_codes` | Số lần sai ≥ 0; hạn sau giờ tạo; mã đã dùng không dùng lại | Server, cơ sở dữ liệu |
| `refresh_tokens.token_hash`, `devices.push_token` | Không trùng | Cơ sở dữ liệu |
| `product_options` | Trong một món, mỗi (`option_group`, `name`) chỉ một dòng; `extra_price` ≥ 0 | Cơ sở dữ liệu |
| `products.base_price` | Không âm | Cơ sở dữ liệu, app chủ quán |
| `point_history.points` | Khác 0; tổng điểm của khách không âm | Cơ sở dữ liệu (khác 0), server (tổng không âm) |

## Mục lục (index) để tìm nhanh

Mục lục giống mục lục cuối sách: tìm theo một cột thì lật thẳng tới đúng chỗ, khỏi đọc cả bảng. Cột khóa chính và cột “không trùng” **tự có** mục lục. Cột khóa ngoại thì PostgreSQL **không tự làm**, nên phải liệt kê. Một quán nhỏ thì lúc đầu chưa chậm, nhưng bảng `orders` lớn dần theo năm. Không lập thừa, vì mỗi mục lục làm việc ghi chậm đi một chút.

| Ai tìm | Tìm gì | Mục lục nên làm |
|---|---|---|
| **Màn Quản lý, phần Đơn chờ nhận** (hỏi lại mỗi vài giây lúc cao điểm; dùng nhiều nhất) | Đơn Chờ nhận, xếp theo giờ lấy | `orders` (`status`, `pickup_at`); `order_items` (`order_id`) |
| Màn Theo dõi đơn, Lịch sử | Đơn của một khách, mới nhất trước | `orders` (`user_id`, `created_at` giảm dần) |
| Màn Trang chủ | Món đang bán theo nhóm, kèm tùy chọn | `products` (`category_id`, `sort_order`); `product_options` (`product_id`) |
| Bộ hẹn giờ (mỗi phút) | Đơn VietQR quá hạn chưa trả | `orders` (`payment_deadline_at`), chỉ cho đơn Chờ thanh toán |
| Màn Đăng nhập | Mã mới nhất theo email; thẻ theo `token_hash` | `otp_codes` (`email`, `created_at`); `refresh_tokens` (`token_hash`) |
| Báo cáo ngày | Đơn trong một ngày và các dòng món | `orders` (`created_at` hoặc `pickup_at`; cần quyết báo cáo tính theo ngày đặt hay ngày lấy) |
| Màn Điểm | Cộng điểm của một khách | `point_history` (`user_id`) |
| Màn Thông báo | Thông báo của khách, mới nhất trước; đếm chưa đọc | `notifications` (`user_id`, `created_at` giảm dần) |
| Các khóa ngoại còn lại | | `refresh_tokens.user_id`, `devices.user_id`, `vouchers.created_by_user_id`, `order_items.product_id`, `orders.voucher_id` |
| Đặt đơn | Tìm đơn theo (khách, `request_id`); voucher theo mã | Tự có, vì hai cột này “không trùng” |

## Chỗ phải đoán hoặc cần hỏi chủ quán

1. Bảng `categories`: có nhóm món không, gồm những nhóm nào [ĐOÁN].
2. Các cột của `vouchers` [ĐOÁN]; voucher gồm những gì, có gán riêng cho khách không: cần hỏi chủ quán.
3. Trạng thái `ready`, `picked_up` và cả bảng `notifications` [ĐOÁN] vì “báo đơn xong” và thông báo đẩy đang ở mục “Để sau” của use-case.
4. Xóa tài khoản: đơn cũ giữ lại và bỏ tên khách [ĐOÁN]; cần hỏi chủ quán.
5. Mã đơn có dạng gì [ĐOÁN]; có cần lưu tên, số điện thoại khách không: cần hỏi chủ quán.
6. Mã đăng nhập sống bao lâu, sai mấy lần thì khóa; nhân viên và chủ quán được cấp vai trò thế nào: cần hỏi chủ quán.
7. Có những mức đá, đường nào; giá size L; cách tính và đổi điểm: cần hỏi chủ quán.
8. Các luật xóa ở mục “Khi xóa một dòng…”, nhất là điểm có mất khi khách xóa tài khoản và khách còn đơn chưa lấy thì có cho xóa không: cần hỏi chủ quán.
9. Giờ mở cửa, 10 phút, 15 phút, tối đa 20 ly do server giữ và app lấy từ server: đề xuất của tôi, cần chủ dự án xác nhận.
10. Báo cáo ngày tính theo ngày đặt hay ngày lấy: cần hỏi chủ quán.

---

## Mỗi mẩu dữ liệu nằm ở đâu: điện thoại hay chỉ ở server

Quy tắc chung: **server là cuốn sổ cái duy nhất** (xem [kien-truc.md](kien-truc.md)). Điện thoại chỉ giữ ba thứ: chìa khóa đăng nhập, giỏ tạm và mã nhận thông báo. Mọi thứ khác điện thoại chỉ **tải về để hiển thị**, không phải bản gốc.

| Mẩu dữ liệu | Trên điện thoại | Ở server | Vì sao |
|---|---|---|---|
| **Chìa khóa đăng nhập** (token) | **Có**, giữ bản gốc. Phải để ở nơi lưu an toàn của điện thoại, không để lẫn trong dữ liệu thường | **Có**, chỉ giữ bản mã hóa một chiều (bảng `refresh_tokens`) | Điện thoại cần chìa để khỏi nhập mã mỗi lần. Server giữ bản đối chiếu để nhận ra chìa thật và thu hồi khi khách đăng xuất, xóa tài khoản hoặc mất máy |
| **Giỏ hàng tạm** | **Chỉ ở điện thoại** | Không có (không có bảng giỏ) | Giỏ chưa là đơn, không cần ai khác biết. Chỉ khi khách bấm “Đặt” thì các món mới gửi lên server. Tắt app có giữ giỏ không: cần hỏi chủ quán |
| **Mã 6 số gửi qua email** (OTP) | **Không lưu.** Khách tự đọc mã từ email rồi gõ vào; app chuyển lên server để so | **Chỉ ở server** (bảng `otp_codes`, lưu dạng mã hóa một chiều) | Nếu điện thoại giữ mã đúng thì ai lấy được điện thoại hay can thiệp được app là đăng nhập được mà không cần email |
| **Đơn** | Chỉ một **bản sao để xem** (Theo dõi đơn, Lịch sử), có thể cũ nên ghi “Chưa cập nhật” khi mất mạng. Ngoài ra giữ tạm **mã yêu cầu** của lần bấm “Đặt” cho đến khi nhận được trả lời | **Bản gốc** (bảng `orders`, `order_items`) | Nhân viên, khách và bộ hẹn giờ cùng đổi trạng thái đơn; chỉ một nơi duy nhất mới biết chắc trạng thái thật. Mã yêu cầu để gửi lại không tạo đơn thứ hai |
| **Tiền** (giá, tổng tiền) | Chỉ **hiển thị** số server trả về | **Chỉ server tính và lưu** (số nguyên đồng) | Xem phần “App không được tự tính” bên dưới |
| **Giảm giá** | Chỉ hiển thị | **Chỉ server tính và lưu** (`discount_amount` trong đơn) | Như trên |
| **Điểm** | Chỉ hiển thị | **Chỉ server tính và lưu** (bảng `point_history`) | Như trên |
| **Lượt dùng voucher** | Không có | **Chỉ ở server** (đếm từ các đơn đã dùng voucher, không có cột đếm riêng) | Cần đếm chung của mọi khách, điện thoại không thể biết |
| **Mã để gửi thông báo về máy** (`push_token`) | **Có**: điện thoại nhận mã này từ dịch vụ báo của Google hoặc Apple | **Có**: điện thoại gửi lên, server giữ bản sao (bảng `devices`) | Chỉ server mới được nhờ dịch vụ gửi thông báo. Điện thoại không tự gửi thông báo cho ai. Mã bị đổi hay hết hiệu lực thì app gửi mã mới lên |

### App KHÔNG được tự tính những thứ này, và vì sao

1. **Tiền (giá, thành tiền, tổng).** Điện thoại có thể chạy bản app cũ còn giá cũ, hoặc bị người dùng can thiệp để sửa số. Chủ quán lại đổi giá bất cứ lúc nào, và chỉ server biết giá mới nhất. Nếu mỗi nơi tự tính thì sẽ ra mỗi số khác nhau. Điều này cũng là điều cấm trong `CLAUDE.md`.
2. **Giảm giá (voucher).** Hạn dùng, số lần dùng và điều kiện của voucher chỉ server nắm. Hai khách cùng dùng một voucher còn một lượt vào cùng lúc chỉ server mới phân xử được ai dùng trước. Nếu app tự trừ tiền thì khách có thể “giảm” quá mức cho phép.
3. **Điểm.** Điểm đổi được thành ly cà phê, nên có giá trị như tiền. Nếu app tự cộng thì người dùng sửa app là có điểm vô hạn. Điểm cũng theo tài khoản, mà một khách có thể dùng nhiều điện thoại; chỉ có một cuốn sổ duy nhất ở server mới không bị lệch.
4. **Số lượt voucher còn lại.** Đây là con số chung của mọi khách, điện thoại chỉ thấy phần của mình.
5. **Còn bao lâu thì đơn VietQR bị hủy (15 phút), và giờ lấy có hợp lệ không.** Đồng hồ điện thoại có thể chạy sai hoặc bị chỉnh tay. Server dùng đồng hồ của chính nó để quyết định; app chỉ hiển thị đếm lùi theo hạn giờ server gửi về.

Việc của app là **hiển thị đúng những gì server trả về**, và chặn sớm các lỗi dễ thấy (ví dụ giờ lấy ngoài 6:30–21:00) để khách đỡ chờ; nhưng server luôn kiểm tra lại.
