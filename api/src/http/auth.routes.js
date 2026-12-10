// Nhận và kiểm: việc 1–4 trong docs/api.md. Bốn việc này không cần đăng nhập sẵn.
import { Router } from 'express';
import { login, logout, refreshSession, requestOtp } from '../logic/auth.js';
import { RuleError } from '../logic/rule-error.js';
import { validationFailed } from './errors.js';

export const authRouter = Router();

// Cùng dạng với luật của cơ sở dữ liệu (users_email_format); email luôn chữ thường.
const EMAIL = /^[^@\s]+@[^@\s]+\.[^@\s]+$/;

function parseEmail(body) {
  const raw = typeof body?.email === 'string' ? body.email.trim().toLowerCase() : '';
  if (raw.length > 254 || !EMAIL.test(raw)) {
    throw new RuleError('INVALID_EMAIL', 'Email chưa đúng dạng, bạn kiểm tra lại nhé.', {
      fields: { email: 'Email chưa đúng dạng.' },
    });
  }
  return raw;
}

function parseRefreshToken(body) {
  const token = body?.refresh_token;
  if (typeof token !== 'string' || token.length === 0 || token.length > 200) {
    throw validationFailed({ refresh_token: 'Thiếu thẻ làm mới.' });
  }
  return token;
}

authRouter.post('/auth/otp', async (req, res) => {
  await requestOtp(parseEmail(req.body));
  res.json({ data: { sent: true } });
});

authRouter.post('/auth/login', async (req, res) => {
  const email = parseEmail(req.body);
  const code = req.body?.code;
  if (typeof code !== 'string' || !/^\d{6}$/.test(code)) {
    throw validationFailed({ code: 'Mã gồm đúng 6 chữ số.' });
  }
  res.json({ data: await login(email, code) });
});

authRouter.post('/auth/refresh', async (req, res) => {
  res.json({ data: await refreshSession(parseRefreshToken(req.body)) });
});

authRouter.post('/auth/logout', async (req, res) => {
  await logout(parseRefreshToken(req.body));
  res.json({ data: {} });
});
