// Tính toán: xem trước tiền của một giỏ (docs/api.md, việc 8a). Dùng đúng các hàm tính tiền của việc đặt đơn
// nhưng KHÔNG ghi gì: không tạo đơn, không khóa dòng voucher, không giữ lượt voucher.
import { pool } from '../data/db.js';
import { findAvailableOptions, findProductsByIds, findVoucherByCode } from '../data/orders.js';
import { applyVoucher, groupOptions, priceItems, sumLines } from './pricing.js';
import { RuleError } from './rule-error.js';

export const voucherTooMany = (retryAfterSeconds) =>
  new RuleError(
    'VOUCHER_TOO_MANY',
    `Bạn nhập sai mã giảm giá quá nhiều lần. Hãy thử lại sau ${Math.ceil(retryAfterSeconds / 60)} phút.`,
    { retry_after_seconds: retryAfterSeconds },
  );

// request: { items, voucher_code } đã được kiểm dạng. limiter + userId: giới hạn số lần nhập SAI mã của từng khách.
// Chỉ đếm lần mã sai: khách đã áp mã đúng rồi đổi số lượng nhiều lần không bị tính.
export async function previewOrder(request, { limiter = null, userId = null, now = new Date(), db = pool } = {}) {
  const limiterKey = userId == null ? null : `voucher:${userId}`;

  // Đang bị khóa thì từ chối ngay khi có mã, kể cả mã đúng, để không ai dò được mã bằng cách thử liên tục.
  if (request.voucher_code && limiter && limiterKey) {
    const state = limiter.peek(limiterKey);
    if (!state.ok) throw voucherTooMany(state.retryAfterSeconds);
  }

  // Giá lấy từ thực đơn trong cơ sở dữ liệu, giống hệt lúc đặt đơn (không tin app).
  const productIds = [...new Set(request.items.map((i) => i.product_id))];
  const productsById = new Map((await findProductsByIds(productIds, db)).map((p) => [p.id, p]));
  const optionsByProduct = groupOptions(await findAvailableOptions(productIds, db));
  const lines = priceItems(request.items, productsById, optionsByProduct);
  const subtotal = sumLines(lines);

  let discount = 0;
  let voucherCode = null;
  if (request.voucher_code) {
    const { voucher, usedCount } = await findVoucherByCode(request.voucher_code, db);
    try {
      const applied = applyVoucher(voucher, usedCount, subtotal, now);
      discount = applied.discount_amount;
      voucherCode = applied.voucher_code; // viết đúng như trong cơ sở dữ liệu, dù khách gõ chữ thường
    } catch (error) {
      if (limiter && limiterKey && error instanceof RuleError && error.code === 'VOUCHER_INVALID') limiter.hit(limiterKey);
      throw error;
    }
  }

  return {
    items: lines.map((l) => ({
      product_id: l.product_id,
      product_name: l.product_name,
      size_name: l.size_name,
      ice_name: l.ice_name,
      sugar_name: l.sugar_name,
      unit_price: l.unit_price,
      quantity: l.quantity,
      line_amount: l.line_amount,
    })),
    voucher_code: voucherCode,
    subtotal_amount: subtotal,
    discount_amount: discount,
    total_amount: subtotal - discount,
  };
}
