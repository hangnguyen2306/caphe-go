// Kênh báo tin trực tiếp (WebSocket): kiểm vé lúc nối, chỉ chủ đơn nhận tin, nối lại thì có ngay
// trạng thái hiện tại. Gọi thật vào máy chủ và cơ sở dữ liệu có sẵn (khách Lan, khách Bảo, nhân viên).
//
// KHÔNG để lại dữ liệu: đơn thử được tạo trong MỘT giao dịch rồi hủy (ROLLBACK). Máy chủ thử dùng
// đúng giao dịch đó khi nhân viên nhận đơn và khách hủy đơn (tham số `transaction` của createApp).
// Bên gọi là WebSocket có sẵn của Node, không cần gói thêm.
// Chạy: node --env-file=.env --test tests/live.test.js (trong api/). Thiếu DATABASE_URL hoặc AUTH_SECRET thì bỏ qua.
import assert from 'node:assert/strict';
import { randomBytes, randomUUID } from 'node:crypto';
import { after, before, test } from 'node:test';

const ready = Boolean(process.env.DATABASE_URL && process.env.AUTH_SECRET);
const opts = { skip: !ready && 'chưa có DATABASE_URL hoặc AUTH_SECRET' };
const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

let pool;
let data;
let sign;
let server;
let base;
let liveUrl;
let testClient; // giữ giao dịch của các đơn thử, hủy ở cuối
const requestIds = [];
const people = {}; // tên -> { id, role, token }
const sockets = []; // mọi kênh đã mở, để đóng hết ở cuối kể cả khi một bài hỏng giữa chừng

