// Tính toán: giá, tổng tiền, voucher. Mọi số tiền do đây tính từ thực đơn trong cơ sở dữ liệu;
// app không gửi giá. Tiền là số nguyên đồng, không có số lẻ.
import { RuleError } from './rule-error.js';

const GROUP_LABEL = { size: 'size', ice: 'mức đá', sugar: 'mức đường' };
const GROUPS = ['size', 'ice', 'sugar'];

// productsById: Map(id -> dòng món, có is_sellable). optionsByProduct: Map(id -> {size, ice, sugar: [{name, extra_price}]}).
// Trả về các dòng món đã có giá. Có món hết thì ném lỗi cho CẢ đơn, không tạo đơn thiếu món.
export function priceItems(items, productsById, optionsByProduct) {
  const unavailable = [];
  for (const item of items) {
    const product = productsById.get(item.product_id);
    if (!product || !product.is_sellable) {
      if (!unavailable.some((u) => u.product_id === item.product_id)) {
        unavailable.push({ product_id: item.product_id, name: product?.name ?? null });
      }
    }
  }
  if (unavailable.length > 0) {
    const names = unavailable.map((u) => u.name ?? `món số ${u.product_id}`).join(', ');
    throw new RuleError('PRODUCT_UNAVAILABLE', `Món đã hết hoặc không còn bán: ${names}.`, { products: unavailable });
  }

  const invalid = [];
  const lines = items.map((item, index) => {
    const product = productsById.get(item.product_id);
    const options = optionsByProduct.get(item.product_id) ?? { size: [], ice: [], sugar: [] };
    let unitPrice = product.base_price;
    const chosen = {};
    for (const group of GROUPS) {
      const available = options[group];
      const wanted = item[group];
      if (available.length === 0) {
        if (wanted != null) invalid.push({ index, group, reason: 'Món này không có lựa chọn này' });
        chosen[group] = null;
        continue;
      }
      const match = wanted == null ? undefined : available.find((o) => o.name === wanted);
      if (!match) {
        invalid.push({ index, group, reason: wanted == null ? 'Chưa chọn' : 'Không có lựa chọn này' });
        continue;
      }
      chosen[group] = match.name;
      unitPrice += match.extra_price;
    }
    return {
      product_id: product.id,
      product_name: product.name,
      size_name: chosen.size,
      ice_name: chosen.ice,
      sugar_name: chosen.sugar,
      unit_price: unitPrice,
      quantity: item.quantity,
      line_amount: unitPrice * item.quantity,
    };
  });

  if (invalid.length > 0) {
    const first = invalid[0];
    const name = productsById.get(items[first.index].product_id).name;
    throw new RuleError(
      'OPTION_INVALID',
      `${name}: ${first.reason.toLowerCase()} cho ${GROUP_LABEL[first.group]}, bạn chọn lại nhé.`,
      { items: invalid.map((i) => ({ index: i.index, group: i.group, reason: i.reason })) },
    );
  }
  return lines;
}

// Xếp các dòng tùy chọn đọc từ cơ sở dữ liệu thành Map(món -> {size, ice, sugar}).
export function groupOptions(optionRows) {
  const byProduct = new Map();
  for (const o of optionRows) {
    if (!byProduct.has(o.product_id)) byProduct.set(o.product_id, { size: [], ice: [], sugar: [] });
    byProduct.get(o.product_id)[o.option_group].push(o);
  }
  return byProduct;
}

export function sumLines(lines) {
  return lines.reduce((total, line) => total + line.line_amount, 0);
}

// Kiểm voucher và tính tiền giảm. usedCount: số đơn đã dùng voucher này (đếm từ bảng orders).
// Giảm theo tiền không vượt tạm tính; giảm theo phần trăm làm tròn XUỐNG đồng.
export function applyVoucher(voucher, usedCount, subtotal, now) {
  const invalid = (message) => new RuleError('VOUCHER_INVALID', message);
  if (!voucher) throw invalid('Mã giảm giá không đúng.');
  if (!voucher.is_active) throw invalid('Mã giảm giá này đã ngừng áp dụng.');
  if (voucher.starts_at && now < voucher.starts_at) throw invalid('Mã giảm giá chưa đến ngày dùng.');
  if (voucher.ends_at && now > voucher.ends_at) throw invalid('Mã giảm giá đã hết hạn.');
  if (voucher.max_uses != null && usedCount >= voucher.max_uses) throw invalid('Mã giảm giá đã hết lượt dùng.');

  const discount =
    voucher.discount_type === 'percent'
      ? Math.floor((subtotal * voucher.discount_value) / 100)
      : Math.min(voucher.discount_value, subtotal);
  return {
    discount_amount: discount,
    voucher_id: voucher.id,
    voucher_code: voucher.voucher_code,
    voucher_discount_type: voucher.discount_type,
    voucher_discount_value: voucher.discount_value,
  };
}
