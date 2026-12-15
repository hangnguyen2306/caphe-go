// Phân quyền theo vai trò, gọi thật vào máy chủ và cơ sở dữ liệu có sẵn (khách Lan, khách Bảo, nhân viên).
// Không làm đổi dữ liệu: chỉ đọc, hoặc thử việc bị cấm (bị chặn trước khi đụng tới đơn).
// Tự tạo thẻ đăng nhập bằng AUTH_SECRET, không cần xin mã 6 số.
// Chạy: node --env-file=.env --test tests/roles.test.js (trong api/). Thiếu DATABASE_URL hoặc AUTH_SECRET thì bỏ qua.
import assert from 'node:assert/strict';
import { after, before, test } from 'node:test';

const ready = Boolean(process.env.DATABASE_URL && process.env.AUTH_SECRET);
const opts = { skip: !ready && 'chưa có DATABASE_URL hoặc AUTH_SECRET' };
const FORBIDDEN_MESSAGE = 'Bạn không có quyền làm việc này.';

let server;
let base;
let pool;
let sign;
const tokens = {};
const orderOf = {}; // đơn có sẵn của từng người
const results = []; // để in bảng cuối cùng

before(async () => {
  if (!ready) return;
  const { createApp } = await import('../src/app.js');
  ({ signAccessToken: sign } = await import('../src/logic/tokens.js'));
  ({ pool } = await import('../src/data/db.js'));
  for (const [name, email] of [['Lan', 'lan@example.com'], ['Bảo', 'bao@example.com'], ['Nhân viên', 'nhanvien@example.com']]) {
    const { rows } = await pool.query(`SELECT id, role FROM users WHERE email = $1`, [email]);
    tokens[name] = sign(rows[0].id, rows[0].role, 300, process.env.AUTH_SECRET);
    tokens[`${name}#id`] = rows[0].id;
    const own = await pool.query(`SELECT id FROM orders WHERE user_id = $1 ORDER BY id LIMIT 1`, [rows[0].id]);
    orderOf[name] = own.rows[0]?.id;
  }
  assert.ok(orderOf.Lan && orderOf['Bảo'], 'cần Lan và Bảo mỗi người có ít nhất một đơn');
  server = createApp().listen(0, '127.0.0.1');
  await new Promise((resolve) => server.once('listening', resolve));
  base = `http://127.0.0.1:${server.address().port}/api/v1`;
});

after(async () => {
  if (server) await new Promise((resolve) => server.close(resolve));
  if (pool) await pool.end();
  if (results.length) {
    console.log('\nBẢNG KẾT QUẢ PHÂN QUYỀN');
    console.table(results);
  }
});

// Gọi một việc rồi ghi vào bảng kết quả.
async function call(who, task, method, path, { token = tokens[who], headers = {}, body } = {}) {
  const init = { method, headers: { ...headers } };
  if (token) init.headers.Authorization = `Bearer ${token}`;
  if (body !== undefined) {
    init.headers['Content-Type'] = 'application/json';
    init.body = JSON.stringify(body);
  }
  const r = await fetch(base + path, init);
  const json = await r.json();
  results.push({ 'Việc': task, 'Người thử': who, 'Mã nhận được': r.status, 'Mã lỗi': json.error?.code ?? '-' });
  return { status: r.status, body: json };
}

function assertForbidden(res) {
  assert.equal(res.status, 403);
  assert.equal(res.body.error.code, 'FORBIDDEN');
  assert.equal(res.body.error.message, FORBIDDEN_MESSAGE);
}

test('khách Lan thử việc của quầy: bị 403 kèm câu tiếng Việt', opts, async () => {
  assertForbidden(await call('Lan', 'Xem đơn chờ nhận', 'GET', '/staff/orders'));
  assertForbidden(await call('Lan', 'Nhận đơn (đơn của chính Lan)', 'POST', `/orders/${orderOf.Lan}/accept`));
});

test('khách Bảo thử việc của quầy: bị 403', opts, async () => {
  assertForbidden(await call('Bảo', 'Xem đơn chờ nhận', 'GET', '/staff/orders'));
  assertForbidden(await call('Bảo', 'Nhận đơn', 'POST', `/orders/${orderOf['Bảo']}/accept`));
});

test('nhân viên thử việc của khách: bị 403', opts, async () => {
  assertForbidden(await call('Nhân viên', 'Đặt đơn', 'POST', '/orders', { body: {} }));
  assertForbidden(await call('Nhân viên', 'Xem danh sách đơn của tôi', 'GET', '/orders'));
  assertForbidden(await call('Nhân viên', 'Hủy đơn', 'POST', `/orders/${orderOf.Lan}/cancel`));
  assertForbidden(await call('Nhân viên', 'Hỏi đặt lại đơn cũ', 'GET', `/orders/${orderOf.Lan}/reorder`));
});

