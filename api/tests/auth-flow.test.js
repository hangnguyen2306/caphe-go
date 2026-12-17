// Gọi thật vào đăng nhập, trên cơ sở dữ liệu thật và một máy chủ SMTP giả (không gửi email đi đâu).
// Chạy: node --env-file=.env --test tests/auth-flow.test.js (trong api/). Thiếu DATABASE_URL hoặc AUTH_SECRET thì bỏ qua.
//
// Bài kiểm tra ghi dữ liệu thật vào otp_codes và refresh_tokens, và tạo MỘT tài khoản khách cố định
// (kiemthu.dangnhap@example.com) nếu chưa có. Đầu và cuối mỗi bài, các dòng mã và vé của email thử bị xóa
// (app_api được phép xóa hai bảng này) để không dính giới hạn "5 lần / 15 phút" của lần chạy trước.
import assert from 'node:assert/strict';
import { after, afterEach, before, beforeEach, test } from 'node:test';
import { startFakeSmtp } from '../tools/fake-smtp.js';

const ready = Boolean(process.env.DATABASE_URL && process.env.AUTH_SECRET);
const opts = { skip: !ready && 'chưa có DATABASE_URL hoặc AUTH_SECRET' };
const EMAIL = 'kiemthu.dangnhap@example.com';

let pool;
let smtp;
let inbox; // email giả nhận được, mới nhất ở cuối
let server;
let base;
let createApp;
let createRateLimiter;
let sendOtpEmail;
let signAccessToken;
let logs; // mọi thứ máy chủ ghi ra console trong lúc thử

const realConsole = { log: console.log, warn: console.warn, error: console.error, info: console.info };

async function startApp(options = {}) {
  const app = createApp({
    // Bộ giới hạn IP rộng rãi để các bài không dính nhau; bài riêng về IP dùng bộ mặc định.
    otpIpLimiter: createRateLimiter({ max: 1000, windowSeconds: 900 }),
    // Gửi bằng đúng bộ gửi SMTP thật, nhưng tới máy chủ giả.
    sendEmail: (email, code, ttl) => sendOtpEmail(email, code, ttl, {
      host: '127.0.0.1', port: smtp.port, secure: false, user: null, pass: null, from: 'caphego@example.com',
    }),
    ...options,
  });
  const s = app.listen(0, '127.0.0.1');
  await new Promise((resolve) => s.once('listening', resolve));
  return { s, url: `http://127.0.0.1:${s.address().port}/api/v1` };
}

before(async () => {
  if (!ready) return;
  ({ createApp } = await import('../src/app.js'));
  ({ createRateLimiter } = await import('../src/logic/rate-limit.js'));
  ({ sendOtpEmail } = await import('../src/data/mailer.js'));
  ({ signAccessToken } = await import('../src/logic/tokens.js'));
  ({ pool } = await import('../src/data/db.js'));
  inbox = [];
  smtp = await startFakeSmtp({ onMail: (mail) => inbox.push(mail) });
  ({ s: server, url: base } = await startApp());
});

after(async () => {
  if (!ready) return;
  await clean();
  await new Promise((resolve) => server.close(resolve));
  await smtp.close();
  await pool.end();
});

async function clean() {
  await pool.query('DELETE FROM otp_codes WHERE email = $1', [EMAIL]);
  await pool.query('DELETE FROM refresh_tokens WHERE user_id IN (SELECT id FROM users WHERE email = $1)', [EMAIL]);
}

beforeEach(async () => {
  if (!ready) return;
  await clean();
  inbox.length = 0;
  logs = [];
  for (const name of Object.keys(realConsole)) {
    console[name] = (...args) => { logs.push(args.map(String).join(' ')); };
  }
});
// Trả console về như cũ ngay khi bài xong để kết quả của chính bộ kiểm tra không bị nuốt.
afterEach(() => { Object.assign(console, realConsole); });

