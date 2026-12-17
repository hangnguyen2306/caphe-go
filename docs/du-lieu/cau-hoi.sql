-- CàPhê Go: bốn câu hỏi dữ liệu. Chỉ đọc (SELECT), không thay đổi gì.
-- Chạy: psql -f docs/du-lieu/cau-hoi.sql (giờ hiển thị theo giờ Việt Nam).

-- 1. Hôm nay (theo giờ Việt Nam) mỗi nhóm món thu được bao nhiêu tiền hàng, không tính đơn đã hủy; tiền tính theo dòng món, trước khi trừ voucher.
SELECT c.name                          AS nhom_mon,
       coalesce(sum(d.line_amount), 0) AS doanh_thu_dong,
       coalesce(sum(d.quantity), 0)    AS so_ly
FROM categories c
LEFT JOIN (
  SELECT p.category_id, i.line_amount, i.quantity
  FROM order_items i
  JOIN orders o   ON o.id = i.order_id
  JOIN products p ON p.id = i.product_id
  WHERE o.status <> 'cancelled'
    AND o.created_at >= date_trunc('day', now() AT TIME ZONE 'Asia/Ho_Chi_Minh') AT TIME ZONE 'Asia/Ho_Chi_Minh'
    AND o.created_at <  (date_trunc('day', now() AT TIME ZONE 'Asia/Ho_Chi_Minh') + interval '1 day') AT TIME ZONE 'Asia/Ho_Chi_Minh'
) d ON d.category_id = c.id
GROUP BY c.id, c.name, c.sort_order
ORDER BY c.sort_order;

-- 2. Năm món bán nhiều ly nhất trong 7 ngày qua, không tính đơn đã hủy, chỉ lấy món bán được từ 5 ly trở lên.
SELECT p.name          AS mon,
       sum(i.quantity) AS so_ly
FROM order_items i
JOIN orders o   ON o.id = i.order_id
JOIN products p ON p.id = i.product_id
WHERE o.status <> 'cancelled'
  AND o.created_at >= now() - interval '7 days'
GROUP BY p.id, p.name
HAVING sum(i.quantity) >= 5
ORDER BY so_ly DESC, p.name
LIMIT 5;

-- 3. Đơn đang chờ (chờ thanh toán hoặc chờ quầy nhận) đã quá 10 phút kể từ lúc đặt, chờ lâu nhất lên trước.
SELECT o.order_code                                                  AS ma_don,
       o.status                                                      AS trang_thai,
       to_char(o.created_at AT TIME ZONE 'Asia/Ho_Chi_Minh', 'DD/MM HH24:MI') AS gio_dat_vn,
       floor(extract(epoch FROM now() - o.created_at) / 60)::int      AS so_phut_cho
FROM orders o
WHERE o.status IN ('awaiting_payment', 'awaiting_accept')
  AND o.created_at < now() - interval '10 minutes'
ORDER BY o.created_at;

-- 4. Khách (không tính nhân viên, chủ quán) chưa từng đặt đơn nào.
SELECT u.email,
       to_char(u.created_at AT TIME ZONE 'Asia/Ho_Chi_Minh', 'DD/MM/YYYY') AS ngay_tao_tai_khoan
FROM users u
WHERE u.role = 'customer'
  AND NOT EXISTS (SELECT 1 FROM orders o WHERE o.user_id = u.id)
ORDER BY u.email;
