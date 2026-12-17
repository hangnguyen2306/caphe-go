// Việc 6a: xem một món (GET /api/v1/menu/{id}).
// Phần gọi thật vào cơ sở dữ liệu chỉ ĐỌC; chuyện món ẩn, nhóm tắt, tùy chọn hết được thử trong
// MỘT GIAO DỊCH rồi hủy (ROLLBACK), nên dữ liệu thật không đổi.
// Chạy: node --env-file=.env --test tests/menu-detail.test.js (trong api/). Thiếu DATABASE_URL thì bỏ qua.
import assert from 'node:assert/strict';
import { after, before, test } from 'node:test';
import { buildProductDetail } from '../src/logic/menu.js';
import { rules } from '../src/logic/rules.js';

// ---------- Phần tính toán thuần (không cần cơ sở dữ liệu) ----------

test('buildProductDetail: xếp đúng món, nhóm, tùy chọn và luật; món không tùy chọn thì ba nhóm rỗng', () => {
  const row = { id: 7, category_id: 2, category_name: 'Trà', name: 'Trà vải', description: null, base_price: 35000, image_url: null };
  const options = [
    { id: 1, product_id: 7, option_group: 'size', name: 'M', extra_price: 0 },
    { id: 2, product_id: 7, option_group: 'size', name: 'L', extra_price: 10000 },
    { id: 3, product_id: 7, option_group: 'ice', name: 'Ít đá', extra_price: 0 },
    { id: 9, product_id: 99, option_group: 'sugar', name: 'của món khác', extra_price: 0 },
  ];
  const detail = buildProductDetail(row, options);
  assert.deepEqual(detail.category, { id: 2, name: 'Trà' });
  assert.deepEqual(detail.options.size, [
    { id: 1, name: 'M', extra_price: 0 },
    { id: 2, name: 'L', extra_price: 10000 },
  ]);
  assert.deepEqual(detail.options.ice, [{ id: 3, name: 'Ít đá', extra_price: 0 }]);
  assert.deepEqual(detail.options.sugar, []); // tùy chọn của món khác không lẫn vào
  assert.equal(detail.rules, rules);
  assert.equal(detail.base_price, 35000);

  const bare = buildProductDetail(row, []);
  assert.deepEqual(bare.options, { size: [], ice: [], sugar: [] });
});

// ---------- Phần gọi thật ----------

const ready = Boolean(process.env.DATABASE_URL && process.env.AUTH_SECRET);
const opts = { skip: !ready && 'chưa có DATABASE_URL hoặc AUTH_SECRET' };
let server;
let base;
let pool;
let dataMenu;
let sellable; // một món còn bán, lấy từ thực đơn

before(async () => {
  if (!ready) return;
  const { createApp } = await import('../src/app.js');
  ({ pool } = await import('../src/data/db.js'));
  dataMenu = await import('../src/data/menu.js');
  server = createApp().listen(0, '127.0.0.1');
  await new Promise((resolve) => server.once('listening', resolve));
  base = `http://127.0.0.1:${server.address().port}/api/v1`;
  const menu = await (await fetch(`${base}/menu`)).json();
  sellable = menu.data.categories.flatMap((c) => c.products.map((p) => ({ ...p, category: { id: c.id, name: c.name } })))[0];
});
after(async () => {
  if (server) await new Promise((resolve) => server.close(resolve));
  if (pool) await pool.end();
});

const get = async (path) => {
  const r = await fetch(base + path);
  return { status: r.status, body: await r.json() };
};

test('món còn bán: 200, giống món trong thực đơn, kèm nhóm, tùy chọn và luật', opts, async () => {
  const { status, body } = await get(`/menu/${sellable.id}`);
  assert.equal(status, 200);
  const d = body.data;
  assert.equal(d.id, sellable.id);
  assert.equal(d.name, sellable.name);
  assert.equal(d.base_price, sellable.base_price);
  assert.deepEqual(d.options, sellable.options); // đúng các tùy chọn thực đơn đang trả
  assert.deepEqual(d.category, sellable.category);
  assert.deepEqual(d.rules, rules);
  assert.deepEqual(Object.keys(d.options).sort(), ['ice', 'size', 'sugar']);
  assert.ok(d.options.size.length > 0, 'món mẫu có size');
});

