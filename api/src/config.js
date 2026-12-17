// Đọc cấu hình từ biến môi trường (.env khi chạy npm run dev, env_file khi chạy Docker).
// Không ghi bí mật vào mã. Danh sách đủ các biến và ý nghĩa: api/.env.example.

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

export const MIN_AUTH_SECRET_LENGTH = 32;

// Kiểm cấu hình lúc khởi động (server.js gọi). Trả MỌI lỗi một lượt, mỗi lỗi một câu tiếng Việt.
// Câu lỗi chỉ nêu TÊN biến, không bao giờ chứa giá trị (để bí mật không lọt ra nhật ký).
export function findConfigProblems(env = process.env) {
  const problems = [];
  const has = (name) => typeof env[name] === 'string' && env[name].trim() !== '';
  const isPort = (value) => /^\d{1,5}$/.test(value) && Number(value) >= 1 && Number(value) <= 65535;

  // Luôn bắt buộc.
  if (!has('DATABASE_URL')) {
    problems.push('Thiếu DATABASE_URL: địa chỉ nối PostgreSQL bằng tài khoản app_api.');
  } else if (!/^postgres(ql)?:\/\//.test(env.DATABASE_URL)) {
    problems.push('DATABASE_URL phải bắt đầu bằng postgres:// hoặc postgresql://.');
  } else {
    const url = URL.parse(env.DATABASE_URL);
    if (!url) {
      problems.push('DATABASE_URL không phải địa chỉ hợp lệ (ký tự đặc biệt trong mật khẩu phải viết dạng %XX).');
    } else if (!url.hostname || url.pathname.length < 2) {
      problems.push('DATABASE_URL thiếu tên máy hoặc tên database (dạng postgres://app_api:<mật khẩu>@<máy>:5432/<database>).');
    }
  }
  if (!has('AUTH_SECRET')) {
    problems.push(`Thiếu AUTH_SECRET: khóa ký vé đăng nhập, ít nhất ${MIN_AUTH_SECRET_LENGTH} ký tự ngẫu nhiên.`);
  } else if (env.AUTH_SECRET.length < MIN_AUTH_SECRET_LENGTH) {
    problems.push(`AUTH_SECRET ngắn hơn ${MIN_AUTH_SECRET_LENGTH} ký tự.`);
  }

  // Bắt buộc khi chạy thật: không gửi được email thì khách không đăng nhập được.
  const production = env.NODE_ENV === 'production';
  if (production && !has('SMTP_HOST')) {
    problems.push('Thiếu SMTP_HOST: khi chạy thật (NODE_ENV=production) phải gửi được email mã đăng nhập.');
  }
  if ((production || has('SMTP_HOST')) && !has('MAIL_FROM')) {
    problems.push('Thiếu MAIL_FROM: địa chỉ người gửi email mã đăng nhập.');
  }

  // Không bắt buộc, nhưng có thì phải đúng dạng.
  if (has('PORT') && !isPort(env.PORT)) problems.push('PORT phải là số từ 1 đến 65535.');
  if (has('SMTP_PORT') && !isPort(env.SMTP_PORT)) problems.push('SMTP_PORT phải là số từ 1 đến 65535.');
  if (has('SMTP_SECURE') && !['true', 'false'].includes(env.SMTP_SECURE)) {
    problems.push('SMTP_SECURE chỉ nhận true, false hoặc để trống.');
  }
  return problems;
}
