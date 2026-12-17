import { fileURLToPath } from 'node:url';
import express from 'express';
import swaggerUi from 'swagger-ui-express';
import { createAuthRouter } from './http/auth.routes.js';
import { ApiError, errorBody, fromRuleError, isRuleError } from './http/errors.js';
import { menuRouter } from './http/menu.routes.js';
import { createOrdersRouter } from './http/orders.routes.js';
import { createRateLimiter } from './logic/rate-limit.js';
import { authRules } from './logic/rules.js';

// File mô tả API nằm cạnh package.json; trang /docs để trình duyệt tự đọc file này.
const openapiFile = fileURLToPath(new URL('../openapi.yaml', import.meta.url));

// Các tham số chỉ để bài kiểm tra thay thế: otpIpLimiter (bộ giới hạn xin mã theo IP), sendEmail (cách gửi email),
// voucherLimiter (bộ giới hạn nhập sai mã giảm giá), transaction (cách chạy giao dịch khi hủy, nhận đơn).
// Kênh báo tin trực tiếp (WebSocket) gắn vào máy chủ HTTP sau khi listen: xem attachLiveChannel ở http/live.js.
export function createApp({
  otpIpLimiter = createRateLimiter({
    max: authRules.otp_request_max,
    windowSeconds: authRules.otp_request_window_seconds,
  }),
  sendEmail,
  voucherLimiter,
  transaction,
} = {}) {
  const app = express();
  app.use(express.json({ limit: '100kb' }));

  app.get('/api/v1/health', (req, res) => {
    res.json({ data: { status: 'ok' } });
  });
  // Trang tài liệu để xem và thử gọi từng việc. Không đổi việc nào của /api/v1.
  app.get('/openapi.yaml', (req, res) => res.type('application/yaml').sendFile(openapiFile));
  app.use('/docs', swaggerUi.serve, swaggerUi.setup(null, { swaggerOptions: { url: '/openapi.yaml' } }));

  app.use('/api/v1', createAuthRouter({ otpIpLimiter, sendEmail }));
  app.use('/api/v1', menuRouter);
  app.use('/api/v1', createOrdersRouter({ voucherLimiter, transaction }));

  // Địa chỉ không có thật.
  app.use((req, res) => {
    res.status(404).json(errorBody(new ApiError(404, 'NOT_FOUND', 'Không tìm thấy địa chỉ này.')));
  });

  // Mọi lỗi đi qua đây để ra đúng khuôn. Express 5 tự chuyển lỗi của hàm async vào đây.
  // eslint-disable-next-line no-unused-vars
  app.use((error, req, res, next) => {
    if (isRuleError(error)) error = fromRuleError(error);
    if (error instanceof ApiError) {
      res.set(error.headers);
      return res.status(error.status).json(errorBody(error));
    }
    if (error?.type === 'entity.parse.failed') {
      const bad = new ApiError(400, 'VALIDATION_FAILED', 'Dữ liệu gửi lên không đọc được (JSON sai).');
      return res.status(400).json(errorBody(bad));
    }
    if (error?.type === 'entity.too.large') {
      const big = new ApiError(413, 'VALIDATION_FAILED', 'Dữ liệu gửi lên quá lớn.');
      return res.status(413).json(errorBody(big));
    }
    // Lỗi lạ: ghi chi tiết ở máy chủ, không lộ chi tiết cho app.
    console.error(error);
    const server = new ApiError(500, 'SERVER_ERROR', 'Máy chủ đang gặp sự cố, thử lại sau.');
    res.status(500).json(errorBody(server));
  });

  return app;
}
