// Kiểm phần tính toán, không cần cơ sở dữ liệu. Chạy: node --test tests/ (trong thư mục api/).
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { checkPickup } from '../src/logic/pickup.js';
import { applyVoucher, priceItems, sumLines } from '../src/logic/pricing.js';
import { rules } from '../src/logic/rules.js';

// 09:00 giờ Việt Nam ngày 2026-12-10 = 02:00 UTC.
const now = new Date('2026-12-10T09:00:00+07:00');
const at = (hhmm, day = '2026-12-10') => new Date(`${day}T${hhmm}:00+07:00`);
const code = (fn) => { try { fn(); } catch (e) { return e.code; } return null; };

test('giờ lấy hợp lệ: 30 phút nữa', () => assert.equal(code(() => checkPickup(at('09:30'), now, rules)), null));
test('giờ lấy 06:00 bị từ chối (ngoài giờ)', () => assert.equal(code(() => checkPickup(at('06:00'), now, rules)), 'PICKUP_OUTSIDE_HOURS'));
test('giờ lấy 21:30 bị từ chối (ngoài giờ)', () => assert.equal(code(() => checkPickup(at('21:30'), now, rules)), 'PICKUP_OUTSIDE_HOURS'));
test('đúng 21:00 vẫn được', () => assert.equal(code(() => checkPickup(at('21:00'), now, rules)), null));
test('chỉ sau 5 phút bị từ chối', () => assert.equal(code(() => checkPickup(at('09:05'), now, rules)), 'PICKUP_TOO_SOON'));
test('đúng 10 phút thì được', () => assert.equal(code(() => checkPickup(at('09:10'), now, rules)), null));
test('ngày mai bị từ chối', () => assert.equal(code(() => checkPickup(at('09:30', '2026-12-11'), now, rules)), 'PICKUP_OUTSIDE_HOURS'));
test('giờ đã qua trong hôm nay bị từ chối', () => assert.equal(code(() => checkPickup(at('08:00'), now, rules)), 'PICKUP_TOO_SOON'));

const opts = { size: [{ name: 'M', extra_price: 0 }, { name: 'L', extra_price: 10000 }], ice: [{ name: 'Ít đá', extra_price: 0 }], sugar: [{ name: '50%', extra_price: 0 }] };
const products = new Map([[1, { id: 1, name: 'Cà phê sữa đá', base_price: 29000, is_sellable: true }], [2, { id: 2, name: 'Bánh', base_price: 40000, is_sellable: false }]]);
const optionsByProduct = new Map([[1, opts]]);
const item = (o = {}) => ({ product_id: 1, size: 'L', ice: 'Ít đá', sugar: '50%', quantity: 2, ...o });

test('giá = giá món + phụ thu size, nhân số lượng', () => {
  const [line] = priceItems([item()], products, optionsByProduct);
  assert.equal(line.unit_price, 39000);
  assert.equal(line.line_amount, 78000);
  assert.equal(sumLines([line]), 78000);
});
test('món hết: từ chối cả đơn và nêu tên món', () => {
  try { priceItems([item(), item({ product_id: 2 })], products, optionsByProduct); assert.fail(); }
  catch (e) { assert.equal(e.code, 'PRODUCT_UNAVAILABLE'); assert.deepEqual(e.extra.products, [{ product_id: 2, name: 'Bánh' }]); }
});
test('món không có thật bị từ chối', () => assert.equal(code(() => priceItems([item({ product_id: 99 })], products, optionsByProduct)), 'PRODUCT_UNAVAILABLE'));
test('size không có bị từ chối', () => assert.equal(code(() => priceItems([item({ size: 'XL' })], products, optionsByProduct)), 'OPTION_INVALID'));
test('thiếu lựa chọn đá bị từ chối', () => assert.equal(code(() => priceItems([item({ ice: null })], products, optionsByProduct)), 'OPTION_INVALID'));

const voucher = (o = {}) => ({ id: 1, voucher_code: 'V', discount_type: 'amount', discount_value: 20000, starts_at: null, ends_at: null, max_uses: 100, is_active: true, ...o });
test('voucher giảm tiền, không vượt tạm tính', () => {
  assert.equal(applyVoucher(voucher(), 0, 74000, now).discount_amount, 20000);
  assert.equal(applyVoucher(voucher(), 0, 15000, now).discount_amount, 15000);
});
test('voucher phần trăm làm tròn xuống', () => assert.equal(applyVoucher(voucher({ discount_type: 'percent', discount_value: 10 }), 0, 74555, now).discount_amount, 7455));
test('voucher hết lượt / hết hạn / tắt / không có đều bị từ chối', () => {
  assert.equal(code(() => applyVoucher(voucher({ max_uses: 1 }), 1, 50000, now)), 'VOUCHER_INVALID');
  assert.equal(code(() => applyVoucher(voucher({ ends_at: new Date('2026-01-01T00:00:00Z') }), 0, 50000, now)), 'VOUCHER_INVALID');
  assert.equal(code(() => applyVoucher(voucher({ is_active: false }), 0, 50000, now)), 'VOUCHER_INVALID');
  assert.equal(code(() => applyVoucher(null, 0, 50000, now)), 'VOUCHER_INVALID');
});
