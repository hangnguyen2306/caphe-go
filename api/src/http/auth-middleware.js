// Nhận và kiểm: xác định người gọi bằng thẻ đăng nhập (header Authorization: Bearer <thẻ>).
import { config } from '../config.js';
import { findUserById } from '../data/auth.js';
import { verifyAccessToken } from '../logic/tokens.js';
import { ApiError } from './errors.js';

const unauthenticated = () => new ApiError(401, 'UNAUTHENTICATED', 'Bạn cần đăng nhập lại.');

// Thẻ phải đúng chữ ký, còn hạn, và tài khoản còn tồn tại. Vai trò lấy từ cơ sở dữ liệu,
// không tin vai trò ghi trong thẻ, nên đổi vai trò hay xóa tài khoản có hiệu lực ngay.
export async function authenticate(req, res, next) {
  const match = /^Bearer (\S+)$/.exec(req.get('Authorization') ?? '');
  const payload = match ? verifyAccessToken(match[1], config.authSecret) : null;
  if (!payload) throw unauthenticated();
  const user = await findUserById(payload.sub);
  if (!user) throw unauthenticated();
  req.user = user;
  next();
}

// Chỉ cho các vai trò được liệt kê đi tiếp. Dùng sau authenticate.
export const requireRole = (...roles) => (req, res, next) => {
  if (!roles.includes(req.user.role)) {
    throw new ApiError(403, 'FORBIDDEN', 'Bạn không có quyền làm việc này.');
  }
  next();
};
