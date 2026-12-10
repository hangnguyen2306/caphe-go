// Đọc cấu hình từ biến môi trường (.env khi chạy npm run dev). Không ghi bí mật vào mã.

const port = Number(process.env.PORT) || 3000;
// 0.0.0.0: máy ảo và điện thoại cùng mạng gọi vào được. Chỉ muốn nghe trên máy này: HOST=127.0.0.1.
const host = process.env.HOST || '0.0.0.0';
const databaseUrl = process.env.DATABASE_URL;
// Khóa ký thẻ đăng nhập và băm mã 6 số. Phải dài, ngẫu nhiên, giữ bí mật.
const authSecret = process.env.AUTH_SECRET;
const isProduction = process.env.NODE_ENV === 'production';

export const config = { port, host, databaseUrl, authSecret, isProduction };