const post = async (path, body, headers = {}, url = base) => {
  const r = await fetch(url + path, { method: 'POST', headers: { 'Content-Type': 'application/json', ...headers }, body: JSON.stringify(body) });
  return { status: r.status, headers: r.headers, body: await r.json() };
};
const waitForMail = async (count = 1) => {
  for (let i = 0; i < 100 && inbox.length < count; i += 1) await new Promise((r) => setTimeout(r, 20));
  assert.ok(inbox.length >= count, 'không nhận được email');
  return inbox[count - 1];
};
const codeOf = (mail) => /(\d{6})/.exec(mail.text)[1];
// Xin mã rồi đọc mã từ email giả.
async function requestCode(email = EMAIL) {
  const before = inbox.length;
  const r = await post('/auth/otp', { email });
  assert.equal(r.status, 200);
  return codeOf(await waitForMail(before + 1));
}
async function loginOk() {
  const code = await requestCode();
  const r = await post('/auth/login', { email: EMAIL, code });
  assert.equal(r.status, 200, JSON.stringify(r.body));
  return r.body.data;
}
const wrongCode = (real) => (real === '000000' ? '111111' : '000000');
const otpRow = async () => (await pool.query('SELECT * FROM otp_codes WHERE email = $1 ORDER BY id DESC LIMIT 1', [EMAIL])).rows[0];

// ============================================================================ Xin mã

test('xin mã: luôn trả cùng một câu, dù email đúng, sai dạng, hay chưa từng có', opts, async () => {
  const bodies = [];
  for (const email of [EMAIL, 'khong-phai-email', 'chua.ai.dung@example.com', '', 123]) {
    const r = await post('/auth/otp', { email });
    assert.equal(r.status, 200, String(email));
    bodies.push(JSON.stringify(r.body));
  }
  assert.equal(new Set(bodies).size, 1, 'mọi câu trả lời phải giống hệt nhau');
  assert.equal(JSON.parse(bodies[0]).data.message, 'Nếu email hợp lệ, mã đã được gửi.');
  await pool.query('DELETE FROM otp_codes WHERE email = $1', ['chua.ai.dung@example.com']);
});

test('xin mã: chỉ lưu bản băm, mã sống 5 phút, email nhận được mã 6 số', opts, async () => {
  const code = await requestCode();
  assert.match(code, /^\d{6}$/);
  const row = await otpRow();
  assert.notEqual(row.code_hash, code);
  assert.match(row.code_hash, /^[0-9a-f]{64}$/, 'bản băm dài 64 ký tự hex');
  assert.ok(!row.code_hash.includes(code));
  const lifetime = (row.expires_at - row.created_at) / 1000;
  assert.ok(lifetime > 299 && lifetime < 301, `sống ${lifetime} giây`);
  assert.equal(inbox[0].to, EMAIL);
  assert.match(inbox[0].subject, /CàPhê Go/);
});

test('xin mã: không ghi mã 6 số hay vé ra nhật ký', opts, async () => {
  const code = await requestCode();
  const session = (await post('/auth/login', { email: EMAIL, code })).body.data;
  await post('/auth/refresh', { refresh_token: session.refresh_token });
  const all = logs.join('\n');
  assert.ok(!all.includes(code), 'mã 6 số xuất hiện trong nhật ký');
  assert.ok(!all.includes(session.refresh_token), 'vé dài xuất hiện trong nhật ký');
  assert.ok(!all.includes(session.access_token), 'vé ngắn xuất hiện trong nhật ký');
});

test('xin mã: mỗi email chỉ 5 lần / 15 phút, lần thứ 6 trả 429 kèm câu tiếng Việt', opts, async () => {
  for (let i = 1; i <= 5; i += 1) assert.equal((await post('/auth/otp', { email: EMAIL })).status, 200, `lần ${i}`);
  const r = await post('/auth/otp', { email: EMAIL });
  assert.equal(r.status, 429);
  assert.equal(r.body.error.code, 'OTP_TOO_MANY');
  assert.match(r.body.error.message, /xin mã quá nhiều lần.*thử lại sau \d+ phút/);
  assert.ok(Number(r.headers.get('retry-after')) > 0);
  assert.ok(r.body.error.retry_after_seconds > 0 && r.body.error.retry_after_seconds <= 900);
  assert.equal((await pool.query('SELECT count(*)::int AS n FROM otp_codes WHERE email = $1', [EMAIL])).rows[0].n, 5, 'lần bị từ chối không tạo mã');
  // Email khác không bị ảnh hưởng.
  assert.equal((await post('/auth/otp', { email: 'nguoi.khac@example.com' })).status, 200);
  await pool.query('DELETE FROM otp_codes WHERE email = $1', ['nguoi.khac@example.com']);
});

