// Nhận và kiểm: khuôn lỗi theo docs/api.md.
// {"error": {"code": "MA_LOI", "message": "Câu tiếng Việt", "fields": {...}}}
import { RuleError } from '../logic/rule-error.js';

export class ApiError extends Error {
  constructor(status, code, message, extra = {}, headers = {}) {
    super(message);
    this.status = status;
    this.code = code;
    this.extra = extra; // ví dụ { fields: {...} } hoặc { products: [...] }
    this.headers = headers; // ví dụ { 'Retry-After': '120' }
  }
}

export const notFound = (code, message) => new ApiError(404, code, message);

export function validationFailed(fields, message = 'Dữ liệu gửi lên chưa đúng, bạn kiểm tra lại nhé.') {
  return new ApiError(400, 'VALIDATION_FAILED', message, { fields });
}

// Mã trạng thái HTTP của các lỗi do vi phạm luật quán. Mã nào chưa có ở đây thì là 400.
const STATUS_OF_RULE_ERROR = {
  OTP_TOO_MANY: 429,
  OTP_LOCKED: 429,
  REFRESH_INVALID: 401,
  ORDER_NOT_FOUND: 404,
  PRODUCT_NOT_FOUND: 404,
  ORDER_ALREADY_PREPARING: 409,
  ORDER_CANCELLED_TIMEOUT: 409,
  ORDER_CANCELLED: 409,
  ORDER_ALREADY_ACCEPTED: 409,
  ORDER_NOT_READY: 409,
  ORDER_ALREADY_READY: 409,
  ORDER_NOT_PREPARING: 409,
  PRODUCT_UNAVAILABLE: 409,
  REQUEST_ID_REUSED: 409,
  VOUCHER_INVALID: 409,
  VOUCHER_TOO_MANY: 429,
};

export function fromRuleError(error) {
  // Lỗi 429 kèm số giây phải chờ thì báo luôn ở header Retry-After.
  const headers = error.extra.retry_after_seconds ? { 'Retry-After': String(error.extra.retry_after_seconds) } : {};
  return new ApiError(STATUS_OF_RULE_ERROR[error.code] ?? 400, error.code, error.message, error.extra, headers);
}

export const isRuleError = (error) => error instanceof RuleError;

export function errorBody(error) {
  return { error: { code: error.code, message: error.message, ...error.extra } };
}
