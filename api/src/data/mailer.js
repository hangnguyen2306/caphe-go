// Đọc ghi dữ liệu (cổng ra ngoài): gửi mã 6 số tới email của khách.
// CHƯA có dịch vụ gửi email. Khi phát triển, mã được in ra cửa sổ chạy server để người làm tự đọc.
// Chạy thật (NODE_ENV=production) mà chưa nối dịch vụ email thì báo lỗi, không bao giờ in mã.
import { config } from '../config.js';

export async function sendOtpEmail(email, code) {
  if (config.isProduction) {
    throw new Error('Chưa cấu hình dịch vụ gửi email, không gửi được mã đăng nhập.');
  }
  console.log(`[DEV] Mã đăng nhập của ${email}: ${code} (chưa gửi email thật)`);
}