test('xin mã: mỗi IP chỉ 5 lần / 15 phút (kể cả email sai dạng), lần thứ 6 trả 429', opts, async () => {
  const { s, url } = await startApp({ otpIpLimiter: undefined }); // dùng bộ giới hạn mặc định
  try {
    for (let i = 1; i <= 5; i += 1) assert.equal((await post('/auth/otp', { email: 'sai-dang' }, {}, url)).status, 200, `lần ${i}`);
    const r = await post('/auth/otp', { email: 'sai-dang' }, {}, url);
    assert.equal(r.status, 429);
    assert.equal(r.body.error.code, 'OTP_TOO_MANY');
    assert.match(r.body.error.message, /thử lại sau \d+ phút/);
    // Tự khai X-Forwarded-For không đổi được IP.
    assert.equal((await post('/auth/otp', { email: 'sai-dang' }, { 'X-Forwarded-For': '9.9.9.9' }, url)).status, 429);
  } finally {
    await new Promise((resolve) => s.close(resolve));
  }
});

test('bộ giới hạn IP: cửa sổ trượt, hết 15 phút thì xin lại được', opts, async () => {
  let t = 1_000_000;
  const limiter = createRateLimiter({ max: 5, windowSeconds: 900, now: () => t });
  for (let i = 0; i < 5; i += 1) { assert.equal(limiter.hit('ip').ok, true); t += 1000; }
  const denied = limiter.hit('ip');
  assert.equal(denied.ok, false);
  assert.equal(denied.retryAfterSeconds, 895); // lần đầu tiên rời khỏi cửa sổ sau 900 giây tính từ lúc đó
  assert.equal(limiter.hit('ip-khac').ok, true);
  t += 895 * 1000;
  assert.equal(limiter.hit('ip').ok, true);
});

// ===================================================================== Xác nhận mã

test('xác nhận: đúng mã thì tạo khách, trả vé ngắn 15 phút và vé dài 30 ngày (chỉ lưu bản băm)', opts, async () => {
  const session = await loginOk();
  assert.equal(session.user.email, EMAIL);
  assert.equal(session.user.role, 'customer');
  assert.equal(session.expires_in, 900);

  const payload = JSON.parse(Buffer.from(session.access_token.split('.')[1], 'base64url').toString());
  assert.equal(payload.exp - payload.iat, 15 * 60, 'vé ngắn sống 15 phút');

  const { rows } = await pool.query(
    `SELECT token_hash, extract(epoch FROM (expires_at - created_at))/86400 AS days
       FROM refresh_tokens WHERE user_id = $1`, [session.user.id]);
  assert.equal(rows.length, 1);
  assert.notEqual(rows[0].token_hash, session.refresh_token, 'vé dài không được lưu nguyên bản');
  assert.match(rows[0].token_hash, /^[0-9a-f]{64}$/);
  assert.ok(Math.abs(rows[0].days - 30) < 0.01, `vé dài sống ${rows[0].days} ngày`);

  assert.ok((await pool.query('SELECT used_at FROM otp_codes WHERE email = $1', [EMAIL])).rows[0].used_at, 'mã đã dùng thì đánh dấu');
  const reuse = await post('/auth/login', { email: EMAIL, code: codeOf(inbox[0]) });
  assert.equal(reuse.status, 400, 'mã dùng rồi không dùng lại được');
  assert.equal(reuse.body.error.code, 'OTP_EXPIRED');
});

test('MÃ SAI 5 LẦN: lần thứ 5 mã bị hủy, nhập đúng sau đó cũng không vào được', opts, async () => {
  const real = await requestCode();
  for (let i = 1; i <= 4; i += 1) {
    const r = await post('/auth/login', { email: EMAIL, code: wrongCode(real) });
    assert.equal(r.status, 400, `lần ${i}`);
    assert.equal(r.body.error.code, 'OTP_WRONG', `lần ${i}`);
  }
  const fifth = await post('/auth/login', { email: EMAIL, code: wrongCode(real) });
  assert.equal(fifth.status, 429);
  assert.equal(fifth.body.error.code, 'OTP_LOCKED');
  assert.match(fifth.body.error.message, /sai quá nhiều lần, mã đã bị hủy/);

  const row = await otpRow();
  assert.equal(row.attempts, 5);
  assert.ok(row.expires_at <= new Date(), 'mã bị hủy: cho hết hạn ngay');
  assert.equal(row.used_at, null);

  // Nhập đúng mã sau khi đã bị hủy: vẫn bị từ chối, không có vé nào được cấp.
  const late = await post('/auth/login', { email: EMAIL, code: real });
  assert.equal(late.status, 429);
  assert.equal(late.body.error.code, 'OTP_LOCKED');
  assert.equal(late.body.data, undefined);
  assert.equal((await otpRow()).attempts, 5, 'không đếm thêm');
  const tokens = await pool.query('SELECT count(*)::int AS n FROM refresh_tokens WHERE user_id IN (SELECT id FROM users WHERE email = $1)', [EMAIL]);
  assert.equal(tokens.rows[0].n, 0);
});

