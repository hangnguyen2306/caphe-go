// Tính toán: các bước đăng nhập (docs/api.md, việc 1–4, và mục "Đăng nhập" ở cuối).
import { config } from '../config.js';
import { inTransaction } from '../data/db.js';
import {
  addWrongAttempt, deleteStaleAuthRows, findOrCreateUser, findUserById, insertOtp, insertRefreshToken,
  lockEmailForOtp, lockLatestOtp, lockRefreshToken, markOtpUsed, recentOtpAges, revokeAllRefreshTokensOfUser,
  revokeRefreshToken,
} from '../data/auth.js';
import { sendOtpEmail } from '../data/mailer.js';
import { RuleError } from './rule-error.js';
import { authRules } from './rules.js';
import {
  hashOtp, hashRefreshToken, newOtpCode, newRefreshToken, sameHash, signAccessToken,
} from './tokens.js';

// Câu trả lời duy nhất cho việc xin mã, dù email đúng hay sai, đã có tài khoản hay chưa.
export const OTP_SENT_MESSAGE = 'Nếu email hợp lệ, mã đã được gửi.';

export const tooManyRequests = (retryAfterSeconds) =>
  new RuleError(
    'OTP_TOO_MANY',
    `Bạn xin mã quá nhiều lần. Hãy thử lại sau ${Math.ceil(retryAfterSeconds / 60)} phút.`,
    { retry_after_seconds: retryAfterSeconds },
  );

// Việc 1: xin mã. email đã được chuẩn hóa và đúng dạng. Mỗi email chỉ được xin 5 lần / 15 phút (đếm trong cơ sở dữ liệu).
// Mã chỉ lưu bản băm. Email được gửi ở nền: trả lời nhanh như nhau, và gửi hỏng cũng không làm lộ gì cho người gọi.
// sendEmail truyền vào để bài kiểm tra thay được; mặc định gửi qua SMTP.
export async function requestOtp(email, sendEmail = sendOtpEmail) {
  const code = await inTransaction(async (db) => {
    await lockEmailForOtp(email, db);
    const ages = await recentOtpAges(email, authRules.otp_request_window_seconds, db);
    if (ages.length >= authRules.otp_request_max) {
      // Lần xin tiếp theo được phép khi lần xin cũ nhất trong nhóm 5 lần gần nhất rời khỏi khoảng 15 phút.
      const oldestCounted = ages[ages.length - authRules.otp_request_max];
      throw tooManyRequests(Math.max(1, Math.ceil(authRules.otp_request_window_seconds - oldestCounted)));
    }
    const fresh = newOtpCode();
    await insertOtp(email, hashOtp(email, fresh, config.authSecret), authRules.otp_ttl_seconds, db);
    return fresh;
  });

  // Không chờ email gửi xong. Lỗi gửi chỉ ghi câu lỗi, tuyệt đối không ghi mã.
  sendEmail(email, code, authRules.otp_ttl_seconds / 60).catch((error) => {
    console.error('Không gửi được email mã đăng nhập:', error.message);
  });
  // Dọn dữ liệu cũ cho gọn; lỗi ở đây không được làm hỏng việc xin mã.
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

// Việc 2: đăng nhập bằng mã. Sai mã thì phải ghi số lần sai (và lưu lại dù báo lỗi),
// nên lỗi được ném SAU khi giao dịch xong. Sai đủ 5 lần thì mã bị hủy.
export async function login(email, code) {
  const outcome = await inTransaction(async (db) => {
    const otp = await lockLatestOtp(email, db);
    if (!otp || otp.used_at) return { fail: 'OTP_EXPIRED' };
    if (otp.attempts >= authRules.otp_max_attempts) return { fail: 'OTP_LOCKED' };
    if (otp.is_expired) return { fail: 'OTP_EXPIRED' };

    if (!sameHash(otp.code_hash, hashOtp(email, code, config.authSecret))) {
      await addWrongAttempt(otp.id, authRules.otp_max_attempts, db);
      return { fail: otp.attempts + 1 >= authRules.otp_max_attempts ? 'OTP_LOCKED' : 'OTP_WRONG' };
    }
    await markOtpUsed(otp.id, db);
    const user = await findOrCreateUser(email, db);
    return { session: await issueSession(user, db) };
  });

  if (outcome.session) return outcome.session;
  const messages = {
    OTP_EXPIRED: 'Mã đã hết hạn hoặc đã dùng rồi, bạn xin mã mới nhé.',
    OTP_LOCKED: 'Bạn nhập sai quá nhiều lần, mã đã bị hủy. Hãy xin mã mới.',
    OTP_WRONG: 'Mã chưa đúng, bạn kiểm tra lại nhé.',
  };
  throw new RuleError(outcome.fail, messages[outcome.fail]);
}

// Việc 3: đổi vé dài lấy cặp vé mới. Vé cũ bị thu hồi ngay, mỗi vé chỉ dùng một lần.
// Vé đã thu hồi mà bị dùng lại là dấu hiệu bị lộ vé: thu hồi MỌI phiên của người đó.
// Việc thu hồi phải được lưu dù báo lỗi, nên lỗi được ném SAU khi giao dịch xong.
export async function refreshSession(refreshToken) {
  const outcome = await inTransaction(async (db) => {
    const row = await lockRefreshToken(hashRefreshToken(refreshToken), db);
    if (!row) return null;
    if (row.revoked_at) {
      await revokeAllRefreshTokensOfUser(row.user_id, db);
      return { reused: row.user_id };
    }
    if (row.is_expired) return null;
    const user = await findUserById(row.user_id, db);
    if (!user) return null;
    await revokeRefreshToken(row.id, db);
    return { session: await issueSession(user, db) };
  });

  if (outcome?.session) return outcome.session;
  if (outcome?.reused) {
    // Chỉ ghi số người dùng, không ghi vé.
    console.warn(`Vé dài đã thu hồi bị dùng lại: đã thu hồi mọi phiên của người dùng ${outcome.reused}.`);
  }
  throw new RuleError('REFRESH_INVALID', 'Phiên đăng nhập đã hết hạn, bạn đăng nhập lại nhé.');
}

// Việc 4: đăng xuất. Vé lạ hay đã thu hồi cũng báo thành công, bấm hai lần không lỗi
// (và không bị coi là "dùng lại vé", không thu hồi phiên khác).
export async function logout(refreshToken) {
  await inTransaction(async (db) => {
    const row = await lockRefreshToken(hashRefreshToken(refreshToken), db);
    if (row) await revokeRefreshToken(row.id, db);
  });
}
