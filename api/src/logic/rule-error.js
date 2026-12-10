// Tính toán: lỗi do vi phạm luật của quán (hết món, ngoài giờ, voucher sai...).
// Phần tính toán không biết HTTP; phần nhận và kiểm đổi mã lỗi này thành mã trạng thái.

export class RuleError extends Error {
  constructor(code, message, extra = {}) {
    super(message);
    this.code = code;
    this.extra = extra;
  }
}
