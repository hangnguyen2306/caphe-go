// Tính toán: phát tin "đơn đổi trạng thái" tới đúng chủ đơn (kênh báo tin trực tiếp, docs/api.md).
// Giữ trong bộ nhớ của MỘT tiến trình server: chạy nhiều tiến trình thì phải thay bằng
// kênh dùng chung (ví dụ LISTEN/NOTIFY của PostgreSQL).

const listenersByUser = new Map(); // user_id -> Set<hàm nhận tin>

// Tin gửi xuống cho app: chỉ mã đơn, số đơn, trạng thái. Không có tiền hay thông tin khác.
export function toStatusMessage(order, event) {
  return {
    type: 'order_status',
    event, // 'changed': vừa đổi; 'current': trạng thái hiện tại (lúc mới nối hoặc nối lại)
    data: {
      order_id: order.id,
      order_code: order.order_code,
      status: order.status,
      cancel_reason: order.cancel_reason ?? null,
    },
  };
}

// Nghe tin của MỘT người. Trả hàm để thôi nghe.
export function listenToUser(userId, onMessage) {
  let set = listenersByUser.get(userId);
  if (!set) listenersByUser.set(userId, (set = new Set()));
  set.add(onMessage);
  return () => {
    set.delete(onMessage);
    if (set.size === 0) listenersByUser.delete(userId);
  };
}

// Gọi SAU KHI giao dịch đổi trạng thái đã ghi xong. Chỉ chủ đơn (order.user_id) nhận.
export function publishOrderChanged(order) {
  if (!order?.user_id) return;
  const set = listenersByUser.get(order.user_id);
  if (!set) return;
  const message = toStatusMessage(order, 'changed');
  for (const onMessage of set) {
    try {
      onMessage(message);
    } catch (error) {
      console.error('Gửi tin đơn đổi trạng thái lỗi:', error);
    }
  }
}

// Số người đang nghe (cho bài kiểm tra).
export const listeningUserCount = () => listenersByUser.size;