test('Lan thử đụng đơn của Bảo: "không tìm thấy" (404) đúng docs/api.md', opts, async () => {
  const id = orderOf['Bảo'];
  const read = await call('Lan', 'Đọc chi tiết đơn của Bảo', 'GET', `/orders/${id}`);
  const cancel = await call('Lan', 'Hủy đơn của Bảo', 'POST', `/orders/${id}/cancel`);
  const reorder = await call('Lan', 'Đặt lại đơn của Bảo', 'GET', `/orders/${id}/reorder`);
  for (const res of [read, cancel, reorder]) {
    assert.equal(res.status, 404);
    assert.equal(res.body.error.code, 'ORDER_NOT_FOUND');
  }
  // Không lộ đơn có tồn tại hay không: trả lời y hệt đơn không có thật.
  const ghost = await call('Lan', 'Đọc đơn không có thật', 'GET', '/orders/2000000000');
  assert.deepEqual(read.body, ghost.body);
});

test('Bảo thử đọc đơn của Lan: 404; đọc đơn của mình: 200', opts, async () => {
  const other = await call('Bảo', 'Đọc chi tiết đơn của Lan', 'GET', `/orders/${orderOf.Lan}`);
  assert.equal(other.status, 404);
  const own = await call('Bảo', 'Đọc chi tiết đơn của chính Bảo', 'GET', `/orders/${orderOf['Bảo']}`);
  assert.equal(own.status, 200);
  assert.equal(own.body.data.id, orderOf['Bảo']);
});

test('danh sách đơn của Lan không lẫn đơn của Bảo', opts, async () => {
  const res = await call('Lan', 'Xem danh sách đơn của tôi', 'GET', '/orders?limit=100');
  assert.equal(res.status, 200);
  assert.ok(res.body.data.length > 0);
  assert.ok(!res.body.data.some((o) => o.id === orderOf['Bảo']));
});

test('nhân viên được xem mọi đơn và đơn chờ nhận', opts, async () => {
  assert.equal((await call('Nhân viên', 'Đọc chi tiết đơn của Lan', 'GET', `/orders/${orderOf.Lan}`)).status, 200);
  assert.equal((await call('Nhân viên', 'Đọc chi tiết đơn của Bảo', 'GET', `/orders/${orderOf['Bảo']}`)).status, 200);
  assert.equal((await call('Nhân viên', 'Xem đơn chờ nhận', 'GET', '/staff/orders')).status, 200);
});

test('nhân viên nhận đơn đã hủy: không bị 403 (đúng vai trò), bị từ chối vì đơn đã hủy', opts, async () => {
  const { rows } = await pool.query(`SELECT id FROM orders WHERE status = 'cancelled' ORDER BY id LIMIT 1`);
  assert.ok(rows[0], 'cần có một đơn đã hủy');
  const res = await call('Nhân viên', 'Nhận đơn đã hủy', 'POST', `/orders/${rows[0].id}/accept`);
  assert.notEqual(res.status, 403);
  assert.equal(res.body.error.code, 'ORDER_CANCELLED');
  const after = await pool.query(`SELECT status FROM orders WHERE id = $1`, [rows[0].id]);
  assert.equal(after.rows[0].status, 'cancelled'); // không đổi
});

test('chưa đăng nhập: 401 ở mọi việc cần đăng nhập', opts, async () => {
  for (const [task, method, path] of [
    ['Xem danh sách đơn của tôi', 'GET', '/orders'],
    ['Đọc chi tiết một đơn', 'GET', `/orders/${orderOf.Lan}`],
    ['Xem đơn chờ nhận', 'GET', '/staff/orders'],
    ['Nhận đơn', 'POST', `/orders/${orderOf.Lan}/accept`],
  ]) {
    const res = await call('(không thẻ)', task, method, path, { token: null });
    assert.equal(res.status, 401, task);
    assert.equal(res.body.error.code, 'UNAUTHENTICATED');
  }
});

test('vai trò do app gửi lên không được tin: thẻ ghi "chủ quán" nhưng tài khoản là khách vẫn bị 403', opts, async () => {
  // Thẻ ký đúng khóa của server nhưng tự khai role=owner cho tài khoản Lan.
  const lying = sign(tokens['Lan#id'], 'owner', 300, process.env.AUTH_SECRET);
  assertForbidden(await call('Lan (thẻ khai là chủ quán)', 'Xem đơn chờ nhận', 'GET', '/staff/orders', { token: lying }));
  // Header hoặc nội dung gửi kèm vai trò cũng bị bỏ qua.
  assertForbidden(
    await call('Lan (gửi kèm header role)', 'Xem đơn chờ nhận', 'GET', '/staff/orders', {
      token: tokens.Lan,
      headers: { 'X-Role': 'owner', 'X-User-Role': 'owner', 'X-User-Id': '1' },
    }),
  );
  assertForbidden(
    await call('Lan (gửi kèm body role)', 'Nhận đơn', 'POST', `/orders/${orderOf.Lan}/accept`, { token: tokens.Lan, body: { role: 'owner' } }),
  );
});

test('thẻ giả (sai chữ ký) hoặc thẻ khai staff cho tài khoản khách: không có quyền', opts, async () => {
  const forged = sign(tokens['Lan#id'], 'owner', 300, 'khoa-gia-khong-phai-cua-server-0123456789');
  const res = await call('Thẻ giả', 'Xem đơn chờ nhận', 'GET', '/staff/orders', { token: forged });
  assert.equal(res.status, 401);
});