test('MÃ HẾT HẠN: nhập đúng mã nhưng quá 5 phút thì bị từ chối', opts, async () => {
  const real = await requestCode();
  // Đẩy hạn về quá khứ (vẫn sau giờ tạo, đúng luật của bảng).
  await pool.query(`UPDATE otp_codes SET expires_at = created_at + interval '1 millisecond' WHERE email = $1`, [EMAIL]);
  const r = await post('/auth/login', { email: EMAIL, code: real });
  assert.equal(r.status, 400);
  assert.equal(r.body.error.code, 'OTP_EXPIRED');
  assert.equal(r.body.error.message, 'Mã đã hết hạn hoặc đã dùng rồi, bạn xin mã mới nhé.');
  assert.equal(r.body.data, undefined);
});

test('chưa xin mã mà đăng nhập thì bị từ chối', opts, async () => {
  const r = await post('/auth/login', { email: EMAIL, code: '123456' });
  assert.equal(r.status, 400);
  assert.equal(r.body.error.code, 'OTP_EXPIRED');
});

test('xin mã mới thì mã cũ không dùng được nữa', opts, async () => {
  const first = await requestCode();
  const second = await requestCode();
  if (first === second) return; // 1 phần triệu: trùng thì không có gì để thử
  const r = await post('/auth/login', { email: EMAIL, code: first });
  assert.equal(r.body.error.code, 'OTP_WRONG');
  assert.equal((await post('/auth/login', { email: EMAIL, code: second })).status, 200);
});

// ============================================================================ Đổi vé

test('đổi vé: mỗi lần đổi cấp cặp vé mới và thu hồi vé cũ', opts, async () => {
  const s0 = await loginOk();
  const r1 = await post('/auth/refresh', { refresh_token: s0.refresh_token });
  assert.equal(r1.status, 200);
  const s1 = r1.body.data;
  assert.notEqual(s1.refresh_token, s0.refresh_token);
  assert.notEqual(s1.access_token, s0.access_token);
  const { rows } = await pool.query('SELECT revoked_at FROM refresh_tokens WHERE user_id = $1 ORDER BY id', [s0.user.id]);
  assert.equal(rows.length, 2);
  assert.ok(rows[0].revoked_at, 'vé cũ bị thu hồi');
  assert.equal(rows[1].revoked_at, null, 'vé mới còn dùng được');
  assert.equal((await post('/auth/refresh', { refresh_token: s1.refresh_token })).status, 200, 'vé mới đổi tiếp được');
});

test('VÉ DÀI BỊ DÙNG LẠI: thu hồi mọi phiên của người đó', opts, async () => {
  const laptop = await loginOk(); // phiên 1
  const phone = await loginOk(); // phiên 2, cùng một người
  const stolen = laptop.refresh_token;
  const rotated = (await post('/auth/refresh', { refresh_token: stolen })).body.data; // vé gốc đã bị thu hồi, vé mới còn dùng

  // Kẻ giữ vé cũ (đã thu hồi) dùng lại: bị từ chối...
  const replay = await post('/auth/refresh', { refresh_token: stolen });
  assert.equal(replay.status, 401);
  assert.equal(replay.body.error.code, 'REFRESH_INVALID');

  // ...và MỌI phiên của người đó bị thu hồi, kể cả vé mới và phiên ở máy khác.
  const pending = await pool.query(
    'SELECT count(*)::int AS n FROM refresh_tokens WHERE user_id = $1 AND revoked_at IS NULL', [laptop.user.id]);
  assert.equal(pending.rows[0].n, 0, 'không còn vé dài nào dùng được');
  assert.equal((await post('/auth/refresh', { refresh_token: rotated.refresh_token })).status, 401, 'vé mới của phiên 1 bị thu hồi');
  assert.equal((await post('/auth/refresh', { refresh_token: phone.refresh_token })).status, 401, 'phiên ở máy khác bị thu hồi');
});

