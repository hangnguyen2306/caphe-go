// Đọc ghi dữ liệu: người dùng, mã 6 số (otp_codes), thẻ làm mới (refresh_tokens).
// Giờ hết hạn và "đã bao lâu" do cơ sở dữ liệu tính bằng now(), để một đồng hồ duy nhất quyết định.
import { pool } from './db.js';

export async function findUserById(id, db = pool) {
  const { rows } = await db.query('SELECT id, email, role FROM users WHERE id = $1', [id]);
  return rows[0] ?? null;
}

// Email mới thì tạo tài khoản khách (đề xuất trong use-case 1); email đã có thì trả tài khoản cũ.
export async function findOrCreateUser(email, db) {
  const { rows } = await db.query(
    `INSERT INTO users (email) VALUES ($1)
     ON CONFLICT (email) DO UPDATE SET email = EXCLUDED.email
     RETURNING id, email, role`,
    [email],
  );
  return rows[0];
}

const LATEST_OTP = `SELECT id, code_hash, attempts, used_at, (expires_at <= now()) AS is_expired,
                           extract(epoch FROM (now() - created_at))::float8 AS age_seconds
                      FROM otp_codes WHERE email = $1 ORDER BY created_at DESC, id DESC LIMIT 1`;

// Xếp hàng các yêu cầu xin mã của CÙNG một email (khóa tự nhả khi giao dịch xong): đếm rồi mới thêm,
// hai yêu cầu cùng lúc không cùng lọt qua giới hạn. Email khác nhau không chờ nhau.
export async function lockEmailForOtp(email, db) {
  await db.query('SELECT pg_advisory_xact_lock(hashtext($1))', [email]);
}

// Tuổi (giây) của các mã đã xin trong khoảng gần đây, cũ nhất trước. Dùng để đếm giới hạn số lần xin.
export async function recentOtpAges(email, windowSeconds, db) {
  const { rows } = await db.query(
    `SELECT extract(epoch FROM (now() - created_at))::float8 AS age_seconds
       FROM otp_codes
      WHERE email = $1 AND created_at > now() - make_interval(secs => $2::int)
      ORDER BY created_at ASC`,
    [email, windowSeconds],
  );
  return rows.map((r) => r.age_seconds);
}

// Khóa dòng mã mới nhất: nhiều yêu cầu đoán mã cùng lúc phải xếp hàng, không qua mặt được giới hạn số lần sai.
export async function lockLatestOtp(email, db) {
  const { rows } = await db.query(`${LATEST_OTP.replace(' LIMIT 1', '')} LIMIT 1 FOR UPDATE`, [email]);
  return rows[0] ?? null;
}

export async function insertOtp(email, codeHash, ttlSeconds, db) {
  await db.query(
    `INSERT INTO otp_codes (email, code_hash, expires_at)
     VALUES ($1, $2, now() + make_interval(secs => $3::int))`,
    [email, codeHash, ttlSeconds],
  );
}

// Ghi thêm một lần sai. Đủ maxAttempts lần thì HỦY mã: cho hết hạn ngay, dù nhập đúng sau đó cũng không dùng được.
export async function addWrongAttempt(otpId, maxAttempts, db) {
  await db.query(
    `UPDATE otp_codes
        SET attempts = attempts + 1,
            expires_at = CASE WHEN attempts + 1 >= $2 THEN least(expires_at, now()) ELSE expires_at END
      WHERE id = $1`,
    [otpId, maxAttempts],
  );
}

export async function markOtpUsed(otpId, db) {
  await db.query('UPDATE otp_codes SET used_at = now() WHERE id = $1', [otpId]);
}

export async function insertRefreshToken(userId, tokenHash, ttlDays, db) {
  await db.query(
    `INSERT INTO refresh_tokens (user_id, token_hash, expires_at)
     VALUES ($1, $2, now() + make_interval(days => $3::int))`,
    [userId, tokenHash, ttlDays],
  );
}

// Tìm thẻ làm mới theo bản băm và khóa dòng (hai yêu cầu cùng thẻ không cùng đổi được thẻ).
export async function lockRefreshToken(tokenHash, db) {
  const { rows } = await db.query(
    `SELECT id, user_id, revoked_at, (expires_at <= now()) AS is_expired
       FROM refresh_tokens WHERE token_hash = $1 FOR UPDATE`,
    [tokenHash],
  );
  return rows[0] ?? null;
}

// Thu hồi MỌI vé dài còn hiệu lực của một người (đăng xuất khỏi mọi máy).
export async function revokeAllRefreshTokensOfUser(userId, db) {
  await db.query('UPDATE refresh_tokens SET revoked_at = now() WHERE user_id = $1 AND revoked_at IS NULL', [userId]);
}

export async function revokeRefreshToken(id, db) {
  await db.query('UPDATE refresh_tokens SET revoked_at = now() WHERE id = $1 AND revoked_at IS NULL', [id]);
}

// Dọn mã và thẻ đã hết hạn từ hơn 1 ngày (app_api được phép xóa hai bảng này). Làm cho gọn, lỗi cũng bỏ qua.
export async function deleteStaleAuthRows(db = pool) {
  await db.query(`DELETE FROM otp_codes WHERE expires_at < now() - interval '1 day'`);
  await db.query(`DELETE FROM refresh_tokens WHERE expires_at < now() - interval '1 day'`);
}
