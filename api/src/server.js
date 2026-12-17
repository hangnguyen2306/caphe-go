import { createApp } from './app.js';
import { config, findConfigProblems } from './config.js';
import { pool } from './data/db.js';
import { attachLiveChannel, LIVE_PATH } from './http/live.js';

// Kiểm cấu hình trước khi làm gì khác: sai hay thiếu thì báo HẾT một lượt rồi dừng.
const problems = findConfigProblems();
if (problems.length > 0) {
  console.error('Cấu hình server chưa đúng (xem api/.env.example):');
  for (const problem of problems) console.error(`  - ${problem}`);
  process.exit(1);
}

// Nghe ở HOST (mặc định 0.0.0.0) để máy ảo và điện thoại cùng mạng gọi vào được.
const server = createApp().listen(config.port, config.host, (error) => {
  if (error) throw error;
  console.log(`Server: http://localhost:${config.port}/api/v1/health`);
  console.log(`Kênh báo tin trực tiếp: ws://localhost:${config.port}${LIVE_PATH}`);
});
// Kênh báo tin trực tiếp (WebSocket) dùng chung cổng với HTTP.
const liveChannel = attachLiveChannel(server);

// Tắt gọn khi nhận tín hiệu dừng (docker stop gửi SIGTERM, Ctrl+C là SIGINT). Trong container,
// node là tiến trình số 1 nên không có cách xử lý mặc định: không bắt thì Docker chờ 10 giây rồi giết.
const SHUTDOWN_TIMEOUT_MS = 8000;
function shutdown(signal) {
  console.log(`Nhận ${signal}, đang tắt server...`);
  // Báo app đang nghe kênh: server tắt (1001), app sẽ tự nối lại khi server lên lại.
  for (const ws of liveChannel.clients) ws.close(1001, 'SERVER_SHUTDOWN');
  // Ngừng nhận kết nối mới; chờ các yêu cầu đang chạy xong rồi đóng kết nối cơ sở dữ liệu.
  server.close(async () => {
    await pool.end().catch(() => {});
    process.exit(0);
  });
  server.closeIdleConnections();
  // Quá lâu (yêu cầu treo, kênh không chịu đóng) thì thoát luôn.
  setTimeout(() => process.exit(1), SHUTDOWN_TIMEOUT_MS).unref();
}
process.once('SIGTERM', () => shutdown('SIGTERM'));
process.once('SIGINT', () => shutdown('SIGINT'));
