// Đọc ghi dữ liệu: đơn. Chỉ đọc ghi bảng, không tính toán. Mọi câu SQL dùng tham số.
import { pool } from './db.js';

export async function findOrderByRequest(userId, requestId, db = pool) {
  const { rows } = await db.query('SELECT * FROM orders WHERE user_id = $1 AND request_id = $2', [userId, requestId]);
  return rows[0] ?? null;
}

export async function findItemsOfOrder(orderId, db = pool) {
  const { rows } = await db.query('SELECT * FROM order_items WHERE order_id = $1 ORDER BY id', [orderId]);
  return rows;
}

// Lấy cả món đang ẩn để biết món nào hết. is_sellable: món bật is_visible VÀ nhóm bật is_active.
export async function findProductsByIds(ids, db = pool) {
  const { rows } = await db.query(
    `SELECT p.id, p.name, p.base_price, (p.is_visible AND c.is_active) AS is_sellable
       FROM products p JOIN categories c ON c.id = p.category_id
      WHERE p.id = ANY($1::int[])`,
    [ids],
  );
  return rows;
}

export async function findAvailableOptions(productIds, db = pool) {
  const { rows } = await db.query(
    `SELECT product_id, option_group, name, extra_price
       FROM product_options
      WHERE product_id = ANY($1::int[]) AND is_available
      ORDER BY product_id, option_group, sort_order, id`,
    [productIds],
  );
  return rows;
}

// Khóa dòng voucher tới hết giao dịch: hai khách giành lượt cuối thì phải xếp hàng, không ai dùng quá.
// Rồi đếm số đơn đã dùng voucher này (không có cột đếm riêng).
export async function lockVoucherByCode(code, db) {
  const { rows } = await db.query(
    `SELECT id, voucher_code, discount_type, discount_value, starts_at, ends_at, max_uses, is_active
       FROM vouchers WHERE upper(voucher_code) = upper($1) FOR UPDATE`,
    [code],
  );
  return withUsedCount(rows[0] ?? null, db);
}

// Như lockVoucherByCode nhưng KHÔNG khóa dòng: dùng để xem trước tiền, không giữ lượt nào của voucher.
export async function findVoucherByCode(code, db = pool) {
  const { rows } = await db.query(
    `SELECT id, voucher_code, discount_type, discount_value, starts_at, ends_at, max_uses, is_active
       FROM vouchers WHERE upper(voucher_code) = upper($1)`,
    [code],
  );
  return withUsedCount(rows[0] ?? null, db);
}

async function withUsedCount(voucher, db) {
  if (!voucher) return { voucher: null, usedCount: 0 };
  const count = await db.query('SELECT count(*)::int AS used FROM orders WHERE voucher_id = $1', [voucher.id]);
  return { voucher, usedCount: count.rows[0].used };
}

export async function insertOrder(o, db) {
  const { rows } = await db.query(
    `INSERT INTO orders (order_code, user_id, voucher_id, voucher_code, voucher_discount_type, voucher_discount_value,
                         request_id, status, payment_method, pickup_at,
                         subtotal_amount, discount_amount, total_amount, payment_deadline_at, note)
     VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, $14, $15)
     RETURNING *`,
    [
      o.order_code, o.user_id, o.voucher_id, o.voucher_code, o.voucher_discount_type, o.voucher_discount_value,
      o.request_id, o.status, o.payment_method, o.pickup_at,
      o.subtotal_amount, o.discount_amount, o.total_amount, o.payment_deadline_at, o.note ?? null,
    ],
  );
  return rows[0];
}

export async function insertOrderItems(orderId, lines, db) {
  const { rows } = await db.query(
    `INSERT INTO order_items (order_id, product_id, product_name, size_name, ice_name, sugar_name,
                              unit_price, quantity, line_amount)
     SELECT $1::int, * FROM unnest($2::int[], $3::text[], $4::text[], $5::text[], $6::text[],
                                   $7::int[], $8::int[], $9::int[])
     RETURNING *`,
    [
      orderId,
      lines.map((l) => l.product_id),
      lines.map((l) => l.product_name),
      lines.map((l) => l.size_name),
      lines.map((l) => l.ice_name),
      lines.map((l) => l.sugar_name),
      lines.map((l) => l.unit_price),
      lines.map((l) => l.quantity),
      lines.map((l) => l.line_amount),
    ],
  );
  return rows.sort((a, b) => a.id - b.id);
}

