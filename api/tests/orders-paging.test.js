// Gọi thật vào danh sách đơn trên cơ sở dữ liệu (chỉ ĐỌC, không sửa gì).
// Tự tạo thẻ đăng nhập của khách Lan bằng AUTH_SECRET, không cần xin mã 6 số.
// Chạy: node --env-file=.env --test tests/orders-paging.test.js (trong api/). Thiếu DATABASE_URL hoặc AUTH_SECRET thì bỏ qua.
import assert from 'node:assert/strict';
import { after, before, test } from 'node:test';

const ready = Boolean(process.env.DATABASE_URL && process.env.AUTH_SECRET);
let server;
let base;
let pool;
let token;

before(async () => {
  if (!ready) return;
  const { createApp } = await import('../src/app.js');
  const { signAccessToken } = await import('../src/logic/tokens.js');
  ({ pool } = await import('../src/data/db.js'));
  const { rows } = await pool.query(`SELECT id, role FROM users WHERE email = 'lan@example.com'`);
  token = signAccessToken(rows[0].id, rows[0].role, 300, process.env.AUTH_SECRET);
  server = createApp().listen(0, '127.0.0.1');
  await new Promise((resolve) => server.once('listening', resolve));
  base = `http://127.0.0.1:${server.address().port}/api/v1/orders`;
});
after(async () => {
  if (server) await new Promise((resolve) => server.close(resolve));
  if (pool) await pool.end();
});

const get = async (query = '') => {
  const r = await fetch(base + query, { headers: { Authorization: `Bearer ${token}` } });
  return { status: r.status, body: await r.json() };
};
const opts = { skip: !ready && 'chưa có DATABASE_URL hoặc AUTH_SECRET' };

test('không gửi gì: trang 1, 20 đơn mỗi trang, kèm thông tin trang', opts, async () => {
  const { status, body } = await get();
  assert.equal(status, 200);
  assert.equal(body.meta.page, 1);
  assert.equal(body.meta.limit, 20);
  assert.equal(body.meta.total, body.data.length); // Lan có ít hơn 20 đơn
  assert.equal(body.meta.has_next, false);
  assert.deepEqual(Object.keys(body.meta).sort(), ['has_next', 'limit', 'page', 'total', 'total_pages']);
});

test('đi hết các trang: đủ đơn, không trùng, không sót, đúng thứ tự', opts, async () => {
  const all = (await get('?limit=100')).body.data;
  assert.ok(all.length >= 4, 'cần ít nhất 4 đơn để thử chia trang');
  for (const limit of [1, 3, all.length - 1, all.length]) {
    const seen = [];
    let page = 1;
    for (;;) {
      const { body } = await get(`?limit=${limit}&page=${page}`);
      assert.equal(body.meta.page, page);
      assert.equal(body.meta.limit, limit);
      assert.equal(body.meta.total, all.length);
      assert.ok(body.data.length <= limit);
      seen.push(...body.data.map((o) => o.id));
      if (!body.meta.has_next) break;
      page += 1;
      assert.ok(page < 1000, 'lặp vô hạn');
    }
    assert.deepEqual(seen, all.map((o) => o.id), `limit=${limit}`);
  }
});

test('has_next đúng ở từng trang (limit=3)', opts, async () => {
  const total = (await get('?limit=100')).body.meta.total;
  const pages = Math.ceil(total / 3);
  for (let page = 1; page <= pages; page += 1) {
    const { body } = await get(`?limit=3&page=${page}`);
    assert.equal(body.meta.has_next, page < pages, `trang ${page}/${pages}`);
    assert.equal(body.meta.total_pages, pages);
  }
});

test('xin trang quá cuối: rỗng, không lỗi, không còn trang sau', opts, async () => {
  const { status, body } = await get('?limit=3&page=9999');
  assert.equal(status, 200);
  assert.deepEqual(body.data, []);
  assert.equal(body.meta.has_next, false);
  assert.ok(body.meta.total > 0); // tổng vẫn đúng dù trang rỗng
});

test('chạy cùng lọc trạng thái: tổng đếm SAU KHI lọc', opts, async () => {
  const all = (await get('?limit=100')).body.data;
  for (const status of ['preparing', 'cancelled', 'awaiting_accept', 'ready']) {
    const expected = all.filter((o) => o.status === status);
    const { body } = await get(`?status=${status}&limit=1&page=1`);
    assert.equal(body.meta.total, expected.length, status);
    assert.equal(body.meta.has_next, expected.length > 1, status);
    assert.ok(body.data.every((o) => o.status === status));
  }
});

test('lọc rồi đi hết các trang: ra đúng các đơn của trạng thái đó, cũ nhất trước', opts, async () => {
  const all = (await get('?limit=100&sort=oldest')).body.data.filter((o) => o.status === 'cancelled');
  const seen = [];
  for (let page = 1; page <= all.length; page += 1) {
    const { body } = await get(`?status=cancelled&sort=oldest&limit=1&page=${page}`);
    seen.push(...body.data.map((o) => o.id));
  }
  assert.deepEqual(seen, all.map((o) => o.id));
});

test('trạng thái Lan không có đơn nào: rỗng, tổng 0', opts, async () => {
  const all = (await get('?limit=100')).body.data;
  const missing = ['awaiting_payment', 'awaiting_accept', 'preparing', 'ready', 'cancelled'].find(
    (s) => !all.some((o) => o.status === s),
  );
  if (!missing) return; // Lan có đủ mọi trạng thái thì không có gì để thử
  const { status, body } = await get(`?status=${missing}`);
  assert.equal(status, 200);
  assert.deepEqual(body.meta, { page: 1, limit: 20, total: 0, total_pages: 0, has_next: false });
});

test('xin quá 100 đơn mỗi trang bị từ chối bằng câu tiếng Việt', opts, async () => {
  const { status, body } = await get('?limit=101');
  assert.equal(status, 400);
  assert.equal(body.error.code, 'VALIDATION_FAILED');
  assert.equal(body.error.fields.limit, 'Mỗi trang tối đa 100 đơn, bạn xin ít hơn nhé.');
});

test('limit và page sai bị từ chối', opts, async () => {
  for (const q of ['?limit=0', '?limit=-5', '?limit=abc', '?page=0', '?page=-1', '?page=1.5', '?limit=20&page=x']) {
    const { status, body } = await get(q);
    assert.equal(status, 400, q);
    assert.equal(body.error.code, 'VALIDATION_FAILED', q);
  }
});

test('thử chèn SQL qua limit và page: bị từ chối, bảng đơn vẫn còn', opts, async () => {
  assert.equal((await get(`?limit=${encodeURIComponent('1; DROP TABLE orders')}`)).status, 400);
  assert.equal((await get(`?page=${encodeURIComponent('1 OR 1=1')}`)).status, 400);
  assert.equal((await get()).status, 200);
});
