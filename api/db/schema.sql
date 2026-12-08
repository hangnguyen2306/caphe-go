-- CàPhê Go: tạo 12 bảng theo docs/erd.md.
-- Nạp: psql -v ON_ERROR_STOP=1 -f api/db/schema.sql (dừng ngay khi có lỗi).
-- Cả file chạy trong một giao dịch: lỗi ở đâu thì không bảng nào được tạo.
--
-- Quy ước:
--   * Mỗi bảng có cột id: số nguyên tự tăng, không trùng (khóa chính).
--   * Tiền: số nguyên, đơn vị đồng (integer), không âm.
--   * Thời gian: kèm múi giờ (timestamptz).
--   * Mỗi luật có tên riêng (CONSTRAINT ...) để khi báo lỗi biết ngay luật nào.
--   * Khi xóa một dòng còn bị trỏ tới:
--       - dữ liệu bán hàng (khách có đơn, đơn, món, voucher, nhóm món): ON DELETE RESTRICT, chặn không cho xóa;
--       - dữ liệu phụ (dòng món trong đơn, tùy chọn món, máy của khách, phiên đăng nhập, thông báo): ON DELETE CASCADE, xóa theo.
--   * Bảng được trỏ tới thì tạo trước.

BEGIN;

-- 1. users: tài khoản (khách, nhân viên quầy, chủ quán)
CREATE TABLE users (
  id          integer GENERATED ALWAYS AS IDENTITY,
  email       text        NOT NULL,
  role        text        NOT NULL DEFAULT 'customer',
  created_at  timestamptz NOT NULL DEFAULT now(),
  updated_at  timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT users_pk                PRIMARY KEY (id),
  CONSTRAINT users_email_unique      UNIQUE (email),
  CONSTRAINT users_email_lowercase   CHECK (email = lower(email)),
  CONSTRAINT users_email_format      CHECK (email ~ '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$'),
  CONSTRAINT users_role_allowed      CHECK (role IN ('customer', 'staff', 'owner'))
);

-- 2. otp_codes: mã đăng nhập 6 số. Cố ý KHÔNG nối với users (khách mới chưa có tài khoản).
CREATE TABLE otp_codes (
  id          integer GENERATED ALWAYS AS IDENTITY,
  email       text        NOT NULL,
  code_hash   text        NOT NULL,
  expires_at  timestamptz NOT NULL,
  attempts    integer     NOT NULL DEFAULT 0,
  used_at     timestamptz,
  created_at  timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT otp_codes_pk                    PRIMARY KEY (id),
  CONSTRAINT otp_codes_email_lowercase       CHECK (email = lower(email)),
  CONSTRAINT otp_codes_attempts_not_negative CHECK (attempts >= 0),
  CONSTRAINT otp_codes_expires_after_created CHECK (expires_at > created_at)
);
-- Mục lục: lúc đăng nhập tìm mã mới nhất của một email.
CREATE INDEX otp_codes_email_created_idx ON otp_codes (email, created_at DESC);

-- 3. refresh_tokens: phiên đăng nhập. Dữ liệu phụ: xóa khách thì xóa theo.
CREATE TABLE refresh_tokens (
  id          integer GENERATED ALWAYS AS IDENTITY,
  user_id     integer     NOT NULL,
  token_hash  text        NOT NULL,
  expires_at  timestamptz NOT NULL,
  revoked_at  timestamptz,
  created_at  timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT refresh_tokens_pk                PRIMARY KEY (id),
  CONSTRAINT refresh_tokens_user_fk           FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE,
  CONSTRAINT refresh_tokens_token_hash_unique UNIQUE (token_hash),
  CONSTRAINT refresh_tokens_expires_after_created CHECK (expires_at > created_at)
);
-- Mục lục: thu hồi mọi phiên của một khách (đăng xuất, xóa tài khoản).
CREATE INDEX refresh_tokens_user_idx ON refresh_tokens (user_id);

-- 4. categories: nhóm món
CREATE TABLE categories (
  id          integer GENERATED ALWAYS AS IDENTITY,
  name        text        NOT NULL,
  sort_order  integer     NOT NULL DEFAULT 0,
  is_active   boolean     NOT NULL DEFAULT true,
  created_at  timestamptz NOT NULL DEFAULT now(),
  updated_at  timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT categories_pk             PRIMARY KEY (id),
  CONSTRAINT categories_name_not_blank CHECK (btrim(name) <> '')
);