before(async () => {
  if (!ready) return;
  ({ pool } = await import('../src/data/db.js'));
  data = await import('../src/data/orders.js');
  ({ signAccessToken: sign } = await import('../src/logic/tokens.js'));
  const { createApp } = await import('../src/app.js');
  const { attachLiveChannel, LIVE_PATH } = await import('../src/http/live.js');

  for (const [name, email] of [['Lan', 'lan@example.com'], ['Bảo', 'bao@example.com'], ['Nhân viên', 'nhanvien@example.com']]) {
    const { rows } = await pool.query('SELECT id, role FROM users WHERE email = $1', [email]);
    people[name] = { ...rows[0], token: sign(rows[0].id, rows[0].role, 300, process.env.AUTH_SECRET) };
  }

  testClient = await pool.connect();
  await testClient.query('BEGIN');
  // Mọi việc hủy, nhận đơn của máy chủ thử chạy trong giao dịch thử (không ghi thật).
  const transaction = (work) => work(testClient);
  server = createApp({ transaction }).listen(0, '127.0.0.1');
  await new Promise((resolve) => server.once('listening', resolve));
  attachLiveChannel(server, { authTimeoutMs: 500 });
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

// Tạo một đơn Chờ nhận của `owner` trong giao dịch thử.
async function newWaitingOrder(owner) {
  const requestId = randomUUID();
  requestIds.push(requestId);
  return data.insertOrder(
    {
      order_code: `CGW${randomBytes(3).toString('hex').toUpperCase()}`,
      user_id: people[owner].id,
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
      note: null,
    },
    testClient,
  );
}

// Mở kênh; ghi lại mọi tin nhận được và lúc kênh đóng.
async function connect({ auth } = {}) {
  const ws = new WebSocket(liveUrl);
  sockets.push(ws);
  const messages = [];
  ws.addEventListener('message', (e) => messages.push(JSON.parse(e.data)));
  const closed = new Promise((resolve) => ws.addEventListener('close', (e) => resolve({ code: e.code, reason: e.reason })));
  await new Promise((resolve, reject) => {
    ws.addEventListener('open', resolve, { once: true });
    ws.addEventListener('error', reject, { once: true });
  });
  if (auth) ws.send(JSON.stringify(auth));
  const waitFor = async (match, ms = 3000) => {
    const end = Date.now() + ms;
    while (Date.now() < end) {
      const found = messages.find(match);
      if (found) return found;
      await sleep(20);
    }
    assert.fail(`không nhận được tin mong đợi; đã nhận: ${JSON.stringify(messages)}`);
  };
  return { ws, messages, closed, waitFor };
}

// Nối bằng vé của một người và chờ server báo "ready".
async function connectAs(name, watch) {
  const conn = await connect({ auth: { type: 'auth', access_token: people[name].token, ...(watch && { watch }) } });
  await conn.waitFor((m) => m.type === 'ready');
  return conn;
}

async function staff(method, path) {
  const r = await fetch(base + path, { method, headers: { Authorization: `Bearer ${people['Nhân viên'].token}` } });
  return { status: r.status, body: await r.json() };
}

test('Lan nhận tin đơn của Lan (mã đơn, trạng thái mới), Bảo không nhận', opts, async () => {
  const order = await newWaitingOrder('Lan');
  const lan = await connectAs('Lan');
  const bao = await connectAs('Bảo');

  const accepted = await staff('POST', `/orders/${order.id}/accept`);
  assert.equal(accepted.status, 200);
  assert.equal(accepted.body.data.status, 'preparing');

  const tin = await lan.waitFor((m) => m.type === 'order_status');
  assert.deepEqual(tin, {
    type: 'order_status',
    event: 'changed',
    data: { order_id: order.id, order_code: order.order_code, status: 'preparing', cancel_reason: null },
  });

  await sleep(300); // cho tin (nếu có) kịp tới Bảo
  assert.deepEqual(bao.messages.map((m) => m.type), ['ready'], 'Bảo không nhận tin đơn của Lan');
  lan.ws.close();
  bao.ws.close();
});

test('khách Lan hủy đơn: Lan nhận tin "cancelled"; hủy lại đơn đã hủy thì không có tin thứ hai; Bảo không nhận', opts, async () => {
  const order = await newWaitingOrder('Lan');
  const lan = await connectAs('Lan');
  const bao = await connectAs('Bảo');

  const cancel = () =>
    fetch(`${base}/orders/${order.id}/cancel`, { method: 'POST', headers: { Authorization: `Bearer ${people.Lan.token}` } });
  assert.equal((await cancel()).status, 200);
  const tin = await lan.waitFor((m) => m.type === 'order_status');
  assert.equal(tin.data.status, 'cancelled');
  assert.equal(tin.data.cancel_reason, 'customer');

  assert.equal((await cancel()).status, 200);
  await sleep(300);
  assert.equal(lan.messages.filter((m) => m.type === 'order_status').length, 1);
  assert.deepEqual(bao.messages.map((m) => m.type), ['ready']);
  lan.ws.close();
  bao.ws.close();
});

test('nối lại: gửi ngay trạng thái hiện tại của đơn đang xem; đơn của người khác hoặc không có thì bỏ qua', opts, async () => {
  // Đơn có sẵn (đã ghi thật) của Lan và của Bảo.
  const own = (await pool.query('SELECT id, order_code, status, cancel_reason FROM orders WHERE user_id = $1 ORDER BY id LIMIT 1', [people.Lan.id])).rows[0];
  const other = (await pool.query('SELECT id FROM orders WHERE user_id = $1 ORDER BY id LIMIT 1', [people['Bảo'].id])).rows[0];
  const expected = {
    type: 'order_status',
    event: 'current',
    data: { order_id: own.id, order_code: own.order_code, status: own.status, cancel_reason: own.cancel_reason },
  };

  for (let lan = 1; lan <= 2; lan++) {
    const conn = await connectAs('Lan', [own.id, other.id, 2000000000]);
    await conn.waitFor((m) => m.type === 'order_status');
    await sleep(200);
    const statuses = conn.messages.filter((m) => m.type === 'order_status');
    assert.deepEqual(statuses, [expected], `lần nối thứ ${lan}: chỉ đơn của Lan, đúng trạng thái trong cơ sở dữ liệu`);
    conn.ws.close(); // mất kết nối, rồi nối lại ở vòng sau
    await conn.closed;
  }
});

test('thiếu vé: tin đầu không phải vé, hoặc không gửi gì: báo UNAUTHENTICATED và đóng kênh 4401', opts, async () => {
  const wrong = await connect({ auth: { type: 'hello' } });
  assert.equal((await wrong.closed).code, 4401);
  assert.equal(wrong.messages[0].error.code, 'UNAUTHENTICATED');

  const silent = await connect(); // không gửi gì: hết 0,5 giây (bài thử) thì bị đóng
  assert.equal((await silent.closed).code, 4401);
  assert.equal(silent.messages[0].error.message, 'Bạn cần gửi vé đăng nhập ngay khi nối kênh.');
});

test('vé hết hạn hoặc sai chữ ký: từ chối, đóng kênh 4401, không nhận tin nào', opts, async () => {
  const expired = sign(people.Lan.id, 'customer', 60, process.env.AUTH_SECRET, Date.now() - 120_000);
  const forged = sign(people.Lan.id, 'customer', 300, 'khoa-bi-mat-sai-khoa-bi-mat-sai-khoa');
  for (const token of [expired, forged]) {
    const conn = await connect({ auth: { type: 'auth', access_token: token } });
    assert.equal((await conn.closed).code, 4401);
    assert.deepEqual(conn.messages, [{ type: 'error', error: { code: 'UNAUTHENTICATED', message: 'Bạn cần đăng nhập lại.' } }]);
  }
});

test('vé hết hạn giữa chừng: server đóng kênh 4401 để app đổi vé rồi nối lại', opts, async () => {
  const shortToken = sign(people.Lan.id, 'customer', 2, process.env.AUTH_SECRET);
  const conn = await connect({ auth: { type: 'auth', access_token: shortToken } });
  await conn.waitFor((m) => m.type === 'ready');
  const { code } = await conn.closed;
  assert.equal(code, 4401);
  assert.equal(conn.messages.at(-1).error.message, 'Vé đăng nhập đã hết hạn, bạn nối lại bằng vé mới.');
});

test('nhân viên nối kênh của khách: 4403 FORBIDDEN', opts, async () => {
  const conn = await connect({ auth: { type: 'auth', access_token: people['Nhân viên'].token } });
  assert.equal((await conn.closed).code, 4403);
  assert.equal(conn.messages[0].error.code, 'FORBIDDEN');
});

test('"watch" sai dạng: 4400 VALIDATION_FAILED', opts, async () => {
  const conn = await connect({ auth: { type: 'auth', access_token: people.Lan.token, watch: ['10', -1] } });
  assert.equal((await conn.closed).code, 4400);
  assert.equal(conn.messages[0].error.code, 'VALIDATION_FAILED');
});

test('địa chỉ khác /api/v1/live: không nối được', opts, async () => {
  const ws = new WebSocket(liveUrl.replace('/live', '/khong-co'));
  const result = await new Promise((resolve) => {
    ws.addEventListener('open', () => resolve('open'));
    ws.addEventListener('error', () => resolve('error'));
  });
  assert.equal(result, 'error');
});
