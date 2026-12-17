-- CàPhê Go: dữ liệu mẫu cho máy phát triển.
-- CẢNH BÁO: file này XÓA SẠCH dữ liệu của cả 12 bảng rồi nạp lại từ đầu. Không chạy trên dữ liệu thật.
-- Chạy lại bao nhiêu lần cũng ra đúng một bộ dữ liệu (số id cũng bắt đầu lại từ 1).
-- Giờ giấc tính theo lúc chạy (now()), để voucher "còn hạn" và đơn "chờ thanh toán" luôn đúng nghĩa.
-- Cần nạp api/db/schema.sql trước.
--
-- Các con số dưới đây là dữ liệu mẫu, chưa phải số thật của quán:
--   mức đá, mức đường, giá size L (+10000), cách tính điểm (1 điểm cho mỗi 10.000đ),
--   cách làm tròn khi giảm theo phần trăm: cần hỏi chủ quán.

BEGIN;

-- 0. Làm sạch: xóa mọi dòng của 12 bảng và đặt lại bộ đếm id.
TRUNCATE users, otp_codes, refresh_tokens, categories, products, product_options,
         vouchers, orders, order_items, point_history, devices, notifications
  RESTART IDENTITY;

-- 1. Tài khoản: 1 chủ quán, 1 nhân viên, 2 khách (Lan có đơn, Bảo chưa có đơn nào).
INSERT INTO users (email, role) VALUES
  ('chuquan@example.com',  'owner'),
  ('nhanvien@example.com', 'staff'),
  ('lan@example.com',      'customer'),
  ('bao@example.com',      'customer');

-- 2. Bốn nhóm món.
INSERT INTO categories (name, sort_order) VALUES
  ('Cà phê', 1),
  ('Trà',    2),
  ('Đá xay', 3),
  ('Bánh',   4);

-- 3. Hai mươi món, mỗi nhóm 5 món.
--    Một món tên rất dài (để thử giao diện không tràn chữ), một món đang hết hàng (is_visible = false).
INSERT INTO products (category_id, name, description, base_price, is_visible, sort_order)
SELECT c.id, m.ten, m.mo_ta, m.gia, m.dang_ban, m.thu_tu
FROM (VALUES
  ('Cà phê', 'Cà phê đen đá',   'Cà phê phin đậm, uống với đá.',          25000, true, 1),
  ('Cà phê', 'Cà phê sữa đá',   'Cà phê phin pha sữa đặc.',                29000, true, 2),
  ('Cà phê', 'Bạc xỉu',         'Nhiều sữa, ít cà phê.',                   32000, true, 3),
  ('Cà phê', 'Cà phê muối',     'Cà phê với lớp kem muối béo mặn.',        35000, true, 4),
  ('Cà phê', 'Cà phê cốt dừa',  'Cà phê xay cùng cốt dừa.',                39000, true, 5),
  ('Trà',    'Trà đào cam sả',  'Trà đen, đào miếng, cam và sả.',          35000, true, 1),
  ('Trà',    'Trà vải',         'Trà xanh với vải thiều.',                 35000, true, 2),
  ('Trà',    'Trà sen vàng',    'Trà ô long, hạt sen và kem sữa.',         39000, true, 3),
  ('Trà',    'Trà ô long sữa',  'Trà ô long rang pha sữa tươi.',           35000, true, 4),
  ('Trà',    'Trà tắc mật ong', 'Trà xanh, tắc tươi và mật ong.',          29000, true, 5),
  ('Đá xay', 'Matcha đá xay',   'Bột trà xanh Nhật xay cùng sữa và đá.',  45000, true, 1),
  ('Đá xay', 'Cookie đá xay',   'Bánh quy socola xay cùng kem sữa.',       49000, true, 2),
  ('Đá xay', 'Cà phê đá xay',   'Cà phê phin xay cùng đá và sữa.',         45000, true, 3),
  ('Đá xay', 'Socola đá xay',   'Socola đậm xay cùng sữa và đá.',          45000, true, 4),
  ('Đá xay', 'Đá xay dâu tây kem phô mai mặn phủ bánh quy giòn và trân châu đường đen',
                                'Món tên rất dài, dùng để thử giao diện.', 55000, true, 5),
  ('Bánh',   'Bánh mì que',     'Bánh mì que pa tê nóng giòn.',            15000, true, 1),
  ('Bánh',   'Bánh croissant bơ', 'Bánh sừng bò nướng bơ.',                29000, true, 2),
  ('Bánh',   'Bánh bông lan trứng muối', 'Bông lan mềm, sốt bơ trứng muối.', 35000, true, 3),
  ('Bánh',   'Bánh tiramisu',   'Đang hết hàng nên tạm ẩn khỏi thực đơn.', 39000, false, 4),
  ('Bánh',   'Bánh flan',       'Bánh flan caramen.',                      20000, true, 5)
) AS m (nhom, ten, mo_ta, gia, dang_ban, thu_tu)
JOIN categories c ON c.name = m.nhom;

