// Tính toán: thẻ đăng nhập (access token, dạng JWT ký HMAC-SHA256), băm mã 6 số và thẻ làm mới.
// Chỉ dùng thư viện có sẵn của Node, không thêm gói.
import { createHash, createHmac, randomBytes, randomInt, timingSafeEqual } from 'node:crypto';

const HEADER = Buffer.from(JSON.stringify({ alg: 'HS256', typ: 'JWT' })).toString('base64url');

const sign = (data, secret) => createHmac('sha256', secret).update(data).digest('base64url');

export function signAccessToken(userId, role, ttlSeconds, secret, nowMs = Date.now()) {
  const iat = Math.floor(nowMs / 1000);
  // jti: mã ngẫu nhiên riêng của từng vé, để hai vé cấp trong cùng một giây vẫn khác nhau.
  const jti = randomBytes(8).toString('hex');
  const payload = Buffer.from(JSON.stringify({ sub: userId, role, iat, exp: iat + ttlSeconds, jti })).toString('base64url');
  return `${HEADER}.${payload}.${sign(`${HEADER}.${payload}`, secret)}`;
}

// Trả { sub, role, iat, exp } nếu thẻ đúng chữ ký và còn hạn; ngược lại null. Không bao giờ ném lỗi.
export function verifyAccessToken(token, secret, nowMs = Date.now()) {
  if (typeof token !== 'string') return null;
  const parts = token.split('.');
  if (parts.length !== 3 || parts[0] !== HEADER) return null; // chỉ nhận đúng một thuật toán
  const expected = Buffer.from(sign(`${parts[0]}.${parts[1]}`, secret));
  const given = Buffer.from(parts[2]);
  if (expected.length !== given.length || !timingSafeEqual(expected, given)) return null;
  try {
    const payload = JSON.parse(Buffer.from(parts[1], 'base64url').toString());
    if (!Number.isInteger(payload.sub) || typeof payload.exp !== 'number' || payload.exp * 1000 <= nowMs) return null;
    return payload;
  } catch {
    return null;
  }
}

export const newOtpCode = () => String(randomInt(0, 1_000_000)).padStart(6, '0');

// Mã 6 số chỉ có 1 triệu khả năng, nên băm có khóa bí mật: ai lấy được cơ sở dữ liệu cũng không dò ngược được.
export const hashOtp = (email, code, secret) => createHmac('sha256', secret).update(`${email}:${code}`).digest('hex');

export function sameHash(a, b) {
  const x = Buffer.from(a);
  const y = Buffer.from(b);
  return x.length === y.length && timingSafeEqual(x, y);
}

export const newRefreshToken = () => randomBytes(32).toString('base64url');
export const hashRefreshToken = (token) => createHash('sha256').update(token).digest('hex');
