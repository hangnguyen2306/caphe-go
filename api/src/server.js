import { createApp } from './app.js';
import { config } from './config.js';

if (!config.databaseUrl) {
  console.error('Thiếu DATABASE_URL (xem api/.env.example).');
  process.exit(1);
}
if (!config.authSecret || config.authSecret.length < 32) {
  console.error('Thiếu AUTH_SECRET hoặc ngắn hơn 32 ký tự (xem api/.env.example).');
  process.exit(1);
}

// Nghe ở HOST (mặc định 0.0.0.0) để máy ảo và điện thoại cùng mạng gọi vào được.
createApp().listen(config.port, config.host, (error) => {
  if (error) throw error;
  console.log(`Server: http://localhost:${config.port}/api/v1/health`);
});
