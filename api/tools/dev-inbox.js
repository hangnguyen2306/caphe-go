// "Hộp thư thử" cho lúc phát triển: nhận email do máy chủ gửi và in ra CỬA SỔ NÀY, không gửi đi đâu.
// Mã 6 số chỉ hiện ở đây, không hiện trong nhật ký của máy chủ.
// Chạy (trong api/):  node tools/dev-inbox.js
// Rồi đặt trong api/.env:  SMTP_HOST=127.0.0.1  SMTP_PORT=2525  MAIL_FROM=caphego@example.com
import { startFakeSmtp } from './fake-smtp.js';

const port = Number(process.env.DEV_INBOX_PORT) || 2525;
const { port: listening } = await startFakeSmtp({
  port,
  onMail: (mail) => {
    console.log('\n──────── Email mới ────────');
    console.log(`Đến:     ${mail.to}`);
    console.log(`Tiêu đề: ${mail.subject}`);
    console.log(mail.text.trimEnd());
    console.log('───────────────────────────');
  },
});
console.log(`Hộp thư thử đang chờ email ở 127.0.0.1:${listening}. Đóng cửa sổ này hoặc bấm Ctrl+C để tắt.`);
