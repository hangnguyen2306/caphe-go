// Tính toán: các bước đặt đơn, ghi đủ hoặc không ghi gì (một giao dịch).
import { randomInt } from 'node:crypto';
import { inTransaction, pool } from '../data/db.js';
import {
  findAvailableOptions, findItemsOfOrder, findOrderByRequest, findProductsByIds,
  insertOrder, insertOrderItems, lockVoucherByCode,
} from '../data/orders.js';
import { toOrderView, isSameRequest } from './order-view.js';
import { checkPickup } from './pickup.js';
import { applyVoucher, groupOptions, priceItems, sumLines } from './pricing.js';
import { RuleError } from './rule-error.js';
import { rules } from './rules.js';

// Mã đơn ngắn dễ đọc ở quầy: CG + 5 ký tự, bỏ các ký tự dễ nhầm (0/O, 1/I).
const CODE_CHARS = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
const newOrderCode = () => 'CG' + Array.from({ length: 5 }, () => CODE_CHARS[randomInt(CODE_CHARS.length)]).join('');

const isUniqueViolation = (error, constraint) => error?.code === '23505' && error.constraint === constraint;

async function viewOfExisting(order, request, db) {
  const items = await findItemsOfOrder(order.id, db);
  if (!isSameRequest(order, items, request)) {
    throw new RuleError(
      'REQUEST_ID_REUSED',
      'Mã yêu cầu này đã dùng cho một đơn khác. Bạn bấm đặt lại để tạo mã mới nhé.',
    );
  }
  return { order: toOrderView(order, items), created: false };
}

async function createOrder(userId, request, now, db) {
  // 1. Gửi lại cùng mã yêu cầu: trả đơn cũ, không kiểm lại giờ hay món (thực đơn có thể đã đổi).
  const existing = await findOrderByRequest(userId, request.request_id, db);
  if (existing) return viewOfExisting(existing, request, db);

  // 2. Kiểm luật giờ lấy.
  checkPickup(request.pickup_at, now, rules);

  // 3. Lấy giá từ thực đơn trong cơ sở dữ liệu (không tin app), kiểm món còn bán và tùy chọn.
  const productIds = [...new Set(request.items.map((i) => i.product_id))];
  const productRows = await findProductsByIds(productIds, db);
  const optionRows = await findAvailableOptions(productIds, db);
  const productsById = new Map(productRows.map((p) => [p.id, p]));
  const optionsByProduct = groupOptions(optionRows);
  const lines = priceItems(request.items, productsById, optionsByProduct);
  const subtotal = sumLines(lines);

  // 4. Voucher (nếu có): khóa dòng, đếm lượt đã dùng, tính giảm.
  let voucher = {
    discount_amount: 0, voucher_id: null, voucher_code: null,
    voucher_discount_type: null, voucher_discount_value: null,
  };
  if (request.voucher_code) {
    const locked = await lockVoucherByCode(request.voucher_code, db);
    voucher = applyVoucher(locked.voucher, locked.usedCount, subtotal, now);
  }

  // 5. Ghi đơn và các dòng món.
  const isVietqr = request.payment_method === 'vietqr';
  const order = await insertOrder(
    {
      order_code: newOrderCode(),
      user_id: userId,
      ...voucher,
      request_id: request.request_id,
      status: isVietqr ? 'awaiting_payment' : 'awaiting_accept',
      payment_method: request.payment_method,
      pickup_at: request.pickup_at,
      subtotal_amount: subtotal,
      total_amount: subtotal - voucher.discount_amount,
      payment_deadline_at: isVietqr ? new Date(now.getTime() + rules.payment_timeout_minutes * 60 * 1000) : null,
      note: request.note ?? null,
    },
    db,
  );
  const items = await insertOrderItems(order.id, lines, db);
  return { order: toOrderView(order, items), created: true };
}

// Trả { order, created }. created=false nghĩa là đơn cũ được trả lại do gửi lặp.
export async function placeOrder(userId, request, now = new Date()) {
  for (let attempt = 0; attempt < 5; attempt += 1) {
    try {
      return await inTransaction((db) => createOrder(userId, request, now, db));
    } catch (error) {
      // Trùng mã đơn ngẫu nhiên (rất hiếm): thử lại với mã khác.
      if (isUniqueViolation(error, 'orders_order_code_unique')) continue;
      // Hai yêu cầu cùng mã đến cùng lúc: bên đến sau đọc lại đơn của bên đến trước.
      if (isUniqueViolation(error, 'orders_request_unique')) {
        const existing = await findOrderByRequest(userId, request.request_id, pool);
        if (existing) return viewOfExisting(existing, request, pool);
      }
      throw error;
    }
  }
  throw new Error('Không tạo được mã đơn không trùng sau 5 lần thử.');
}
