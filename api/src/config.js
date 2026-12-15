// Đọc cấu hình từ biến môi trường (.env khi chạy npm run dev). Không ghi bí mật vào mã.

const port = Number(process.env.PORT) || 3000;
// 0.0.0.0: máy ảo và điện thoại cùng mạng gọi vào được. Chỉ muốn nghe trên máy này: HOST=127.0.0.1.
const host = process.env.HOST || '0.0.0.0';
const databaseUrl = process.env.DATABASE_URL;
// Khóa ký thẻ đăng nhập và băm mã 6 số. Phải dài, ngẫu nhiên, giữ bí mật.
const authSecret = process.env.AUTH_SECRET;
const isProduction = process.env.NODE_ENV === 'production';
// Thông tin gửi email (SMTP). Đọc từ biến môi trường, không ghi vào mã. Thiếu SMTP_HOST thì chưa gửi được email.
const smtp = {
  host: process.env.SMTP_HOST || null,
  port: Number(process.env.SMTP_PORT) || 587,
  secure: process.env.SMTP_SECURE === 'true', // true: mã hóa ngay từ đầu (thường cổng 465); false: nâng cấp bằng STARTTLS (cổng 587)
  user: process.env.SMTP_USER || null,
  pass: process.env.SMTP_PASS || null,
  from: process.env.MAIL_FROM || null,
};

export const config = { port, host, databaseUrl, authSecret, isProduction, smtp };
