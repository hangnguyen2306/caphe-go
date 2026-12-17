// Tính toán: các luật của quán, giữ ở một chỗ. App lấy từ GET /menu, không ghi cứng.
// Giờ mở cửa 6:30–21:00 (giờ Việt Nam), giờ lấy sau giờ đặt ít nhất 10 phút,
// hạn trả VietQR 15 phút, số lượng mỗi món 1–20.

export const rules = {
  open_time: '06:30',
  close_time: '21:00',
  timezone: 'Asia/Ho_Chi_Minh',
  min_pickup_lead_minutes: 10,
  payment_timeout_minutes: 15,
  min_quantity: 1,
  max_quantity: 20,
};

// Chia trang cho danh sách đơn của khách (docs/api.md, mục "Phân trang"). Thực đơn chỉ ~20 món nên không chia trang.
export const pagination = {
  default_limit: 20,
  max_limit: 100,
  max_page: 1_000_000, // chặn số trang vô lý, để vị trí bắt đầu không tràn số
};

// Luật đăng nhập. Số liệu là ĐỀ XUẤT, chủ quán chưa trả lời (use-case, "Chỗ cần hỏi chủ quán" số 1).
export const authRules = {
  otp_ttl_seconds: 5 * 60,      // mã 6 số sống 5 phút
  otp_max_attempts: 5,          // sai 5 lần thì mã bị hủy
  otp_request_max: 5,           // mỗi email và mỗi IP chỉ được xin mã 5 lần
  otp_request_window_seconds: 15 * 60, // trong 15 phút
  access_ttl_seconds: 15 * 60,  // vé ngắn (access_token) sống 15 phút
  refresh_ttl_days: 30,         // vé dài (refresh_token) sống 30 ngày
};

// Giới hạn thử mã giảm giá khi xem trước tiền (docs/api.md, mục "Xem trước tiền").
// Số liệu là ĐỀ XUẤT, chủ quán chưa trả lời. Chỉ đếm lần nhập SAI mã, tính theo từng khách.
export const voucherRules = {
  max_failures: 10,
  window_seconds: 15 * 60,
};
