-- CàPhê Go: tạo một đơn cho khách Lan trong MỘT giao dịch (BEGIN ... COMMIT):
-- 1 đơn, 2 dòng món, dùng 1 voucher còn lượt, cộng điểm. Lỗi ở bất kỳ bước nào thì không có gì được lưu.
-- Tiền, giảm giá, điểm đều tính ở đây (vai trò của server), không lấy từ app.
--
-- Chạy (cần psql):
--   psql -v ON_ERROR_STOP=1 -f docs/du-lieu/tao-don.sql                      -> lưu thật (COMMIT)
--   psql -v ON_ERROR_STOP=1 -v ket_thuc=ROLLBACK -f docs/du-lieu/tao-don.sql -> chạy thử rồi hoàn lại
--   psql -v ket_thuc=ROLLBACK -v so_luong_mon_2=0 -f docs/du-lieu/tao-don.sql -> thử lỗi giữa chừng
--
-- Mã đơn CG006 và mã yêu cầu cố định: COMMIT lần thứ hai sẽ bị luật "không trùng" chặn, đó là chủ ý.
-- Cách tính điểm (1 điểm cho mỗi 10.000đ tổng tiền) là dữ liệu mẫu, cần hỏi chủ quán.

\if :{?ket_thuc}
\else
  \set ket_thuc COMMIT
\endif
\if :{?so_luong_mon_2}
\else
  \set so_luong_mon_2 1
\endif

BEGIN;

-- 1. Lấy voucher GIAM20K nếu còn bật, còn hạn, còn lượt; khóa dòng voucher để hai đơn không giành cùng một lượt cuối.
--    Không có voucher dùng được thì \gset báo lỗi và cả giao dịch dừng.
SELECT v.id AS voucher_id, v.voucher_code, v.discount_type, v.discount_value
FROM vouchers v
WHERE v.voucher_code = 'GIAM20K'
  AND v.is_active
  AND now() BETWEEN coalesce(v.starts_at, '-infinity') AND coalesce(v.ends_at, 'infinity')
  AND (v.max_uses IS NULL OR (SELECT count(*) FROM orders o WHERE o.voucher_id = v.id) < v.max_uses)
FOR UPDATE
\gset v_

-- 2. Giá một ly lúc bán = giá món + phụ thu size.
SELECT p.base_price + po.extra_price AS gia_1
FROM products p JOIN product_options po ON po.product_id = p.id AND po.option_group = 'size' AND po.name = 'L'
WHERE p.name = 'Cà phê sữa đá' AND p.is_visible
\gset
SELECT p.base_price + po.extra_price AS gia_2
FROM products p JOIN product_options po ON po.product_id = p.id AND po.option_group = 'size' AND po.name = 'M'
WHERE p.name = 'Trà đào cam sả' AND p.is_visible
\gset

-- 3. Tính tiền: thành tiền từng dòng, tạm tính, giảm (không vượt tạm tính), tổng, điểm.
SELECT :gia_1 * 1 AS thanh_tien_1, :gia_2 * :so_luong_mon_2 AS thanh_tien_2
\gset
SELECT :thanh_tien_1 + :thanh_tien_2 AS tam_tinh
\gset
SELECT CASE :'v_discount_type'
         WHEN 'amount'  THEN least(:v_discount_value, :tam_tinh)
         WHEN 'percent' THEN :tam_tinh * :v_discount_value / 100
       END AS giam
\gset
SELECT :tam_tinh - :giam AS tong, (:tam_tinh - :giam) / 10000 AS diem
\gset

-- 4. Tạo đơn (tiền mặt, chờ quầy nhận, lấy sau 30 phút), chép lại voucher lúc dùng.
INSERT INTO orders (order_code, user_id, voucher_id, voucher_code, voucher_discount_type, voucher_discount_value,
                    request_id, status, payment_method, pickup_at,
                    subtotal_amount, discount_amount, total_amount)
SELECT 'CG006', u.id, :v_voucher_id, :'v_voucher_code', :'v_discount_type', :v_discount_value,
       '00000000-0000-4000-8000-000000000006', 'awaiting_accept', 'cash', now() + interval '30 minutes',
       :tam_tinh, :giam, :tong
FROM users u WHERE u.email = 'lan@example.com'
RETURNING id AS don_id, order_code
\gset

-- 5. Dòng món thứ nhất: 1 ly Cà phê sữa đá size L.
INSERT INTO order_items (order_id, product_id, product_name, size_name, ice_name, sugar_name, unit_price, quantity, line_amount)
SELECT :don_id, p.id, p.name, 'L', 'Ít đá', '50%', :gia_1, 1, :thanh_tien_1
FROM products p WHERE p.name = 'Cà phê sữa đá';

-- 6. Dòng món thứ hai: Trà đào cam sả size M (số lượng lấy từ biến so_luong_mon_2).
INSERT INTO order_items (order_id, product_id, product_name, size_name, ice_name, sugar_name, unit_price, quantity, line_amount)
SELECT :don_id, p.id, p.name, 'M', 'Bình thường', '100%', :gia_2, :so_luong_mon_2, :thanh_tien_2
FROM products p WHERE p.name = 'Trà đào cam sả';

-- 7. Cộng điểm cho Lan từ đơn này.
INSERT INTO point_history (user_id, order_id, points, reason)
SELECT u.id, :don_id, :diem, 'earned' FROM users u WHERE u.email = 'lan@example.com';

-- 8. Xem lại đơn vừa tạo, ngay trong giao dịch.
SELECT o.order_code AS don, o.voucher_code AS voucher, o.subtotal_amount AS tam_tinh, o.discount_amount AS giam,
       o.total_amount AS tong, (SELECT sum(line_amount) FROM order_items i WHERE i.order_id = o.id) AS tong_dong_mon,
       (SELECT count(*) FROM order_items i WHERE i.order_id = o.id) AS so_dong_mon,
       (SELECT sum(points) FROM point_history h WHERE h.order_id = o.id) AS diem_cong
FROM orders o WHERE o.id = :don_id;

:ket_thuc;