-- 4. Tùy chọn cho 15 đồ uống (Cà phê, Trà, Đá xay): size M/L, 3 mức đá, 3 mức đường. Bánh không có tùy chọn.
INSERT INTO product_options (product_id, option_group, name, extra_price, sort_order)
SELECT p.id, t.nhom_chon, t.ten, t.phu_thu, t.thu_tu
FROM products p
JOIN categories c ON c.id = p.category_id AND c.name IN ('Cà phê', 'Trà', 'Đá xay')
CROSS JOIN (VALUES
  ('size',  'M',           0,     1),
  ('size',  'L',           10000, 2),
  ('ice',   'Bình thường', 0,     1),
  ('ice',   'Ít đá',       0,     2),
  ('ice',   'Không đá',    0,     3),
  ('sugar', '100%',        0,     1),
  ('sugar', '50%',         0,     2),
  ('sugar', '0%',          0,     3)
) AS t (nhom_chon, ten, phu_thu, thu_tu);

-- 5. Ba voucher do chủ quán tạo.
--    GIAM20K: còn hạn, còn lượt (tối đa 100, mới dùng 1 lần ở đơn CG003).
--    TRUNGTHU: đã hết hạn.
--    KHAITRUONG: còn hạn nhưng hết lượt (tối đa 1, đã dùng 1 lần ở đơn CG004).
INSERT INTO vouchers (created_by_user_id, voucher_code, discount_type, discount_value, starts_at, ends_at, max_uses)
SELECT u.id, v.ma, v.loai, v.muc, v.bat_dau, v.ket_thuc, v.toi_da
FROM users u
CROSS JOIN (VALUES
  ('GIAM20K',    'amount',  20000, now() - interval '7 days',   now() + interval '30 days', 100),
  ('TRUNGTHU',   'amount',  10000, now() - interval '120 days', now() - interval '60 days', 50),
  ('KHAITRUONG', 'percent', 10,    now() - interval '90 days',  now() + interval '30 days', 1)
) AS v (ma, loai, muc, bat_dau, ket_thuc, toi_da)
WHERE u.email = 'chuquan@example.com';

-- 6. Năm đơn của Lan, mỗi đơn một trạng thái.
--    Tiền: tạm tính = tổng các dòng món (mục 7); tổng = tạm tính - giảm.
--    CG001 Chờ thanh toán (VietQR, còn hạn trả)          : 78000 + 29000 = 107000; giảm 0      -> 107000
--    CG002 Chờ nhận (tiền mặt)                           : 35000                  ; giảm 0      -> 35000
--    CG003 Đang pha (VietQR đã trả, voucher GIAM20K)     : 42000 + 45000 = 87000  ; giảm 20000  -> 67000
--    CG004 Xong (tiền mặt, voucher KHAITRUONG 10%)       : 35000 + 35000 = 70000  ; giảm 7000   -> 63000
--    CG005 Đã hủy (VietQR quá 15 phút chưa trả, hôm qua) : 45000                  ; giảm 0      -> 45000
INSERT INTO orders (order_code, user_id, voucher_id, voucher_code, voucher_discount_type, voucher_discount_value,
                    request_id, status, payment_method, pickup_at,
                    subtotal_amount, discount_amount, total_amount,
                    payment_deadline_at, paid_at, accepted_at, cancelled_at, cancel_reason, created_at, updated_at)
SELECT d.ma_don, u.id, v.id, v.voucher_code, v.discount_type, v.discount_value,
       d.ma_yeu_cau::uuid, d.trang_thai, d.cach_tra, d.gio_lay,
       d.tam_tinh, d.giam, d.tong,
       d.han_tra, d.gio_tra, d.gio_nhan, d.gio_huy, d.ly_do_huy, d.gio_dat, d.gio_dat
FROM (VALUES
  ('CG001', NULL,         '00000000-0000-4000-8000-000000000001', 'awaiting_payment', 'vietqr',
   now() + interval '30 minutes', 107000, 0,     107000,
   now() + interval '10 minutes', NULL::timestamptz, NULL::timestamptz, NULL::timestamptz, NULL,
   now() - interval '5 minutes'),
  ('CG002', NULL,         '00000000-0000-4000-8000-000000000002', 'awaiting_accept',  'cash',
   now() + interval '20 minutes', 35000,  0,     35000,
   NULL, NULL, NULL, NULL, NULL,
   now() - interval '10 minutes'),
  ('CG003', 'GIAM20K',    '00000000-0000-4000-8000-000000000003', 'preparing',        'vietqr',
   now() + interval '5 minutes',  87000,  20000, 67000,
   now() - interval '10 minutes', now() - interval '22 minutes', now() - interval '15 minutes', NULL, NULL,
   now() - interval '25 minutes'),
  ('CG004', 'KHAITRUONG', '00000000-0000-4000-8000-000000000004', 'ready',            'cash',
   now() - interval '5 minutes',  70000,  7000,  63000,
   NULL, NULL, now() - interval '30 minutes', NULL, NULL,
   now() - interval '40 minutes'),
  ('CG005', NULL,         '00000000-0000-4000-8000-000000000005', 'cancelled',        'vietqr',
   now() - interval '1 day' + interval '30 minutes', 45000, 0, 45000,
   now() - interval '1 day' + interval '15 minutes', NULL, NULL, now() - interval '1 day' + interval '15 minutes', 'payment_timeout',
   now() - interval '1 day')
) AS d (ma_don, ma_voucher, ma_yeu_cau, trang_thai, cach_tra, gio_lay, tam_tinh, giam, tong,
        han_tra, gio_tra, gio_nhan, gio_huy, ly_do_huy, gio_dat)
