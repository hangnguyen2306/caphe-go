// Việc của quầy: lọc đơn của quán theo trạng thái (việc 13b) và báo đơn xong (việc 14b).
// Gọi thật vào máy chủ và cơ sở dữ liệu có sẵn (khách Lan, nhân viên).
// Đọc danh sách: chỉ đọc dữ liệu mẫu. Báo xong: đơn thử tạo trong MỘT giao dịch rồi hủy (ROLLBACK),
// máy chủ thử dùng đúng giao dịch đó (tham số `transaction` của createApp), không để lại dữ liệu.
// Chạy: node --env-file=.env --test tests/counter.test.js (trong api/). Thiếu DATABASE_URL hoặc AUTH_SECRET thì bỏ qua.
import assert from 'node:assert/strict';
import { randomBytes, randomUUID } from 'node:crypto';
import { after, before, test } from 'node:test';

const ready = Boolean(process.env.DATABASE_URL && process.env.AUTH_SECRET);
const opts = { skip: !ready && 'chưa có DATABASE_URL hoặc AUTH_SECRET' };
const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

let pool;
let data;
let queries;
let server;
let base;
let liveUrl;
let testClient;
const requestIds = [];
const sockets = [];
const people = {};

before(async () => {
  if (!ready) return;
  ({ pool } = await import('../src/data/db.js'));
  data = await import('../src/data/orders.js');
  queries = await import('../src/logic/order-queries.js');
  const { signAccessToken } = await import('../src/logic/tokens.js');
  const { createApp } = await import('../src/app.js');
  const { attachLiveChannel, LIVE_PATH } = await import('../src/http/live.js');
  for (const [name, email] of [['Lan', 'lan@example.com'], ['Nhân viên', 'nhanvien@example.com']]) {
    const { rows } = await pool.query('SELECT id, role FROM users WHERE email = $1', [email]);
    people[name] = { ...rows[0], token: signAccessToken(rows[0].id, rows[0].role, 300, process.env.AUTH_SECRET) };
  }
  testClient = await pool.connect();
  await testClient.query('BEGIN');
  server = createApp({ transaction: (work) => work(testClient) }).listen(0, '127.0.0.1');
  await new Promise((resolve) => server.once('listening', resolve));
  attachLiveChannel(server);
  const port = server.address().port;
  base = `http://127.0.0.1:${port}/api/v1`;
  liveUrl = `ws://127.0.0.1:${port}${LIVE_PATH}`;
});

after(async () => {
  for (const ws of sockets) ws.close();
  server?.closeAllConnections();
  if (testClient) {
    await testClient.query('ROLLBACK');
    testClient.release();
    const { rows } = await pool.query('SELECT count(*)::int AS n FROM orders WHERE request_id = ANY($1::uuid[])', [requestIds]);
    assert.equal(rows[0].n, 0, 'đã hủy giao dịch: không còn đơn thử nào');
  }
  if (server) await new Promise((resolve) => server.close(resolve));
  if (pool) await pool.end();
});

async function call(who, method, path) {
  const r = await fetch(base + path, { method, headers: { Authorization: `Bearer ${people[who].token}` } });
  return { status: r.status, body: await r.json() };
}

// Đơn thử của Lan (trong giao dịch thử) ở trạng thái cho trước.
async function newOrder(status) {
  const requestId = randomUUID();
  requestIds.push(requestId);
  return data.insertOrder(
    {
      order_code: `CGQ${randomBytes(3).toString('hex').toUpperCase()}`,
      user_id: people.Lan.id,
      voucher_id: null,
      voucher_code: null,
      voucher_discount_type: null,
      voucher_discount_value: null,
      request_id: requestId,
      status,
      payment_method: 'cash',
      pickup_at: new Date(Date.now() + 3600_000),
      subtotal_amount: 29000,
      discount_amount: 0,
      total_amount: 29000,
      payment_deadline_at: null,
      note: null,
    },
    testClient,
  );
}

// ---------------------------------------------------------------- Việc 13b: lọc đơn của quán

test('không gửi status: như cũ, chỉ đơn Chờ nhận, xếp theo giờ lấy', opts, async () => {
  const res = await call('Nhân viên', 'GET', '/staff/orders');
  assert.equal(res.status, 200);
  const { rows } = await pool.query(`SELECT id FROM orders WHERE status = 'awaiting_accept' ORDER BY pickup_at, id`);
  assert.deepEqual(res.body.data.map((o) => o.id), rows.map((r) => r.id));
});

test('?status=awaiting_accept,preparing,ready: đủ ba trạng thái, xếp theo giờ lấy; đơn Đã xong chỉ lấy hôm nay', opts, async () => {
  const res = await call('Nhân viên', 'GET', '/staff/orders?status=awaiting_accept,preparing,ready');
  assert.equal(res.status, 200);
  const { rows } = await pool.query(
    `SELECT id FROM orders
      WHERE status IN ('awaiting_accept', 'preparing')
         OR (status = 'ready' AND (pickup_at AT TIME ZONE 'Asia/Ho_Chi_Minh')::date = (now() AT TIME ZONE 'Asia/Ho_Chi_Minh')::date)
      ORDER BY pickup_at, id`,
  );
  assert.deepEqual(res.body.data.map((o) => o.id), rows.map((r) => r.id));
  const times = res.body.data.map((o) => Date.parse(o.pickup_at));
  assert.deepEqual(times, [...times].sort((a, b) => a - b));
  for (const o of res.body.data) assert.ok(Array.isArray(o.items) && o.items.length > 0, 'có đủ món');
});

