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

// Luật đăng nhập. Số liệu là ĐỀ XUẤT, chủ quán chưa trả lời (use-case, "Chỗ cần hỏi chủ quán" số 1).
export const authRules = {
  otp_ttl_seconds: 5 * 60,      // mã 6 số sống 5 phút
  otp_max_attempts: 5,          // sai 5 lần thì mã bị khóa
  otp_resend_seconds: 60,       // xin mã mới cách lần trước ít nhất 60 giây
  access_ttl_seconds: 30 * 60,  // thẻ đăng nhập sống 30 phút
  refresh_ttl_days: 30,         // thẻ làm mới sống 30 ngày
};
