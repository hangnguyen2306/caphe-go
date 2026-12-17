// Việc 8a: xem trước tiền (POST /api/v1/orders/preview).
// KHÔNG ghi gì vào cơ sở dữ liệu thật: phần gọi HTTP chỉ đọc; chuyện voucher đủ loại được thử trong MỘT GIAO DỊCH
// rồi hủy (ROLLBACK). Tự tạo thẻ đăng nhập bằng AUTH_SECRET, không cần xin mã 6 số.
// Chạy: node --env-file=.env --test tests/order-preview.test.js (trong api/). Thiếu DATABASE_URL hoặc AUTH_SECRET thì bỏ qua.
import assert from 'node:assert/strict';
import { after, before, test } from 'node:test';
import { createRateLimiter } from '../src/logic/rate-limit.js';

// ---------- Bộ giới hạn: peek không tính thêm lần nào ----------

test('rate-limit: peek chỉ xem, không tính thêm; hit mới tính', () => {
  let t = 0;
  const limiter = createRateLimiter({ max: 2, windowSeconds: 60, now: () => t });
  for (let i = 0; i < 5; i += 1) assert.deepEqual(limiter.peek('a'), { ok: true }); // xem nhiều lần vẫn chưa tính
  assert.equal(limiter.hit('a').ok, true);
  assert.equal(limiter.peek('a').ok, true);
  assert.equal(limiter.hit('a').ok, true);
  const blocked = limiter.peek('a');
  assert.equal(blocked.ok, false);
  assert.equal(blocked.retryAfterSeconds, 60);
  t = 61_000;
  assert.deepEqual(limiter.peek('a'), { ok: true }); // hết hạn thì được lại
});

// ---------- Phần gọi thật ----------

const ready = Boolean(process.env.DATABASE_URL && process.env.AUTH_SECRET);
const opts = { skip: !ready && 'chưa có DATABASE_URL hoặc AUTH_SECRET' };

let server;
let base;
let pool;
let previewOrder;
let tokens;
let menuProducts; // các món còn bán, từ thực đơn
let drink; // một món có đủ size, đá, đường

const POST = async (path, body, token = tokens?.Lan) => {
  const headers = { 'Content-Type': 'application/json' };
  if (token) headers.Authorization = `Bearer ${token}`;
  const r = await fetch(base + path, { method: 'POST', headers, body: JSON.stringify(body) });
  return { status: r.status, headers: r.headers, body: await r.json() };
};
const line = (extra = {}) => ({
  product_id: drink.id,
  size: drink.options.size[0].name,
  ice: drink.options.ice[0].name,
  sugar: drink.options.sugar[0].name,
  quantity: 1,
  ...extra,
});

before(async () => {
  if (!ready) return;
  const { createApp } = await import('../src/app.js');
  const { signAccessToken } = await import('../src/logic/tokens.js');
  ({ pool } = await import('../src/data/db.js'));
  ({ previewOrder } = await import('../src/logic/preview-order.js'));
  tokens = {};
  for (const [name, email] of [['Lan', 'lan@example.com'], ['Nhân viên', 'nhanvien@example.com']]) {
    const { rows } = await pool.query('SELECT id, role FROM users WHERE email = $1', [email]);
    tokens[name] = signAccessToken(rows[0].id, rows[0].role, 300, process.env.AUTH_SECRET);
    tokens[`${name}#id`] = rows[0].id;
  }
  server = createApp().listen(0, '127.0.0.1');
  await new Promise((resolve) => server.once('listening', resolve));
  base = `http://127.0.0.1:${server.address().port}/api/v1`;
  const menu = await (await fetch(`${base}/menu`)).json();
  menuProducts = menu.data.categories.flatMap((c) => c.products);
  drink = menuProducts.find((p) => p.options.size.length > 1 && p.options.ice.length > 0 && p.options.sugar.length > 0);
});
after(async () => {
  if (server) await new Promise((resolve) => server.close(resolve));
  if (pool) await pool.end();
});

const countOf = async (table) => Number((await pool.query(`SELECT count(*) AS n FROM ${table}`)).rows[0].n);