test('đơn Đã xong: chỉ đơn có giờ lấy trong ngày đang xét (giờ Việt Nam)', opts, async () => {
  const { rows } = await pool.query(`SELECT id, pickup_at FROM orders WHERE status = 'ready' ORDER BY id LIMIT 1`);
  assert.ok(rows[0], 'dữ liệu mẫu cần một đơn Đã xong');
  const pickup = new Date(rows[0].pickup_at);
  const sameDay = await queries.listWaitingOrders(['ready'], pickup);
  assert.ok(sameDay.some((o) => o.id === rows[0].id), 'ngày lấy của đơn: có');
  const nextDay = await queries.listWaitingOrders(['ready'], new Date(pickup.getTime() + 24 * 3600_000));
  assert.ok(!nextDay.some((o) => o.id === rows[0].id), 'hôm sau: không còn');
});

test('status sai: 400 VALIDATION_FAILED kèm câu dưới ô status', opts, async () => {
  for (const q of ['cancelled', 'awaiting_payment', 'preparing,done', '', 'preparing&status=ready']) {
    const res = await call('Nhân viên', 'GET', `/staff/orders?status=${q}`);
    assert.equal(res.status, 400, `?status=${q}`);
    assert.equal(res.body.error.code, 'VALIDATION_FAILED');
    assert.ok(res.body.error.fields.status, `?status=${q}: có câu ở fields.status`);
  }
});

// ---------------------------------------------------------------- Việc 14b: báo đơn xong

test('nhân viên báo xong đơn Đang pha: Đã xong; bấm lần hai: 409 ORDER_ALREADY_READY; Lan nhận tin', opts, async () => {
  const order = await newOrder('preparing');
  const lan = new WebSocket(liveUrl);
  sockets.push(lan);
  const messages = [];
  lan.addEventListener('message', (e) => messages.push(JSON.parse(e.data)));
  await new Promise((resolve) => lan.addEventListener('open', resolve, { once: true }));
  lan.send(JSON.stringify({ type: 'auth', access_token: people.Lan.token }));
  while (!messages.some((m) => m.type === 'ready')) await sleep(20);

  const first = await call('Nhân viên', 'POST', `/orders/${order.id}/ready`);
  assert.equal(first.status, 200);
  assert.equal(first.body.data.status, 'ready');
  assert.equal(first.body.data.order_code, order.order_code);

  const again = await call('Nhân viên', 'POST', `/orders/${order.id}/ready`);
  assert.equal(again.status, 409);
  assert.deepEqual(again.body, { error: { code: 'ORDER_ALREADY_READY', message: 'Đơn này đã báo xong rồi.' } });

  for (let i = 0; i < 50 && !messages.some((m) => m.type === 'order_status'); i++) await sleep(20);
  const statuses = messages.filter((m) => m.type === 'order_status');
  assert.equal(statuses.length, 1, 'một tin, không có tin cho lần bấm hai');
  assert.equal(statuses[0].data.status, 'ready');
});

test('báo xong đơn chưa nhận hoặc đã hủy: 409 đúng mã, đơn không đổi', opts, async () => {
  const waiting = await newOrder('awaiting_accept');
  const notYet = await call('Nhân viên', 'POST', `/orders/${waiting.id}/ready`);
  assert.equal(notYet.status, 409);
  assert.equal(notYet.body.error.code, 'ORDER_NOT_PREPARING');
  assert.equal(notYet.body.error.message, 'Đơn chưa được nhận nên chưa báo xong được.');

  const cancelled = await newOrder('awaiting_accept');
  await data.markOrderCancelled(cancelled.id, 'customer', testClient);
  const res = await call('Nhân viên', 'POST', `/orders/${cancelled.id}/ready`);
  assert.equal(res.status, 409);
  assert.equal(res.body.error.code, 'ORDER_CANCELLED');

  const { rows } = await testClient.query('SELECT id, status FROM orders WHERE id = ANY($1::int[]) ORDER BY id', [[waiting.id, cancelled.id]]);
  assert.deepEqual(rows.map((r) => r.status), ['awaiting_accept', 'cancelled']);
});

test('đơn không có: 404 ORDER_NOT_FOUND', opts, async () => {
  const res = await call('Nhân viên', 'POST', '/orders/2000000000/ready');
  assert.equal(res.status, 404);
  assert.equal(res.body.error.code, 'ORDER_NOT_FOUND');
});

test('khách Lan dùng việc của quầy: 403, kể cả với đơn của chính Lan', opts, async () => {
  const order = await newOrder('preparing');
  for (const [method, path] of [
    ['GET', '/staff/orders?status=awaiting_accept,preparing,ready'],
    ['POST', `/orders/${order.id}/ready`],
  ]) {
    const res = await call('Lan', method, path);
    assert.equal(res.status, 403, `${method} ${path}`);
    assert.equal(res.body.error.code, 'FORBIDDEN');
  }
  const { rows } = await testClient.query('SELECT status FROM orders WHERE id = $1', [order.id]);
  assert.equal(rows[0].status, 'preparing', 'đơn không đổi');
});