test('mọi món trong thực đơn đều xem được từng món, và giống nhau', opts, async () => {
  const menu = (await get('/menu')).body.data;
  for (const c of menu.categories) {
    for (const p of c.products) {
      const { status, body } = await get(`/menu/${p.id}`);
      assert.equal(status, 200, `món ${p.id}`);
      assert.deepEqual(body.data.options, p.options, `món ${p.id}`);
      assert.equal(body.data.base_price, p.base_price, `món ${p.id}`);
    }
  }
});

test('món không có thật hoặc số sai dạng: cùng một lỗi 404 PRODUCT_NOT_FOUND bằng tiếng Việt', opts, async () => {
  const cases = ['2000000000', '999999999', '0', '-1', '1.5', 'abc', '1e3', '99999999999', '01x', '%20', encodeURIComponent('1; DROP TABLE products')];
  const first = await get('/menu/2000000000');
  for (const id of cases) {
    const { status, body } = await get(`/menu/${id}`);
    assert.equal(status, 404, id);
    assert.equal(body.error.code, 'PRODUCT_NOT_FOUND', id);
    assert.equal(body.error.message, 'Món này tạm hết hoặc không còn bán.', id);
    assert.deepEqual(body, first.body, `${id}: trả lời phải y hệt nhau, không lộ gì thêm`);
  }
  assert.equal((await get(`/menu/${sellable.id}`)).status, 200); // bảng sản phẩm vẫn còn
});

test('không cần đăng nhập, và không nhận bộ lọc lạ làm đổi kết quả', opts, async () => {
  const withNoise = await get(`/menu/${sellable.id}?category_id=999999&q=khong-co`);
  assert.equal(withNoise.status, 200);
  assert.equal(withNoise.body.data.id, sellable.id);
});

// Chạy một việc trong giao dịch rồi hủy, để thử "món ẩn" mà không đổi dữ liệu thật.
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

test('món bị ẩn: findSellableProductById trả null (giống thực đơn: món ẩn thì không có)', opts, async () => {
  await inRolledBackTransaction(async (db) => {
    assert.ok(await dataMenu.findSellableProductById(sellable.id, db));
    await db.query('UPDATE products SET is_visible = false WHERE id = $1', [sellable.id]);
    assert.equal(await dataMenu.findSellableProductById(sellable.id, db), null);
    // Thực đơn cũng không còn món đó: hai việc cùng một luật.
    const inMenu = await dataMenu.findSellableProducts({}, db);
    assert.ok(!inMenu.some((p) => p.id === sellable.id));
  });
  assert.equal((await get(`/menu/${sellable.id}`)).status, 200, 'đã hủy giao dịch, dữ liệu thật không đổi');
});

test('nhóm bị tắt: món của nhóm đó cũng không xem được', opts, async () => {
  await inRolledBackTransaction(async (db) => {
    await db.query('UPDATE categories SET is_active = false WHERE id = $1', [sellable.category.id]);
    assert.equal(await dataMenu.findSellableProductById(sellable.id, db), null);
  });
  assert.equal((await get(`/menu/${sellable.id}`)).status, 200);
});

test('tùy chọn bị tắt (is_available = false) thì không hiện trong chi tiết món', opts, async () => {
  await inRolledBackTransaction(async (db) => {
    await db.query(`UPDATE product_options SET is_available = false WHERE product_id = $1 AND option_group = 'size'`, [sellable.id]);
    const options = await dataMenu.findOptionsOfProducts([sellable.id], db);
    assert.ok(!options.some((o) => o.option_group === 'size'));
    assert.ok(options.length > 0, 'đá và đường vẫn còn');
  });
  const { body } = await get(`/menu/${sellable.id}`);
  assert.ok(body.data.options.size.length > 0, 'đã hủy giao dịch, size vẫn còn');
});