test('không mã: giá từng dòng đúng thực đơn (món + phụ thu), tổng = tạm tính, giảm 0', opts, async () => {
  const large = drink.options.size[1]; // size đắt hơn
  const { status, body } = await POST('/orders/preview', {
    items: [line({ quantity: 2 }), line({ size: large.name, quantity: 3 })],
  });
  assert.equal(status, 200);
  const d = body.data;
  const unit = drink.base_price + drink.options.size[0].extra_price + drink.options.ice[0].extra_price + drink.options.sugar[0].extra_price;
  assert.equal(d.items[0].unit_price, unit);
  assert.equal(d.items[0].line_amount, unit * 2);
  assert.equal(d.items[1].unit_price, unit - drink.options.size[0].extra_price + large.extra_price);
  assert.equal(d.items[1].size_name, large.name);
  assert.equal(d.items[0].product_name, drink.name);
  assert.equal(d.subtotal_amount, d.items[0].line_amount + d.items[1].line_amount);
  assert.equal(d.discount_amount, 0);
  assert.equal(d.total_amount, d.subtotal_amount);
  assert.equal(d.voucher_code, null);
  assert.deepEqual(Object.keys(d).sort(), ['discount_amount', 'items', 'subtotal_amount', 'total_amount', 'voucher_code']);
});

test('app gửi kèm giá hoặc tổng tiền: bị bỏ qua, giá luôn do máy chủ tính', opts, async () => {
  const honest = (await POST('/orders/preview', { items: [line()] })).body.data;
  const cheat = (await POST('/orders/preview', {
    total_amount: 1, subtotal_amount: 1, discount_amount: 999999,
    items: [{ ...line(), unit_price: 1, line_amount: 1 }],
  })).body.data;
  assert.deepEqual(cheat, honest);
});

test('xem trước KHÔNG tạo đơn và không đổi lượt dùng voucher', opts, async () => {
  const orders = await countOf('orders');
  const withVoucher = await countOf('orders WHERE voucher_id IS NOT NULL');
  for (const code of [null, 'GIAM20K', 'SAI-MA']) {
    await POST('/orders/preview', { items: [line({ quantity: 2 })], voucher_code: code });
  }
  assert.equal(await countOf('orders'), orders);
  assert.equal(await countOf('orders WHERE voucher_id IS NOT NULL'), withVoucher);
});

test('mã GIAM20K (nếu còn hạn): số giảm do máy chủ tính, không phân biệt chữ hoa thường', opts, async (t) => {
  const { rows } = await pool.query(
    `SELECT discount_type, discount_value FROM vouchers
      WHERE voucher_code = 'GIAM20K' AND is_active AND (starts_at IS NULL OR starts_at <= now()) AND (ends_at IS NULL OR ends_at >= now())`,
  );
  if (rows.length === 0) return t.skip('GIAM20K đã hết hạn trong dữ liệu mẫu');
  for (const code of ['GIAM20K', 'giam20k', '  Giam20K  ']) {
    const { status, body } = await POST('/orders/preview', { items: [line({ quantity: 3 })], voucher_code: code });
    assert.equal(status, 200, code);
    const d = body.data;
    assert.equal(d.voucher_code, 'GIAM20K', 'trả đúng cách viết trong cơ sở dữ liệu');
    assert.equal(d.discount_amount, Math.min(20000, d.subtotal_amount));
    assert.equal(d.total_amount, d.subtotal_amount - d.discount_amount);
  }
});

test('mã sai: 409 VOUCHER_INVALID kèm câu tiếng Việt', opts, async () => {
  const { status, body } = await POST('/orders/preview', { items: [line()], voucher_code: 'KHONG-CO-MA-NAY' });
  assert.equal(status, 409);
  assert.equal(body.error.code, 'VOUCHER_INVALID');
  assert.equal(body.error.message, 'Mã giảm giá không đúng.');
});

test('mã hết hạn trong dữ liệu mẫu (TRUNGTHU): báo "đã hết hạn"', opts, async () => {
  const { rows } = await pool.query(`SELECT 1 FROM vouchers WHERE voucher_code = 'TRUNGTHU' AND ends_at < now()`);
  if (rows.length === 0) return; // không còn mẫu hết hạn thì thôi, đã có bài ở dưới
  const { status, body } = await POST('/orders/preview', { items: [line()], voucher_code: 'TRUNGTHU' });
  assert.equal(status, 409);
  assert.equal(body.error.message, 'Mã giảm giá đã hết hạn.');
});

