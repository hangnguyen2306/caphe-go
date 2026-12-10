// Nhận và kiểm: kiểm mọi thứ app gửi lên khi đặt đơn. Không có trường giá nào được đọc:
// nếu app gửi thêm unit_price, total... thì bị bỏ qua, giá luôn do server lấy từ thực đơn.
import { RuleError } from '../logic/rule-error.js';
import { rules } from '../logic/rules.js';
import { validationFailed } from './errors.js';

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const ISO_WITH_ZONE = /^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}(:\d{2}(\.\d+)?)?(Z|[+-]\d{2}:\d{2})$/;
const MAX_LINES = 50;
const MAX_INT = 2147483647;

const isPlainObject = (v) => v !== null && typeof v === 'object' && !Array.isArray(v);

// Trả { request_id, pickup_at, payment_method, voucher_code, items } đã sạch và đúng kiểu.
export function parseCreateOrder(headers, body) {
  const fields = {};

  const key = headers['idempotency-key'];
  if (typeof key !== 'string' || !UUID.test(key)) {
    fields['Idempotency-Key'] = 'Thiếu mã yêu cầu hoặc mã không đúng dạng (cần dạng uuid).';
  }

  if (!isPlainObject(body)) {
    throw validationFailed({ ...fields, body: 'Thân yêu cầu phải là một đối tượng JSON.' });
  }

  let pickupAt = null;
  if (typeof body.pickup_at !== 'string' || !ISO_WITH_ZONE.test(body.pickup_at) || Number.isNaN(Date.parse(body.pickup_at))) {
    fields.pickup_at = 'Giờ lấy phải có dạng 2026-12-10T09:30:00+07:00 (kèm múi giờ).';
  } else {
    pickupAt = new Date(body.pickup_at);
  }

  if (body.payment_method !== 'cash' && body.payment_method !== 'vietqr') {
    fields.payment_method = 'Cách trả phải là cash (tiền mặt) hoặc vietqr.';
  }

  let voucherCode = null;
  if (body.voucher_code != null) {
    if (typeof body.voucher_code !== 'string' || body.voucher_code.length > 50) {
      fields.voucher_code = 'Mã giảm giá không đúng dạng.';
    } else if (body.voucher_code.trim() !== '') {
      voucherCode = body.voucher_code.trim();
    }
  }

  if (!Array.isArray(body.items)) {
    fields.items = 'Thiếu danh sách món.';
  } else if (body.items.length > MAX_LINES) {
    fields.items = `Mỗi đơn tối đa ${MAX_LINES} dòng món.`;
  }

  const items = [];
  if (Array.isArray(body.items) && body.items.length <= MAX_LINES) {
    body.items.forEach((raw, i) => {
      if (!isPlainObject(raw)) {
        fields[`items[${i}]`] = 'Mỗi dòng món phải là một đối tượng.';
        return;
      }
      if (!Number.isInteger(raw.product_id) || raw.product_id < 1 || raw.product_id > MAX_INT) {
        fields[`items[${i}].product_id`] = 'Mã món không đúng.';
      }
      for (const group of ['size', 'ice', 'sugar']) {
        const value = raw[group];
        if (value != null && (typeof value !== 'string' || value.length === 0 || value.length > 50)) {
          fields[`items[${i}].${group}`] = 'Lựa chọn không đúng dạng.';
        }
      }
      items.push({
        product_id: raw.product_id,
        size: raw.size ?? null,
        ice: raw.ice ?? null,
        sugar: raw.sugar ?? null,
        quantity: raw.quantity,
      });
    });
  }

  if (Object.keys(fields).length > 0) throw validationFailed(fields);

  if (items.length === 0) {
    throw new RuleError('EMPTY_CART', 'Giỏ đang trống, bạn chọn món rồi hãy đặt nhé.');
  }

  const badQuantity = {};
  items.forEach((item, i) => {
    if (!Number.isInteger(item.quantity) || item.quantity < rules.min_quantity || item.quantity > rules.max_quantity) {
      badQuantity[`items[${i}].quantity`] = `Số lượng mỗi món từ ${rules.min_quantity} đến ${rules.max_quantity}.`;
    }
  });
  if (Object.keys(badQuantity).length > 0) {
    throw new RuleError(
      'QUANTITY_INVALID',
      `Số lượng mỗi món phải từ ${rules.min_quantity} đến ${rules.max_quantity}.`,
      { fields: badQuantity },
    );
  }

  return {
    request_id: key.toLowerCase(),
    pickup_at: pickupAt,
    payment_method: body.payment_method,
    voucher_code: voucherCode,
    items,
  };
}
