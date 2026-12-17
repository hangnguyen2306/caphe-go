// Ghi chú của khách khi đặt đơn (trường `note` của việc 8, xem mục "Ghi chú đơn" cuối docs/api.md).
// Phần ghi vào cơ sở dữ liệu chạy trong MỘT GIAO DỊCH rồi hủy (ROLLBACK): không tạo đơn thật nào.
// Chạy: node --env-file=.env --test tests/order-note.test.js (trong api/).
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { after, before, test } from 'node:test';
import { parseCreateOrder } from '../src/http/orders.validate.js';
import { isSameRequest, toOrderView } from '../src/logic/order-view.js';

const headers = { 'idempotency-key': '6f1c2b3a-4d5e-4f60-8a7b-9c0d1e2f3a4b' };
const body = (extra = {}) => ({
  pickup_at: '2026-12-15T09:30:00+07:00',
  payment_method: 'cash',
  items: [{ product_id: 4, size: 'M', ice: 'Ít đá', sugar: '50%', quantity: 1 }],
  ...extra,
});
const fieldsOf = (fn) => {
  try {
    fn();
  } catch (e) {
    return { code: e.code, fields: e.extra?.fields };
  }
  return null;
};

// ---------- Kiểm dạng (không cần cơ sở dữ liệu) ----------

test('ghi chú: cắt khoảng trắng hai đầu; bỏ trống, chỉ có dấu cách, hay không gửi thì là null', () => {
  assert.equal(parseCreateOrder(headers, body({ note: '  ít ngọt giúp em  ' })).note, 'ít ngọt giúp em');
  assert.equal(parseCreateOrder(headers, body({ note: '' })).note, null);
  assert.equal(parseCreateOrder(headers, body({ note: '   ' })).note, null);
  assert.equal(parseCreateOrder(headers, body({ note: null })).note, null);
  assert.equal(parseCreateOrder(headers, body()).note, null, 'app cũ không gửi note vẫn đặt được');
});

test('ghi chú tối đa 200 ký tự (tính theo ký tự, kể cả chữ có dấu); 201 thì báo lỗi dưới ô note', () => {
  const vua = 'ơ'.repeat(200);
  assert.equal(parseCreateOrder(headers, body({ note: vua })).note, vua);
  // Khoảng trắng hai đầu không tính.
  assert.equal(parseCreateOrder(headers, body({ note: `  ${vua}  ` })).note, vua);
  // Biểu tượng ngoài bảng cơ bản (1 ký tự, 2 đơn vị mã) vẫn tính là 1.
  assert.equal(parseCreateOrder(headers, body({ note: '☕'.repeat(10) + '😊'.repeat(190) })).note.length, 10 + 380);

  const loi = fieldsOf(() => parseCreateOrder(headers, body({ note: 'a'.repeat(201) })));
  assert.equal(loi.code, 'VALIDATION_FAILED');
  assert.equal(loi.fields.note, 'Ghi chú tối đa 200 ký tự.');
});

test('ghi chú không phải chữ: báo lỗi dưới ô note', () => {
  for (const note of [123, true, ['a'], { a: 1 }]) {
    const loi = fieldsOf(() => parseCreateOrder(headers, body({ note })));
    assert.equal(loi.fields.note, 'Ghi chú tối đa 200 ký tự.', JSON.stringify(note));
  }
});

test('gửi lại cùng mã yêu cầu: khác ghi chú là khác nội dung; null và rỗng coi như nhau', () => {
  const order = {
    payment_method: 'cash',
    pickup_at: new Date('2026-12-15T09:30:00+07:00'),
    voucher_code: null,
    note: 'ít ngọt',
  };
  const items = [{ product_id: 4, size_name: 'M', ice_name: 'Ít đá', sugar_name: '50%', quantity: 1 }];
  const req = (note) => ({ ...parseCreateOrder(headers, body({ note })) });

  assert.equal(isSameRequest(order, items, req('ít ngọt')), true);
  assert.equal(isSameRequest(order, items, req('  ít ngọt ')), true, 'đã cắt khoảng trắng');
  assert.equal(isSameRequest(order, items, req('nhiều đá')), false);
  assert.equal(isSameRequest(order, items, req(null)), false);
  assert.equal(isSameRequest({ ...order, note: null }, items, req('')), true);
});

