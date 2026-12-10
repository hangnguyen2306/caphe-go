// Nhận và kiểm: đọc cách lọc và sắp xếp trong địa chỉ (?category_id=2&sort=price).
// Chỉ nhận đúng các cách đã khai báo. Tên lạ hoặc giá trị lạ đều bị từ chối bằng câu tiếng Việt.
import { validationFailed } from './errors.js';

const MAX_INT = 2147483647;

// spec: { tên: { type: 'int' } | { type: 'text', max } | { type: 'enum', values: [...] } }
// Trả về { tên: giá trị } cho các tên có gửi; tên không gửi thì không có trong kết quả.
export function parseQuery(query, spec) {
  const allowed = Object.keys(spec);
  // Đối tượng không có "tổ tiên": nếu không, gán vào ô tên "__proto__" sẽ bị JavaScript lặng lẽ bỏ qua
  // và tên lạ này lọt qua mà không bị báo lỗi.
  const fields = Object.create(null);
  const out = Object.create(null);

  for (const [key, raw] of Object.entries(query)) {
    // Object.hasOwn: để "constructor" hay "__proto__" không lọt qua thành tên hợp lệ.
    if (!Object.hasOwn(spec, key)) {
      fields[key.slice(0, 50)] = `Không có cách lọc hoặc sắp xếp này. Chỉ nhận: ${allowed.join(', ')}.`;
      continue;
    }
    if (typeof raw !== 'string') {
      fields[key] = 'Chỉ nhận một giá trị.';
      continue;
    }
    const rule = spec[key];
    if (rule.type === 'int') {
      if (!/^\d{1,10}$/.test(raw) || Number(raw) < 1 || Number(raw) > MAX_INT) {
        fields[key] = 'Phải là một số nguyên dương.';
      } else {
        out[key] = Number(raw);
      }
    } else if (rule.type === 'enum') {
      if (!rule.values.includes(raw)) {
        fields[key] = `Giá trị chưa đúng. Chỉ nhận: ${rule.values.join(', ')}.`;
      } else {
        out[key] = raw;
      }
    } else {
      const text = raw.trim();
      if (text.length > rule.max) fields[key] = `Tối đa ${rule.max} ký tự.`;
      else if (text !== '') out[key] = text; // để trống thì coi như không lọc
    }
  }

  if (Object.keys(fields).length > 0) {
    throw validationFailed(fields, 'Cách lọc hoặc sắp xếp chưa đúng, bạn kiểm tra lại nhé.');
  }
  return out;
}

// Thực đơn: ?category_id=2&q=trà&sort=price&order=desc
export const MENU_QUERY = {
  category_id: { type: 'int' },
  q: { type: 'text', max: 100 },
  sort: { type: 'enum', values: ['price', 'name'] },
  order: { type: 'enum', values: ['asc', 'desc'] },
};

// Đơn của khách: ?status=preparing&sort=oldest
export const ORDERS_QUERY = {
  status: { type: 'enum', values: ['awaiting_payment', 'awaiting_accept', 'preparing', 'ready', 'cancelled'] },
  sort: { type: 'enum', values: ['newest', 'oldest'] },
};

export function parseMenuQuery(query) {
  const parsed = parseQuery(query, MENU_QUERY);
  if (parsed.order && !parsed.sort) {
    throw validationFailed({ order: 'order cần đi kèm sort (price hoặc name).' }, 'Cách lọc hoặc sắp xếp chưa đúng, bạn kiểm tra lại nhé.');
  }
  return {
    categoryId: parsed.category_id ?? null,
    search: parsed.q ?? null,
    sort: parsed.sort ?? null,
    order: parsed.order ?? 'asc',
  };
}

export function parseOrdersQuery(query) {
  const parsed = parseQuery(query, ORDERS_QUERY);
  return { status: parsed.status ?? null, newestFirst: (parsed.sort ?? 'newest') === 'newest' };
}
