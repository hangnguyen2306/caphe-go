// Nhận và kiểm: đọc cách lọc và sắp xếp trong địa chỉ (?category_id=2&sort=price).
// Chỉ nhận đúng các cách đã khai báo. Tên lạ hoặc giá trị lạ đều bị từ chối bằng câu tiếng Việt.
import { pagination } from '../logic/rules.js';
import { validationFailed } from './errors.js';

const MAX_INT = 2147483647;

// spec: { tên: { type: 'int', max?, invalid?, tooBig? } | { type: 'text', max } | { type: 'enum', values: [...] } }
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
      const invalid = rule.invalid ?? 'Phải là một số nguyên dương.';
      if (!/^\d{1,10}$/.test(raw) || Number(raw) < 1) {
        fields[key] = invalid;
      } else if (Number(raw) > (rule.max ?? MAX_INT)) {
        fields[key] = rule.tooBig ?? invalid;
      } else {
        out[key] = Number(raw);
      }
    } else if (rule.type === 'enum-list') {
      // Nhiều giá trị trong MỘT tham số, ngăn bằng dấu phẩy: ?status=awaiting_accept,preparing
      const values = raw.split(',').map((v) => v.trim());
      const wrong = values.filter((v) => !rule.values.includes(v));
      if (raw.trim() === '' || wrong.length > 0) {
        fields[key] = `Giá trị chưa đúng. Chỉ nhận: ${rule.values.join(', ')} (nhiều giá trị thì ngăn bằng dấu phẩy).`;
      } else {
        out[key] = [...new Set(values)];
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

// Đơn của khách: ?status=preparing&sort=oldest&page=2&limit=20
export const ORDERS_QUERY = {
  status: { type: 'enum', values: ['awaiting_payment', 'awaiting_accept', 'preparing', 'ready', 'cancelled'] },
  sort: { type: 'enum', values: ['newest', 'oldest'] },
  page: {
    type: 'int',
    max: pagination.max_page,
    invalid: 'Số trang phải là số nguyên từ 1 trở lên.',
    tooBig: 'Số trang quá lớn.',
  },
  limit: {
    type: 'int',
    max: pagination.max_limit,
    invalid: `Số đơn mỗi trang phải là số nguyên từ 1 đến ${pagination.max_limit}.`,
    tooBig: `Mỗi trang tối đa ${pagination.max_limit} đơn, bạn xin ít hơn nhé.`,
  },
};

// Đơn của quầy: ?status=awaiting_accept,preparing,ready. Không có awaiting_payment (đơn VietQR chưa trả
// không hiện ở quầy) và cancelled.
export const STAFF_ORDERS_QUERY = {
  status: { type: 'enum-list', values: ['awaiting_accept', 'preparing', 'ready'] },
};

export function parseStaffOrdersQuery(query) {
  return { statuses: parseQuery(query, STAFF_ORDERS_QUERY).status ?? ['awaiting_accept'] };
}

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
  return {
    status: parsed.status ?? null,
    newestFirst: (parsed.sort ?? 'newest') === 'newest',
    page: parsed.page ?? 1,
    limit: parsed.limit ?? pagination.default_limit,
  };
}
