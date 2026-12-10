// Kiểm thẻ đăng nhập và băm mã, không cần cơ sở dữ liệu. Chạy: node --test tests/auth.test.js (trong api/).
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { hashOtp, hashRefreshToken, newOtpCode, newRefreshToken, sameHash, signAccessToken, verifyAccessToken } from '../src/logic/tokens.js';

const secret = 'a'.repeat(40);
const now = Date.parse('2026-12-10T10:00:00Z');

test('thẻ đúng, còn hạn thì đọc được', () => {
  const p = verifyAccessToken(signAccessToken(3, 'customer', 1800, secret, now), secret, now + 1000);
  assert.equal(p.sub, 3);
  assert.equal(p.role, 'customer');
});
test('thẻ hết hạn bị từ chối', () => {
  assert.equal(verifyAccessToken(signAccessToken(3, 'customer', 1800, secret, now), secret, now + 1801 * 1000), null);
});
test('thẻ ký bằng khóa khác bị từ chối', () => {
  assert.equal(verifyAccessToken(signAccessToken(3, 'customer', 1800, 'b'.repeat(40), now), secret, now), null);
});
test('sửa nội dung thẻ (đổi thành chủ quán) làm chữ ký sai', () => {
  const [h, , s] = signAccessToken(3, 'customer', 1800, secret, now).split('.');
  const forged = Buffer.from(JSON.stringify({ sub: 1, role: 'owner', iat: 0, exp: 9999999999 })).toString('base64url');
  assert.equal(verifyAccessToken(`${h}.${forged}.${s}`, secret, now), null);
});
test('thẻ alg=none và rác bị từ chối', () => {
  const none = Buffer.from(JSON.stringify({ alg: 'none', typ: 'JWT' })).toString('base64url');
  const body = Buffer.from(JSON.stringify({ sub: 1, exp: 9999999999 })).toString('base64url');
  assert.equal(verifyAccessToken(`${none}.${body}.`, secret, now), null);
  for (const junk of ['', 'abc', 'a.b', 'a.b.c.d', undefined, null, 5]) assert.equal(verifyAccessToken(junk, secret, now), null);
});
test('mã 6 số luôn đủ 6 chữ số; băm phụ thuộc email, mã và khóa', () => {
  for (let i = 0; i < 200; i += 1) assert.match(newOtpCode(), /^\d{6}$/);
  assert.ok(sameHash(hashOtp('a@x.com', '123456', secret), hashOtp('a@x.com', '123456', secret)));
  assert.ok(!sameHash(hashOtp('a@x.com', '123456', secret), hashOtp('a@x.com', '123457', secret)));
  assert.ok(!sameHash(hashOtp('a@x.com', '123456', secret), hashOtp('b@x.com', '123456', secret)));
  assert.ok(!sameHash(hashOtp('a@x.com', '123456', secret), hashOtp('a@x.com', '123456', 'c'.repeat(40))));
});
test('thẻ làm mới ngẫu nhiên, băm cố định', () => {
  const a = newRefreshToken();
  assert.notEqual(a, newRefreshToken());
  assert.equal(hashRefreshToken(a), hashRefreshToken(a));
  assert.notEqual(hashRefreshToken(a), a);
});
