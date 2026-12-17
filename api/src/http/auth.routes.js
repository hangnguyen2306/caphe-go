// Nhận và kiểm: việc 1–4 trong docs/api.md. Bốn việc này không cần đăng nhập sẵn.
import { Router } from 'express';
import { login, logout, OTP_SENT_MESSAGE, refreshSession, requestOtp, tooManyRequests } from '../logic/auth.js';
import { RuleError } from '../logic/rule-error.js';
import { validationFailed } from './errors.js';

// Cùng dạng với luật của cơ sở dữ liệu (users_email_format); email luôn chữ thường.
const EMAIL = /^[^@\s]+@[^@\s]+\.[^@\s]+$/;

// Trả email đã chuẩn hóa, hoặc null nếu sai dạng.
function normalizeEmail(body) {
  const raw = typeof body?.email === 'string' ? body.email.trim().toLowerCase() : '';
  return raw.length <= 254 && EMAIL.test(raw) ? raw : null;
}

function parseEmail(body) {
  const email = normalizeEmail(body);
  if (!email) {
    throw new RuleError('INVALID_EMAIL', 'Email chưa đúng dạng, bạn kiểm tra lại nhé.', {
      fields: { email: 'Email chưa đúng dạng.' },
    });
  }
  return email;
}

function parseRefreshToken(body) {
  const token = body?.refresh_token;
  if (typeof token !== 'string' || token.length === 0 || token.length > 200) {
    throw validationFailed({ refresh_token: 'Thiếu vé dài (refresh_token).' });
  }
  return token;
}

export function createAuthRouter({ otpIpLimiter, sendEmail }) {
  const router = Router();

  // Việc 1: xin mã. Luôn trả CÙNG một câu, dù email sai dạng, đã có tài khoản hay chưa, để không ai dò được email nào có tài khoản.
  // Chỉ có hai trường hợp khác: bị giới hạn số lần (429, áp dụng như nhau cho mọi email), hoặc lỗi máy chủ.
  router.post('/auth/otp', async (req, res) => {
    // Giới hạn theo IP tính MỌI lần xin, kể cả email sai dạng. req.ip là địa chỉ của kết nối (không tin header tự khai).
    const hit = otpIpLimiter.hit(req.ip);
    if (!hit.ok) throw tooManyRequests(hit.retryAfterSeconds);

    const email = normalizeEmail(req.body);
    if (email) await requestOtp(email, sendEmail); // giới hạn theo email nằm trong requestOtp
    res.json({ data: { message: OTP_SENT_MESSAGE } });
  });

  router.post('/auth/login', async (req, res) => {
    const email = parseEmail(req.body);
    const code = req.body?.code;
    if (typeof code !== 'string' || !/^\d{6}$/.test(code)) {
      throw validationFailed({ code: 'Mã gồm đúng 6 chữ số.' });
    }
    res.json({ data: await login(email, code) });
  });

  router.post('/auth/refresh', async (req, res) => {
    res.json({ data: await refreshSession(parseRefreshToken(req.body)) });
  });

  router.post('/auth/logout', async (req, res) => {
    await logout(parseRefreshToken(req.body));
    res.json({ data: {} });
  });

  return router;
}