-- 5. products: món. Nhóm còn món thì không cho xóa nhóm.
CREATE TABLE products (
  id           integer GENERATED ALWAYS AS IDENTITY,
  category_id  integer     NOT NULL,
  name         text        NOT NULL,
  description  text,
  base_price   integer     NOT NULL,
  image_url    text,
  is_visible   boolean     NOT NULL DEFAULT true,
  sort_order   integer     NOT NULL DEFAULT 0,
  created_at   timestamptz NOT NULL DEFAULT now(),
  updated_at   timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT products_pk                    PRIMARY KEY (id),
  CONSTRAINT products_category_fk           FOREIGN KEY (category_id) REFERENCES categories (id) ON DELETE RESTRICT,
  CONSTRAINT products_name_not_blank        CHECK (btrim(name) <> ''),
  CONSTRAINT products_base_price_not_negative CHECK (base_price >= 0)
);
-- Mục lục: trang chủ lấy món theo nhóm, đúng thứ tự hiện.
CREATE INDEX products_category_sort_idx ON products (category_id, sort_order);

-- 6. product_options: tùy chọn của món (size, đá, đường). Dữ liệu phụ: xóa món thì xóa theo
--    (món đã bán thì chính món bị chặn xóa, xem order_items).
CREATE TABLE product_options (
  id            integer GENERATED ALWAYS AS IDENTITY,
  product_id    integer     NOT NULL,
  option_group  text        NOT NULL,
  name          text        NOT NULL,
  extra_price   integer     NOT NULL DEFAULT 0,
  sort_order    integer     NOT NULL DEFAULT 0,
  is_available  boolean     NOT NULL DEFAULT true,
  created_at    timestamptz NOT NULL DEFAULT now(),
  updated_at    timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT product_options_pk                 PRIMARY KEY (id),
  CONSTRAINT product_options_product_fk         FOREIGN KEY (product_id) REFERENCES products (id) ON DELETE CASCADE,
  CONSTRAINT product_options_group_allowed      CHECK (option_group IN ('size', 'ice', 'sugar')),
  CONSTRAINT product_options_name_not_blank     CHECK (btrim(name) <> ''),
  CONSTRAINT product_options_extra_price_not_negative CHECK (extra_price >= 0),
  -- Luật này cũng là mục lục: tìm tùy chọn theo món đi thẳng vào đây, không cần mục lục riêng.
  CONSTRAINT product_options_unique_per_product UNIQUE (product_id, option_group, name)
);

-- 7. vouchers: voucher giảm giá. Các cột giảm giá là [ĐOÁN] trong erd.md, chờ chủ quán.
CREATE TABLE vouchers (
  id                  integer GENERATED ALWAYS AS IDENTITY,
  created_by_user_id  integer     NOT NULL,
  voucher_code        text        NOT NULL,
  discount_type       text        NOT NULL,
  discount_value      integer     NOT NULL,
  starts_at           timestamptz,
  ends_at             timestamptz,
  max_uses            integer,
  is_active           boolean     NOT NULL DEFAULT true,
  created_at          timestamptz NOT NULL DEFAULT now(),
  updated_at          timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT vouchers_pk                  PRIMARY KEY (id),
  CONSTRAINT vouchers_created_by_fk       FOREIGN KEY (created_by_user_id) REFERENCES users (id) ON DELETE RESTRICT,
  CONSTRAINT vouchers_code_unique         UNIQUE (voucher_code),
  CONSTRAINT vouchers_discount_type_allowed CHECK (discount_type IN ('percent', 'amount')),
  CONSTRAINT vouchers_discount_value_range  CHECK (discount_value > 0 AND (discount_type <> 'percent' OR discount_value <= 100)),
  CONSTRAINT vouchers_period_valid        CHECK (starts_at IS NULL OR ends_at IS NULL OR starts_at < ends_at),
  CONSTRAINT vouchers_max_uses_positive   CHECK (max_uses IS NULL OR max_uses > 0)
);
-- Mục lục: khóa ngoại; xem các voucher một chủ quán đã tạo, và để kiểm tra nhanh khi xóa tài khoản.
CREATE INDEX vouchers_created_by_idx ON vouchers (created_by_user_id);