// Chạy trong giao dịch rồi hủy: thử voucher đủ loại mà dữ liệu thật không đổi.
async function inRolledBackTransaction(work) {
  const client = await pool.connect();
  try {
    await client.query('BEGIN');
    await work(client);
  } finally {
    await client.query('ROLLBACK');
    client.release();
  }
}
async function insertVoucher(db, { code, type = 'amount', value = 5000, starts = null, ends = null, maxUses = null, active = true }) {
  const { rows } = await db.query(
    `INSERT INTO vouchers (created_by_user_id, voucher_code, discount_type, discount_value, starts_at, ends_at, max_uses, is_active)
     VALUES ((SELECT id FROM users WHERE role = 'owner' ORDER BY id LIMIT 1), $1, $2, $3, $4, $5, $6, $7) RETURNING id`,
    [code, type, value, starts, ends, maxUses, active],
  );
  return rows[0].id;
}
const request = (code, quantity = 1) => ({ voucher_code: code, items: [line({ quantity })] });

test('voucher đủ loại (trong giao dịch rồi hủy): tiền, phần trăm làm tròn xuống, hết hạn, chưa tới ngày, ngừng, hết lượt', opts, async () => {
  const past = new Date(Date.now() - 86_400_000);
  const future = new Date(Date.now() + 86_400_000);
  await inRolledBackTransaction(async (db) => {
    await insertVoucher(db, { code: 'T-TIEN', type: 'amount', value: 5000 });
    await insertVoucher(db, { code: 'T-LON', type: 'amount', value: 99_000_000 });
    await insertVoucher(db, { code: 'T-PHANTRAM', type: 'percent', value: 7 });
    await insertVoucher(db, { code: 'T-HETHAN', ends: past });
    await insertVoucher(db, { code: 'T-CHUA', starts: future });
    await insertVoucher(db, { code: 'T-NGUNG', active: false });
    const usedUp = await insertVoucher(db, { code: 'T-HETLUOT', maxUses: 1 });

    const base1 = await previewOrder({ items: [line()] }, { db });
    const sub = base1.subtotal_amount;

    assert.equal((await previewOrder(request('T-TIEN'), { db })).discount_amount, 5000);
    // Giảm theo tiền không vượt tạm tính.
    const big = await previewOrder(request('T-LON'), { db });
    assert.equal(big.discount_amount, sub);
    assert.equal(big.total_amount, 0);
    // Giảm theo phần trăm: làm tròn XUỐNG đồng.
    assert.equal((await previewOrder(request('T-PHANTRAM'), { db })).discount_amount, Math.floor((sub * 7) / 100));

    const msg = async (code) => {
      try {
        await previewOrder(request(code), { db });
      } catch (e) {
        return `${e.code}: ${e.message}`;
      }
      return 'KHÔNG LỖI';
    };
    assert.equal(await msg('T-HETHAN'), 'VOUCHER_INVALID: Mã giảm giá đã hết hạn.');
    assert.equal(await msg('T-CHUA'), 'VOUCHER_INVALID: Mã giảm giá chưa đến ngày dùng.');
    assert.equal(await msg('T-NGUNG'), 'VOUCHER_INVALID: Mã giảm giá này đã ngừng áp dụng.');

    // Hết lượt: có một đơn đã dùng mã (dùng đơn có sẵn, đổi tạm voucher_id trong giao dịch).
    await db.query('UPDATE orders SET voucher_id = $1 WHERE id = (SELECT min(id) FROM orders)', [usedUp]);
    assert.equal(await msg('T-HETLUOT'), 'VOUCHER_INVALID: Mã giảm giá đã hết lượt dùng.');
  });
  // Đã hủy: không còn voucher thử nào trong dữ liệu thật.
  assert.equal(await countOf(`vouchers WHERE voucher_code LIKE 'T-%'`), 0);
});

test('món hết hoặc ẩn: 409 PRODUCT_UNAVAILABLE kèm tên món (trong giao dịch rồi hủy)', opts, async () => {
  await inRolledBackTransaction(async (db) => {
    await db.query('UPDATE products SET is_visible = false WHERE id = $1', [drink.id]);
    await assert.rejects(
      previewOrder({ items: [line()] }, { db }),
      (e) => e.code === 'PRODUCT_UNAVAILABLE' && e.extra.products[0].name === drink.name,
    );
  });
  assert.equal((await POST('/orders/preview', { items: [line()] })).status, 200, 'đã hủy giao dịch');
});

