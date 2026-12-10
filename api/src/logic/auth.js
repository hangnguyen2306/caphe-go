// Tính toán: các bước đăng nhập (docs/api.md, việc 1–4).
import { config } from '../config.js';
import { inTransaction } from '../data/db.js';
import {
  addWrongAttempt, deleteStaleAuthRows, findLatestOtp, findOrCreateUser, findUserById, insertOtp,
  insertRefreshToken, lockLatestOtp, lockRefreshToken, markOtpUsed, revokeRefreshToken,
} from '../data/auth.js';
import { sendOtpEmail } from '../data/mailer.js';
import { RuleError } from './rule-error.js';
import { authRules } from './rules.js';
import {
  hashOtp, hashRefreshToken, newOtpCode, newRefreshToken, sameHash, signAccessToken,
} from './tokens.js';

// Việc 1: gửi mã 6 số. Luôn trả như nhau dù email đã có tài khoản hay chưa (không lộ ai có tài khoản).
export async function requestOtp(email) {
  const latest = await findLatestOtp(email);
  if (latest && latest.age_seconds < authRules.otp_resend_seconds) {
    throw new RuleError('OTP_TOO_MANY', `Bạn vừa xin mã, đợi ${authRules.otp_resend_seconds} giây rồi xin lại nhé.`);
  }
  const code = newOtpCode();
  await insertOtp(email, hashOtp(email, code, config.authSecret), authRules.otp_ttl_seconds);
  await sendOtpEmail(email, code);
  // Dọn dữ liệu cũ cho gọn; lỗi ở đây không được làm hỏng việc gửi mã.
  deleteStaleAuthRows().catch((error) => console.error('Không dọn được dữ liệu đăng nhập cũ:', error.message));
}

async function issueSession(user, db) {
  const refreshToken = newRefreshToken();
  await insertRefreshToken(user.id, hashRefreshToken(refreshToken), authRules.refresh_ttl_days, db);
  return {
    access_token: signAccessToken(user.id, user.role, authRules.access_ttl_seconds, config.authSecret),
    refresh_token: refreshToken,
    expires_in: authRules.access_ttl_seconds,
    user: { id: user.id, email: user.email, role: user.role },
  };
}

// Việc 2: đăng nhập bằng mã. Sai mã thì ghi số lần sai (và phải lưu lại dù báo lỗi), nên lỗi được ném SAU khi giao dịch xong.
export async function login(email, code) {
  const outcome = await inTransaction(async (db) => {
    const otp = await lockLatestOtp(email, db);
    if (!otp || otp.used_at || otp.is_expired) return { fail: 'OTP_EXPIRED' };
    if (otp.attempts >= authRules.otp_max_attempts) return { fail: 'OTP_LOCKED' };

    if (!sameHash(otp.code_hash, hashOtp(email, code, config.authSecret))) {
      await addWrongAttempt(otp.id, db);
      return { fail: otp.attempts + 1 >= authRules.otp_max_attempts ? 'OTP_LOCKED' : 'OTP_WRONG' };
    }
    await markOtpUsed(otp.id, db);
    const user = await findOrCreateUser(email, db);
    return { session: await issueSession(user, db) };
  });

  if (outcome.session) return outcome.session;
  const messages = {
    OTP_EXPIRED: 'Mã đã hết hạn hoặc đã dùng rồi, bạn xin mã mới nhé.',
    OTP_LOCKED: 'Bạn nhập sai quá nhiều lần, hãy xin mã mới.',
    OTP_WRONG: 'Mã chưa đúng, bạn kiểm tra lại nhé.',
  };
  throw new RuleError(outcome.fail, messages[outcome.fail]);
}

// Việc 3: đổi thẻ làm mới lấy thẻ mới. Thẻ cũ bị thu hồi ngay, mỗi thẻ chỉ dùng một lần.
export async function refreshSession(refreshToken) {
  const invalid = () => new RuleError('REFRESH_INVALID', 'Phiên đăng nhập đã hết hạn, bạn đăng nhập lại nhé.');
  const outcome = await inTransaction(async (db) => {
    const row = await lockRefreshToken(hashRefreshToken(refreshToken), db);
    if (!row || row.revoked_at || row.is_expired) return null;
    const user = await findUserById(row.user_id, db);
    if (!user) return null;
    await revokeRefreshToken(row.id, db);
    return issueSession(user, db);
  });
  if (!outcome) throw invalid();
  return outcome;
}

// Việc 4: đăng xuất. Thẻ lạ hay đã thu hồi cũng báo thành công, bấm hai lần không lỗi.
export async function logout(refreshToken) {
  await inTransaction(async (db) => {
    const row = await lockRefreshToken(hashRefreshToken(refreshToken), db);
    if (row) await revokeRefreshToken(row.id, db);
  });
}