// ---- Phần 3: xem, hủy, nhận đơn ----

export async function findOrderById(id, db = pool) {
  const { rows } = await db.query('SELECT * FROM orders WHERE id = $1', [id]);
  return rows[0] ?? null;
}

// Khóa dòng đơn tới hết giao dịch: khách bấm Hủy và nhân viên bấm Nhận cùng lúc thì xếp hàng, bên đến trước thắng.
export async function lockOrderById(id, db) {
  const { rows } = await db.query('SELECT * FROM orders WHERE id = $1 FOR UPDATE', [id]);
  return rows[0] ?? null;
}

// Đơn của một khách, có thể lọc theo trạng thái (status, hoặc null là mọi trạng thái), chia trang.
// Hai câu SQL cố định cho hai chiều sắp xếp, nên vẫn dùng được mục lục (user_id, created_at giảm dần).
// Thêm id vào cuối để thứ tự luôn xác định: hai đơn cùng giờ không nhảy qua lại giữa các trang.
// Chỉ có giá trị tham số (userId, status, limit, offset) đi vào câu SQL, không ghép chuỗi.
const ORDERS_NEWEST_FIRST = `SELECT * FROM orders WHERE user_id = $1 AND ($2::text IS NULL OR status = $2)
                              ORDER BY created_at DESC, id DESC LIMIT $3 OFFSET $4`;
const ORDERS_OLDEST_FIRST = `SELECT * FROM orders WHERE user_id = $1 AND ($2::text IS NULL OR status = $2)
                              ORDER BY created_at ASC, id ASC LIMIT $3 OFFSET $4`;

export async function listOrdersOfUser(userId, { status = null, newestFirst = true, limit, offset }, db = pool) {
  const { rows } = await db.query(newestFirst ? ORDERS_NEWEST_FIRST : ORDERS_OLDEST_FIRST, [userId, status, limit, offset]);
  return rows;
}

// Tổng số đơn của khách SAU KHI lọc theo trạng thái (cùng điều kiện với câu lấy trang).
export async function countOrdersOfUser(userId, status = null, db = pool) {
  const { rows } = await db.query(
    'SELECT count(*)::int AS total FROM orders WHERE user_id = $1 AND ($2::text IS NULL OR status = $2)',
    [userId, status],
  );
  return rows[0].total;
}

// Đơn của quầy ở các trạng thái `statuses`, xếp theo giờ lấy. Riêng đơn Đã xong (`ready`) chỉ lấy
// đơn có giờ lấy trong [readyFrom, readyTo): chưa có trạng thái "đã giao" nên đơn xong cũ sẽ nằm mãi.
export async function listOrdersForCounter(statuses, readyFrom, readyTo, db = pool) {
  const { rows } = await db.query(
    `SELECT * FROM orders
      WHERE status = ANY($1::text[])
        AND (status <> 'ready' OR (pickup_at >= $2 AND pickup_at < $3))
      ORDER BY pickup_at, id`,
    [statuses, readyFrom, readyTo],
  );
  return rows;
}

// Đang pha -> Đã xong.
export async function markOrderReady(id, db) {
  const { rows } = await db.query(
    `UPDATE orders SET status = 'ready', updated_at = now() WHERE id = $1 RETURNING *`,
    [id],
  );
  return rows[0];
}

export async function findItemsOfOrders(orderIds, db = pool) {
  if (orderIds.length === 0) return [];
  const { rows } = await db.query(
    'SELECT * FROM order_items WHERE order_id = ANY($1::int[]) ORDER BY order_id, id',
    [orderIds],
  );
  return rows;
}

export async function markOrderCancelled(id, reason, db) {
  const { rows } = await db.query(
    `UPDATE orders SET status = 'cancelled', cancelled_at = now(), cancel_reason = $2, updated_at = now()
      WHERE id = $1 RETURNING *`,
    [id, reason],
  );
  return rows[0];
}

export async function markOrderAccepted(id, db) {
  const { rows } = await db.query(
    `UPDATE orders SET status = 'preparing', accepted_at = now(), updated_at = now()
      WHERE id = $1 RETURNING *`,
    [id],
  );
  return rows[0];
}