test('đơn trả về có note (null nếu không ghi)', () => {
  assert.equal(toOrderView({ note: 'ít ngọt' }, []).note, 'ít ngọt');
  assert.equal(toOrderView({ note: null }, []).note, null);
  assert.equal(toOrderView({}, []).note, null, 'đơn cũ chưa có cột note vẫn đọc được');
});

// ---------- Ghi vào cơ sở dữ liệu (giao dịch rồi hủy) và gọi HTTP (chỉ phần bị từ chối) ----------

const ready = Boolean(process.env.DATABASE_URL && process.env.AUTH_SECRET);
const opts = { skip: !ready && 'chưa có DATABASE_URL hoặc AUTH_SECRET' };
let pool;
let data;
let server;
let base;
let token;

before(async () => {
  if (!ready) return;
  ({ pool } = await import('../src/data/db.js'));
  data = await import('../src/data/orders.js');
  const { createApp } = await import('../src/app.js');
  const { signAccessToken } = await import('../src/logic/tokens.js');
  const { rows } = await pool.query(`SELECT id, role FROM users WHERE email = 'lan@example.com'`);
  token = signAccessToken(rows[0].id, rows[0].role, 300, process.env.AUTH_SECRET);
  server = createApp().listen(0, '127.0.0.1');
  await new Promise((resolve) => server.once('listening', resolve));
  base = `http://127.0.0.1:${server.address().port}/api/v1`;
});
after(async () => {
  if (server) await new Promise((resolve) => server.close(resolve));
  if (pool) await pool.end();
});

test('ghi đơn có ghi chú: lưu vào cột note và đọc lại đúng (trong giao dịch rồi hủy)', opts, async () => {
  const client = await pool.connect();
  const requestId = randomUUID();
  try {
    await client.query('BEGIN');
    const { rows } = await client.query(`SELECT id FROM users WHERE email = 'lan@example.com'`);
    const order = await data.insertOrder(
      {
        order_code: 'CGTEST1',
        user_id: rows[0].id,
        voucher_id: null,
        voucher_code: null,
        voucher_discount_type: null,
        voucher_discount_value: null,
        request_id: requestId,
        status: 'awaiting_accept',
        payment_method: 'cash',
        pickup_at: new Date(Date.now() + 3600_000),
        subtotal_amount: 29000,
        discount_amount: 0,
        total_amount: 29000,
        payment_deadline_at: null,
        note: 'ít ngọt giúp em ☕',
      },
      client,
    );
    assert.equal(order.note, 'ít ngọt giúp em ☕');
    assert.equal((await data.findOrderById(order.id, client)).note, 'ít ngọt giúp em ☕');
    assert.equal(toOrderView(order, []).note, 'ít ngọt giúp em ☕');
  } finally {
    await client.query('ROLLBACK');
    client.release();
  }
  const { rows } = await pool.query('SELECT count(*)::int AS n FROM orders WHERE request_id = $1', [requestId]);
  assert.equal(rows[0].n, 0, 'đã hủy giao dịch: không có đơn thật');
});

test('HTTP: ghi chú quá 200 ký tự bị từ chối 400 với câu dưới ô note, không tạo đơn', opts, async () => {
  const before = (await pool.query('SELECT count(*)::int AS n FROM orders')).rows[0].n;
  const r = await fetch(`${base}/orders`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${token}`, 'Idempotency-Key': randomUUID() },
    body: JSON.stringify(body({ note: 'x'.repeat(201) })),
  });
  const json = await r.json();
  assert.equal(r.status, 400);
  assert.equal(json.error.code, 'VALIDATION_FAILED');
  assert.equal(json.error.fields.note, 'Ghi chú tối đa 200 ký tự.');
  assert.equal((await pool.query('SELECT count(*)::int AS n FROM orders')).rows[0].n, before);
});