test('vé dài bị dùng lại chỉ thu hồi phiên của CHÍNH người đó', opts, async () => {
  const mine = await loginOk();
  const other = await pool.query(`SELECT id FROM users WHERE email = 'lan@example.com'`);
  // Dựng phiên của người khác bằng cách thêm thẳng một vé dài cho Lan (chỉ bản băm, như hệ thống thật).
  const { hashRefreshToken, newRefreshToken } = await import('../src/logic/tokens.js');
  const lanToken = newRefreshToken();
  await pool.query(
    `INSERT INTO refresh_tokens (user_id, token_hash, expires_at) VALUES ($1, $2, now() + interval '1 day')`,
    [other.rows[0].id, hashRefreshToken(lanToken)]);
  try {
    await post('/auth/refresh', { refresh_token: mine.refresh_token }); // đổi: vé gốc bị thu hồi
    await post('/auth/refresh', { refresh_token: mine.refresh_token }); // dùng lại: thu hồi mọi phiên của mình
    const lanStill = await pool.query('SELECT revoked_at FROM refresh_tokens WHERE token_hash = $1', [hashRefreshToken(lanToken)]);
    assert.equal(lanStill.rows[0].revoked_at, null, 'phiên của Lan không bị ảnh hưởng');
  } finally {
    await pool.query('DELETE FROM refresh_tokens WHERE token_hash = $1', [hashRefreshToken(lanToken)]);
  }
});

test('vé dài hết hạn hoặc bịa thì bị từ chối', opts, async () => {
  const s = await loginOk();
  await pool.query(`UPDATE refresh_tokens SET expires_at = created_at + interval '1 millisecond' WHERE user_id = $1`, [s.user.id]);
  assert.equal((await post('/auth/refresh', { refresh_token: s.refresh_token })).status, 401);
  assert.equal((await post('/auth/refresh', { refresh_token: 'khong-co-that' })).status, 401);
  assert.equal((await post('/auth/refresh', {})).status, 400);
});

// ========================================================================== Đăng xuất

test('đăng xuất: thu hồi vé dài; bấm hai lần hay vé lạ vẫn trả thành công', opts, async () => {
  const s0 = await loginOk();
  assert.equal((await post('/auth/logout', { refresh_token: s0.refresh_token })).status, 200);
  const row = await pool.query('SELECT revoked_at FROM refresh_tokens WHERE user_id = $1', [s0.user.id]);
  assert.ok(row.rows[0].revoked_at, 'vé dài bị thu hồi');
  assert.equal((await post('/auth/logout', { refresh_token: s0.refresh_token })).status, 200, 'đăng xuất lần hai vẫn thành công');
  assert.equal((await post('/auth/logout', { refresh_token: 'khong-co-that' })).status, 200);
  assert.equal((await post('/auth/logout', {})).status, 400);
});

test('đăng xuất hai lần không đụng tới phiên khác của người đó', opts, async () => {
  const a = await loginOk();
  const b = await loginOk();
  await post('/auth/logout', { refresh_token: a.refresh_token });
  await post('/auth/logout', { refresh_token: a.refresh_token }); // lần hai
  assert.equal((await post('/auth/refresh', { refresh_token: b.refresh_token })).status, 200, 'phiên b vẫn dùng được');
});

// ===================================================================== Cần đăng nhập → 401

test('việc cần đăng nhập mà thiếu vé, vé hết hạn, vé giả đều trả 401', opts, async () => {
  const get = async (headers) => {
    const r = await fetch(`${base}/orders`, { headers });
    return { status: r.status, body: await r.json() };
  };
  const s = await loginOk();
  assert.equal((await get({ Authorization: `Bearer ${s.access_token}` })).status, 200, 'vé tốt thì vào được');

  const missing = await get({});
  assert.equal(missing.status, 401);
  assert.equal(missing.body.error.code, 'UNAUTHENTICATED');

  const expired = signAccessToken(s.user.id, 'customer', 900, process.env.AUTH_SECRET, Date.now() - 16 * 60 * 1000);
  assert.equal((await get({ Authorization: `Bearer ${expired}` })).status, 401, 'vé ngắn quá 15 phút');
  const justInTime = signAccessToken(s.user.id, 'customer', 900, process.env.AUTH_SECRET, Date.now() - 14 * 60 * 1000);
  assert.equal((await get({ Authorization: `Bearer ${justInTime}` })).status, 200, 'chưa tới 15 phút thì còn dùng được');

  assert.equal((await get({ Authorization: 'Bearer abc.def.ghi' })).status, 401);
  assert.equal((await get({ Authorization: `Bearer ${signAccessToken(s.user.id, 'customer', 900, 'x'.repeat(40))}` })).status, 401, 'ký bằng khóa khác');
  assert.equal((await get({ Authorization: s.access_token })).status, 401, 'thiếu chữ Bearer');
  assert.equal((await get({ 'X-User-Id': String(s.user.id) })).status, 401, 'cách tạm cũ không còn');
});
