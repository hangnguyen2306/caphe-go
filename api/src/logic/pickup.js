// Tính toán: kiểm giờ lấy hàng. Giờ Việt Nam là UTC+7, không có giờ mùa hè.
import { RuleError } from './rule-error.js';

const VN_OFFSET_MS = 7 * 60 * 60 * 1000;
const DAY_MS = 24 * 60 * 60 * 1000;

function toMs(hhmm) {
  const [h, m] = hhmm.split(':').map(Number);
  return (h * 60 + m) * 60 * 1000;
}

// Khoảng thời gian của HÔM NAY theo giờ Việt Nam: { start, end } (start tính, end không tính).
export function vietnamDayRange(now) {
  const startVn = Math.floor((now.getTime() + VN_OFFSET_MS) / DAY_MS) * DAY_MS;
  return { start: new Date(startVn - VN_OFFSET_MS), end: new Date(startVn - VN_OFFSET_MS + DAY_MS) };
}

// Trả về nếu hợp lệ, ném RuleError nếu không.
// Luật: lấy trong HÔM NAY (giờ Việt Nam), trong giờ mở cửa, và sau giờ đặt ít nhất 10 phút.
// Đúng 21:00:00 vẫn tính là trong giờ (chủ quán chưa trả lời, xem use-case "cần hỏi chủ quán" số 5).
export function checkPickup(pickupAt, now, rules) {
  const pickupVn = pickupAt.getTime() + VN_OFFSET_MS;
  const nowVn = now.getTime() + VN_OFFSET_MS;
  const sameDay = Math.floor(pickupVn / DAY_MS) === Math.floor(nowVn / DAY_MS);
  const timeOfDay = pickupVn % DAY_MS;

  if (!sameDay || timeOfDay < toMs(rules.open_time) || timeOfDay > toMs(rules.close_time)) {
    throw new RuleError(
      'PICKUP_OUTSIDE_HOURS',
      `Chỉ nhận lấy hàng trong hôm nay, từ ${rules.open_time.replace(/^0/, '')} đến ${rules.close_time.replace(/^0/, '')}.`,
    );
  }
  if (pickupAt.getTime() - now.getTime() < rules.min_pickup_lead_minutes * 60 * 1000) {
    throw new RuleError(
      'PICKUP_TOO_SOON',
      `Giờ lấy phải sau bây giờ ít nhất ${rules.min_pickup_lead_minutes} phút.`,
    );
  }
}
