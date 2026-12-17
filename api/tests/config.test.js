// Kiểm cấu hình lúc khởi động (findConfigProblems): thiếu hay sai biến thì báo rõ, báo hết một lượt,
// và câu lỗi KHÔNG BAO GIỜ chứa giá trị của biến. Không cần cơ sở dữ liệu.
// Chạy: node --test tests/config.test.js (trong api/).
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { test } from 'node:test';
import { fileURLToPath } from 'node:url';
import { findConfigProblems } from '../src/config.js';

// Giá trị giả, chỉ dùng trong bài kiểm tra.
const OK = {
  DATABASE_URL: 'postgres://app_api:mat-khau-gia@127.0.0.1:5432/caphego',
  AUTH_SECRET: 'k'.repeat(40),
};

test('đủ biến bắt buộc: không có lỗi', () => {
  assert.deepEqual(findConfigProblems(OK), []);
});

test('thiếu cả hai biến bắt buộc: báo CẢ HAI một lượt, nêu đúng tên biến', () => {
  const problems = findConfigProblems({});
  assert.equal(problems.length, 2);
  assert.match(problems[0], /^Thiếu DATABASE_URL/);
  assert.match(problems[1], /^Thiếu AUTH_SECRET/);
});

test('chỉ có dấu cách cũng tính là thiếu', () => {
  assert.match(findConfigProblems({ ...OK, AUTH_SECRET: '   ' })[0], /^Thiếu AUTH_SECRET/);
});

test('sai dạng: DATABASE_URL không phải postgres://, AUTH_SECRET ngắn, PORT, SMTP_PORT, SMTP_SECURE sai', () => {
  const problems = findConfigProblems({
    DATABASE_URL: 'mysql://a@b/c',
    AUTH_SECRET: 'ngan',
    PORT: '70000',
    SMTP_PORT: 'abc',
    SMTP_SECURE: 'co',
  });
  assert.deepEqual(problems, [
    'DATABASE_URL phải bắt đầu bằng postgres:// hoặc postgresql://.',
    'AUTH_SECRET ngắn hơn 32 ký tự.',
    'PORT phải là số từ 1 đến 65535.',
    'SMTP_PORT phải là số từ 1 đến 65535.',
    'SMTP_SECURE chỉ nhận true, false hoặc để trống.',
  ]);
});

test('mật khẩu có ký tự đặc biệt chưa mã hóa (#, /, ?) làm hỏng địa chỉ: báo rõ cách sửa; mã hóa %XX thì được', () => {
  for (const kyTu of ['#', '/', '?']) {
    const problems = findConfigProblems({ ...OK, DATABASE_URL: `postgres://app_api:ab${kyTu}cd@127.0.0.1:5432/caphego` });
    assert.equal(problems.length, 1, `ký tự ${kyTu}`);
    assert.match(problems[0], /%XX/);
  }
  assert.deepEqual(findConfigProblems({ ...OK, DATABASE_URL: 'postgres://app_api:ab%23cd@127.0.0.1:5432/caphego' }), []);
});

test('DATABASE_URL thiếu tên database: báo rõ dạng đúng', () => {
  const problems = findConfigProblems({ ...OK, DATABASE_URL: 'postgres://app_api:abc@127.0.0.1:5432' });
  assert.equal(problems.length, 1);
  assert.match(problems[0], /^DATABASE_URL thiếu tên máy hoặc tên database/);
});

test('chạy thật (NODE_ENV=production): bắt buộc SMTP_HOST và MAIL_FROM', () => {
  assert.deepEqual(findConfigProblems({ ...OK, NODE_ENV: 'production' }), [
    'Thiếu SMTP_HOST: khi chạy thật (NODE_ENV=production) phải gửi được email mã đăng nhập.',
    'Thiếu MAIL_FROM: địa chỉ người gửi email mã đăng nhập.',
  ]);
  assert.deepEqual(
    findConfigProblems({ ...OK, NODE_ENV: 'production', SMTP_HOST: 'smtp.example.com', MAIL_FROM: 'a@example.com' }),
    [],
  );
});

test('lúc phát triển: thiếu SMTP_HOST vẫn chạy; có SMTP_HOST thì phải có MAIL_FROM', () => {
  assert.deepEqual(findConfigProblems(OK), []);
  assert.deepEqual(findConfigProblems({ ...OK, SMTP_HOST: '127.0.0.1' }), [
    'Thiếu MAIL_FROM: địa chỉ người gửi email mã đăng nhập.',
  ]);
});

test('câu lỗi không bao giờ chứa giá trị của biến (bí mật không lọt ra nhật ký)', () => {
  const secret = 'bi-mat-khong-duoc-lo';
  const problems = findConfigProblems({
    DATABASE_URL: `mysql://${secret}`,
    AUTH_SECRET: secret.slice(0, 10),
    PORT: secret,
    SMTP_PORT: secret,
    SMTP_SECURE: secret,
  });
  assert.equal(problems.length, 5);
  for (const p of problems) assert.ok(!p.includes(secret.slice(0, 10)), `lộ giá trị: ${p}`);
});

test('khởi động server.js thiếu biến: in danh sách lỗi rồi dừng với mã 1, không mở cổng', () => {
  const serverFile = fileURLToPath(new URL('../src/server.js', import.meta.url));
  // Môi trường sạch: chỉ giữ đường dẫn chương trình, bỏ mọi biến của server.
  const r = spawnSync(process.execPath, [serverFile], {
    env: { PATH: process.env.PATH, SystemRoot: process.env.SystemRoot },
    encoding: 'utf8',
    timeout: 15_000,
  });
  assert.equal(r.status, 1);
  assert.match(r.stderr, /Cấu hình server chưa đúng \(xem api\/\.env\.example\):/);
  assert.match(r.stderr, /- Thiếu DATABASE_URL/);
  assert.match(r.stderr, /- Thiếu AUTH_SECRET/);
  assert.doesNotMatch(r.stdout, /Server: http/);
});