test('lỗi dữ liệu: giỏ trống, số lượng ngoài 1–20, tùy chọn lạ, dạng sai', opts, async () => {
  let r = await POST('/orders/preview', { items: [] });
  assert.equal(r.status, 400);
  assert.equal(r.body.error.code, 'EMPTY_CART');

  for (const quantity of [0, 21, 1.5, '2', null]) {
    r = await POST('/orders/preview', { items: [line({ quantity })] });
    assert.equal(r.status, 400, String(quantity));
    assert.equal(r.body.error.code, 'QUANTITY_INVALID', String(quantity));
  }

  r = await POST('/orders/preview', { items: [line({ size: 'KHÔNG-CÓ' })] });
  assert.equal(r.status, 400);
  assert.equal(r.body.error.code, 'OPTION_INVALID');

  r = await POST('/orders/preview', { items: [line({ product_id: 2000000000 })] });
  assert.equal(r.status, 409);
  assert.equal(r.body.error.code, 'PRODUCT_UNAVAILABLE');

  for (const body of [{}, { items: 'abc' }, { items: [1] }, { items: [line()], voucher_code: 123 }, { items: [line({ product_id: 'x' })] }]) {
    r = await POST('/orders/preview', body);
    assert.equal(r.status, 400, JSON.stringify(body));
    assert.equal(r.body.error.code, 'VALIDATION_FAILED', JSON.stringify(body));
  }
});

test('phân quyền: chưa đăng nhập 401, nhân viên 403, khách 200', opts, async () => {
  assert.equal((await POST('/orders/preview', { items: [line()] }, null)).status, 401);
  const staff = await POST('/orders/preview', { items: [line()] }, tokens['Nhân viên']);
  assert.equal(staff.status, 403);
  assert.equal(staff.body.error.code, 'FORBIDDEN');
  assert.equal((await POST('/orders/preview', { items: [line()] })).status, 200);
});

test('nhập sai mã quá nhiều lần: 429 VOUCHER_TOO_MANY; mã đúng và đổi số lượng không bị tính', opts, async () => {
  const { createApp } = await import('../src/app.js');
  const limited = createApp({ voucherLimiter: createRateLimiter({ max: 2, windowSeconds: 60 }) }).listen(0, '127.0.0.1');
  await new Promise((resolve) => limited.once('listening', resolve));
  const url = `http://127.0.0.1:${limited.address().port}/api/v1/orders/preview`;
  const call = async (body, token = tokens.Lan) => {
    const r = await fetch(url, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${token}` },
      body: JSON.stringify(body),
    });
    return { status: r.status, retry: r.headers.get('retry-after'), body: await r.json() };
  };
  try {
    // Không mã, hay mã đúng, gọi bao nhiêu lần cũng không bị tính.
    for (let i = 0; i < 6; i += 1) assert.equal((await call({ items: [line({ quantity: i % 3 + 1 })] })).status, 200);

    assert.equal((await call({ items: [line()], voucher_code: 'SAI-1' })).status, 409);
    assert.equal((await call({ items: [line()], voucher_code: 'SAI-2' })).status, 409);

    const blocked = await call({ items: [line()], voucher_code: 'SAI-3' });
    assert.equal(blocked.status, 429);
    assert.equal(blocked.body.error.code, 'VOUCHER_TOO_MANY');
    assert.match(blocked.body.error.message, /nhập sai mã giảm giá quá nhiều lần/);
    assert.ok(Number(blocked.retry) >= 1 && Number(blocked.retry) <= 60, `Retry-After = ${blocked.retry}`);
    assert.equal(blocked.body.error.retry_after_seconds, Number(blocked.retry));

    // Đang bị khóa thì mã ĐÚNG cũng bị từ chối (không cho dò mã), nhưng xem trước không có mã vẫn được.
    assert.equal((await call({ items: [line()], voucher_code: 'GIAM20K' })).status, 429);
    assert.equal((await call({ items: [line()] })).status, 200);
  } finally {
    await new Promise((resolve) => limited.close(resolve));
  }
});