-- 8. orders: đơn. Phải trỏ tới khách có thật; khách đang có đơn thì không cho xóa khách.
CREATE TABLE orders (
  id                      integer GENERATED ALWAYS AS IDENTITY,
  order_code              text        NOT NULL,
  user_id                 integer     NOT NULL,
  voucher_id              integer,
  voucher_code            text,
  voucher_discount_type   text,
  voucher_discount_value  integer,
  request_id              uuid        NOT NULL,
  status                  text        NOT NULL,
  payment_method          text        NOT NULL,
  pickup_at               timestamptz NOT NULL,
  subtotal_amount         integer     NOT NULL,
  discount_amount         integer     NOT NULL DEFAULT 0,
  total_amount            integer     NOT NULL,
  payment_deadline_at     timestamptz,
  paid_at                 timestamptz,
  accepted_at             timestamptz,
  cancelled_at            timestamptz,
  cancel_reason           text,
  created_at              timestamptz NOT NULL DEFAULT now(),
  updated_at              timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT orders_pk                    PRIMARY KEY (id),
  CONSTRAINT orders_user_fk               FOREIGN KEY (user_id)    REFERENCES users (id)    ON DELETE RESTRICT,
  CONSTRAINT orders_voucher_fk            FOREIGN KEY (voucher_id) REFERENCES vouchers (id) ON DELETE RESTRICT,
  CONSTRAINT orders_order_code_unique     UNIQUE (order_code),
  -- Gửi lại cùng mã yêu cầu thì không tạo đơn thứ hai.
  CONSTRAINT orders_request_unique        UNIQUE (user_id, request_id),
  CONSTRAINT orders_status_allowed        CHECK (status IN ('awaiting_payment', 'awaiting_accept', 'preparing', 'ready', 'cancelled')),
  CONSTRAINT orders_payment_method_allowed CHECK (payment_method IN ('cash', 'vietqr')),
  CONSTRAINT orders_amounts_not_negative  CHECK (subtotal_amount >= 0 AND discount_amount >= 0 AND total_amount >= 0),
  CONSTRAINT orders_discount_within_subtotal CHECK (discount_amount <= subtotal_amount),
  CONSTRAINT orders_total_matches         CHECK (total_amount = subtotal_amount - discount_amount),
  -- Bốn cột voucher cùng trống (không dùng voucher) hoặc cùng có.
  CONSTRAINT orders_voucher_snapshot_complete CHECK (num_nonnulls(voucher_id, voucher_code, voucher_discount_type, voucher_discount_value) IN (0, 4)),
  CONSTRAINT orders_voucher_type_allowed  CHECK (voucher_discount_type IS NULL OR voucher_discount_type IN ('percent', 'amount')),
  -- Chỉ đơn VietQR mới có hạn trả 15 phút.
  CONSTRAINT orders_deadline_only_vietqr  CHECK ((payment_method = 'vietqr') = (payment_deadline_at IS NOT NULL)),
  -- Đơn Đã hủy phải có giờ hủy và lý do; đơn chưa hủy thì không có.
  CONSTRAINT orders_cancel_fields_match   CHECK ((status = 'cancelled') = (cancelled_at IS NOT NULL) AND (cancelled_at IS NULL) = (cancel_reason IS NULL)),
  CONSTRAINT orders_cancel_reason_allowed CHECK (cancel_reason IS NULL OR cancel_reason IN ('customer', 'payment_timeout'))
);
-- Mục lục: màn nhân viên hỏi liên tục "đơn Chờ nhận, xếp theo giờ lấy" (dùng nhiều nhất).
CREATE INDEX orders_status_pickup_idx ON orders (status, pickup_at);
-- Mục lục: màn Theo dõi đơn và Lịch sử lấy đơn của một khách, mới nhất trước.
CREATE INDEX orders_user_created_idx ON orders (user_id, created_at DESC);
-- Mục lục: bộ hẹn giờ mỗi phút tìm đơn VietQR quá hạn; chỉ đánh mục lục cho đơn đang Chờ thanh toán nên rất nhỏ.
CREATE INDEX orders_payment_deadline_idx ON orders (payment_deadline_at) WHERE status = 'awaiting_payment';
-- Mục lục: báo cáo ngày lấy các đơn trong một ngày (tạm tính theo giờ đặt; erd.md chưa chốt ngày đặt hay ngày lấy).
CREATE INDEX orders_created_idx ON orders (created_at);
-- Mục lục: khóa ngoại; đếm số lần một voucher đã được dùng.
CREATE INDEX orders_voucher_idx ON orders (voucher_id);

