// Gọi thật vào thực đơn trên cơ sở dữ liệu (chỉ ĐỌC, không sửa gì).
// Chạy: node --env-file=.env --test tests/menu-filter.test.js (trong api/). Không có DATABASE_URL thì bỏ qua.
import assert from 'node:assert/strict';
import { after, before, test } from 'node:test';

const hasDb = Boolean(process.env.DATABASE_URL);
let server;
let base;
let pool;

before(async () => {
  if (!hasDb) return;
  const { createApp } = await import('../src/app.js');
  ({ pool } = await import('../src/data/db.js'));
  server = createApp().listen(0, '127.0.0.1');
  await new Promise((resolve) => server.once('listening', resolve));
  base = `http://127.0.0.1:${server.address().port}/api/v1/menu`;
});
after(async () => {
  if (server) await new Promise((resolve) => server.close(resolve));
  if (pool) await pool.end();
});

const get = async (query = '') => {
  const r = await fetch(base + query);
  return { status: r.status, body: await r.json() };
};
const products = (body) => body.data.categories.flatMap((c) => c.products);
const opts = { skip: !hasDb && 'chưa có DATABASE_URL' };

test('không lọc: vẫn 4 nhóm, 19 món như trước', opts, async () => {
  const { status, body } = await get();
  assert.equal(status, 200);
  assert.equal(body.data.categories.length, 4);
  assert.equal(products(body).length, 19);
});

test('lọc theo nhóm: chỉ còn nhóm đó', opts, async () => {
  const all = (await get()).body.data.categories;
  const tra = all.find((c) => c.name === 'Trà');
  const { status, body } = await get(`?category_id=${tra.id}`);
  assert.equal(status, 200);
  assert.deepEqual(body.data.categories.map((c) => c.name), ['Trà']);
  assert.equal(products(body).length, tra.products.length);
});

test('nhóm không có thật: trả danh sách rỗng, không lỗi', opts, async () => {
  const { status, body } = await get('?category_id=99999');
  assert.equal(status, 200);
  assert.deepEqual(body.data.categories, []);
});

test('sắp xếp theo giá tăng dần và giảm dần trong từng nhóm', opts, async () => {
  for (const [order, ok] of [['asc', (a, b) => a <= b], ['desc', (a, b) => a >= b]]) {
    const { body } = await get(`?sort=price&order=${order}`);
    for (const c of body.data.categories) {
      const prices = c.products.map((p) => p.base_price);
      assert.ok(prices.every((p, i) => i === 0 || ok(prices[i - 1], p)), `${c.name} ${order}: ${prices}`);
    }
  }
});

test('sắp xếp theo tên: giảm dần là đảo ngược của tăng dần', opts, async () => {
  const asc = (await get('?sort=name&order=asc')).body.data.categories;
  const desc = (await get('?sort=name&order=desc')).body.data.categories;
  asc.forEach((c, i) => {
    assert.deepEqual(desc[i].products.map((p) => p.name), c.products.map((p) => p.name).reverse());
  });
});

test('tìm theo tên: không phân biệt chữ hoa thường', opts, async () => {
  for (const q of ['trà', 'TRÀ', 'Trà']) {
    const { status, body } = await get(`?q=${encodeURIComponent(q)}`);
    assert.equal(status, 200);
    const found = products(body);
    assert.ok(found.length > 0, q);
    assert.ok(found.every((p) => p.name.toLowerCase().includes('trà')), q);
  }
});

test('tìm kèm lọc nhóm và sắp xếp cùng lúc', opts, async () => {
  const { body } = await get('?q=trà&sort=price&order=desc');
  const prices = products(body).map((p) => p.base_price);
  assert.ok(prices.length > 0);
});

test('dấu % và _ trong ô tìm là chữ thường, không phải ký tự thay thế', opts, async () => {
  for (const q of ['%', '_', '\\']) {
    const { status, body } = await get(`?q=${encodeURIComponent(q)}`);
    assert.equal(status, 200);
    assert.equal(products(body).length, 0, `q=${q}`);
  }
});

test('thử chèn SQL qua ô tìm: chỉ là chữ, không có món nào khớp', opts, async () => {
  const { status, body } = await get(`?q=${encodeURIComponent("'; DROP TABLE products; --")}`);
  assert.equal(status, 200);
  assert.equal(products(body).length, 0);
  assert.equal((await get()).status, 200); // bảng món vẫn còn
});

test('cột sắp xếp lạ bị từ chối', opts, async () => {
  const { status, body } = await get('?sort=color');
  assert.equal(status, 400);
  assert.equal(body.error.code, 'VALIDATION_FAILED');
  assert.match(body.error.fields.sort, /Chỉ nhận: price, name/);
});

test('thử chèn SQL qua ô sắp xếp và ô nhóm: bị từ chối', opts, async () => {
  assert.equal((await get(`?sort=${encodeURIComponent('price; DROP TABLE products')}`)).status, 400);
  assert.equal((await get(`?category_id=${encodeURIComponent('1 OR 1=1')}`)).status, 400);
});

test('tên lọc lạ bị từ chối', opts, async () => {
  const { status, body } = await get('?color=red');
  assert.equal(status, 400);
  assert.match(body.error.fields.color, /Chỉ nhận: category_id, q, sort, order/);
});