JOIN users u ON u.email = 'lan@example.com'
LEFT JOIN vouchers v ON v.voucher_code = d.ma_voucher;

-- 7. Các dòng món, chép lại tên, tùy chọn và giá lúc bán (giá một ly đã gồm phụ thu size L +10000).
INSERT INTO order_items (order_id, product_id, product_name, size_name, ice_name, sugar_name, unit_price, quantity, line_amount, created_at)
SELECT o.id, p.id, p.name, i.size, i.da, i.duong, i.gia_ly, i.so_luong, i.thanh_tien, o.created_at
FROM (VALUES
  ('CG001', 'Cà phê sữa đá',            'L', 'Ít đá',       '50%',  39000, 2, 78000),
  ('CG001', 'Bánh croissant bơ',        NULL, NULL,         NULL,   29000, 1, 29000),
  ('CG002', 'Trà đào cam sả',           'M', 'Bình thường', '100%', 35000, 1, 35000),
  ('CG003', 'Bạc xỉu',                  'L', 'Bình thường', '100%', 42000, 1, 42000),
  ('CG003', 'Matcha đá xay',            'M', 'Ít đá',       '50%',  45000, 1, 45000),
  ('CG004', 'Cà phê muối',              'M', 'Bình thường', '50%',  35000, 1, 35000),
  ('CG004', 'Bánh bông lan trứng muối', NULL, NULL,         NULL,   35000, 1, 35000),
  ('CG005', 'Trà vải',                  'L', 'Không đá',    '0%',   45000, 1, 45000)
) AS i (ma_don, ten_mon, size, da, duong, gia_ly, so_luong, thanh_tien)
JOIN orders o   ON o.order_code = i.ma_don
JOIN products p ON p.name = i.ten_mon;

-- 8. Lịch sử điểm của Lan: tặng 10 điểm khi mở tài khoản, cộng 6 điểm từ đơn CG004 (63000đ, 1 điểm cho mỗi 10.000đ).
--    Điểm hiện có = tổng các dòng = 16. Bảo chưa có điểm.
INSERT INTO point_history (user_id, order_id, points, reason, created_at)
SELECT u.id, o.id, d.diem, d.ly_do, d.luc
FROM (VALUES
  (NULL,    10, 'adjusted', now() - interval '30 days'),
  ('CG004', 6,  'earned',   now() - interval '5 minutes')
) AS d (ma_don, diem, ly_do, luc)
JOIN users u ON u.email = 'lan@example.com'
LEFT JOIN orders o ON o.order_code = d.ma_don;

-- 9. Điện thoại của Lan (mã nhận thông báo là mã giả).
INSERT INTO devices (user_id, push_token, platform)
SELECT id, 'ma-gia-push-token-lan-android-0001', 'android' FROM users WHERE email = 'lan@example.com';

-- 10. Thông báo của Lan.
INSERT INTO notifications (user_id, order_id, type, title, body, read_at, sent_at, created_at)
SELECT u.id, o.id, n.loai, n.tieu_de, n.noi_dung, n.gio_doc, n.gio_gui, n.gio_gui
FROM (VALUES
  ('CG003', 'order_accepted',  'Đơn CG003 đã được nhận',  'Quán đang pha đồ uống của bạn.',
   NULL::timestamptz,                now() - interval '15 minutes'),
  ('CG004', 'order_ready',     'Đơn CG004 đã xong',       'Mời bạn tới quầy, đưa mã đơn CG004 để lấy món.',
   NULL,                             now() - interval '5 minutes'),
  ('CG005', 'order_cancelled', 'Đơn CG005 đã bị hủy',     'Quá 15 phút chưa chuyển khoản nên đơn đã tự hủy.',
   now() - interval '1 day' + interval '20 minutes', now() - interval '1 day' + interval '15 minutes')
) AS n (ma_don, loai, tieu_de, noi_dung, gio_doc, gio_gui)
JOIN users u  ON u.email = 'lan@example.com'
JOIN orders o ON o.order_code = n.ma_don;

COMMIT;