-- 9. order_items: dòng món trong đơn, chép lại tên, tùy chọn và giá lúc bán.
--    Dữ liệu phụ của đơn: xóa đơn thì xóa theo. Món đã bán thì không cho xóa món.
CREATE TABLE order_items (
  id            integer GENERATED ALWAYS AS IDENTITY,
  order_id      integer     NOT NULL,
  product_id    integer     NOT NULL,
  product_name  text        NOT NULL,
  size_name     text,
  ice_name      text,
  sugar_name    text,
  unit_price    integer     NOT NULL,
  quantity      integer     NOT NULL,
  line_amount   integer     NOT NULL,
  created_at    timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT order_items_pk                  PRIMARY KEY (id),
  CONSTRAINT order_items_order_fk            FOREIGN KEY (order_id)   REFERENCES orders (id)   ON DELETE CASCADE,
  CONSTRAINT order_items_product_fk          FOREIGN KEY (product_id) REFERENCES products (id) ON DELETE RESTRICT,
  CONSTRAINT order_items_quantity_positive   CHECK (quantity > 0),
  CONSTRAINT order_items_unit_price_not_negative CHECK (unit_price >= 0),
  CONSTRAINT order_items_line_amount_matches CHECK (line_amount = unit_price * quantity)
);
-- Mục lục: mở một đơn là lấy các dòng món của đơn đó (màn nhân viên, Theo dõi đơn).
CREATE INDEX order_items_order_idx ON order_items (order_id);
-- Mục lục: khóa ngoại; thống kê theo món, và kiểm tra nhanh "món đã bán chưa" khi chủ quán muốn xóa món.
CREATE INDEX order_items_product_idx ON order_items (product_id);

-- 10. point_history: lịch sử điểm. Điểm có giá trị như tiền nên không xóa theo: còn điểm thì chặn xóa khách, chặn xóa đơn.
CREATE TABLE point_history (
  id          integer GENERATED ALWAYS AS IDENTITY,
  user_id     integer     NOT NULL,
  order_id    integer,
  points      integer     NOT NULL,
  reason      text        NOT NULL,
  created_at  timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT point_history_pk             PRIMARY KEY (id),
  CONSTRAINT point_history_user_fk        FOREIGN KEY (user_id)  REFERENCES users (id)  ON DELETE RESTRICT,
  CONSTRAINT point_history_order_fk       FOREIGN KEY (order_id) REFERENCES orders (id) ON DELETE RESTRICT,
  CONSTRAINT point_history_points_not_zero CHECK (points <> 0),
  CONSTRAINT point_history_reason_allowed CHECK (reason IN ('earned', 'redeemed', 'refunded', 'adjusted'))
);
-- Mục lục: màn Điểm cộng các dòng của một khách.
CREATE INDEX point_history_user_idx ON point_history (user_id);
-- Mục lục: khóa ngoại; tìm điểm sinh ra từ một đơn (ví dụ khi hoàn điểm lúc hủy).
CREATE INDEX point_history_order_idx ON point_history (order_id);

-- 11. devices: máy của khách (nhận thông báo). Dữ liệu phụ: xóa khách thì xóa theo.
CREATE TABLE devices (
  id            integer GENERATED ALWAYS AS IDENTITY,
  user_id       integer     NOT NULL,
  push_token    text        NOT NULL,
  platform      text        NOT NULL,
  created_at    timestamptz NOT NULL DEFAULT now(),
  last_seen_at  timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT devices_pk                PRIMARY KEY (id),
  CONSTRAINT devices_user_fk           FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE,
  CONSTRAINT devices_push_token_unique UNIQUE (push_token),
  CONSTRAINT devices_platform_allowed  CHECK (platform IN ('android', 'ios', 'web'))
);
-- Mục lục: gửi thông báo tới mọi máy của một khách.
CREATE INDEX devices_user_idx ON devices (user_id);

-- 12. notifications: thông báo. Dữ liệu phụ của khách: xóa khách thì xóa theo.
--     Đơn là dữ liệu bán hàng: còn thông báo trỏ tới thì không cho xóa đơn.
CREATE TABLE notifications (
  id          integer GENERATED ALWAYS AS IDENTITY,
  user_id     integer     NOT NULL,
  order_id    integer,
  type        text        NOT NULL,
  title       text        NOT NULL,
  body        text        NOT NULL,
  read_at     timestamptz,
  sent_at     timestamptz,
  created_at  timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT notifications_pk           PRIMARY KEY (id),
  CONSTRAINT notifications_user_fk      FOREIGN KEY (user_id)  REFERENCES users (id)  ON DELETE CASCADE,
  CONSTRAINT notifications_order_fk     FOREIGN KEY (order_id) REFERENCES orders (id) ON DELETE RESTRICT,
  CONSTRAINT notifications_type_allowed CHECK (type IN ('order_accepted', 'order_ready', 'order_cancelled'))
);
-- Mục lục: màn Thông báo lấy thông báo của một khách, mới nhất trước.
CREATE INDEX notifications_user_created_idx ON notifications (user_id, created_at DESC);
-- Mục lục: khóa ngoại; tìm các thông báo của một đơn.
CREATE INDEX notifications_order_idx ON notifications (order_id);

COMMIT;
