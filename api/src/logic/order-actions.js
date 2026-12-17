// Tính toán: đổi trạng thái đơn (hủy, nhận). Mỗi việc là một giao dịch có khóa dòng đơn,
// nên hai bên bấm cùng lúc thì bên đến server trước thắng, bên kia nhận thông báo.
// Đổi xong (đã ghi) thì báo tin cho chủ đơn qua kênh báo tin trực tiếp.
// `transaction`: cách chạy giao dịch; chỉ bài kiểm tra mới thay (để chạy rồi hủy, không đổi dữ liệu thật).
import { inTransaction } from '../data/db.js';
import { findItemsOfOrder, lockOrderById, markOrderAccepted, markOrderCancelled, markOrderReady } from '../data/orders.js';
import { publishOrderChanged } from './order-events.js';
import { toOrderView } from './order-view.js';
import { RuleError } from './rule-error.js';

const notFound = () => new RuleError('ORDER_NOT_FOUND', 'Không tìm thấy đơn này.');

// Khách hủy đơn của mình. Hủy được khi quán chưa pha (Chờ thanh toán hoặc Chờ nhận).
// Hủy lại đơn đã hủy (do khách): vẫn thành công, trả đơn đó.
export async function cancelOrderOfCustomer(userId, orderId, { transaction = inTransaction } = {}) {
  const { view, changed } = await transaction(async (db) => {
    const order = await lockOrderById(orderId, db);
    if (!order || order.user_id !== userId) throw notFound(); // đơn người khác cũng báo "không tìm thấy"

    let result = order;
    let changed = null;
    if (order.status === 'cancelled') {
      if (order.cancel_reason === 'payment_timeout') {
        throw new RuleError('ORDER_CANCELLED_TIMEOUT', 'Đơn đã bị hủy vì quá 15 phút chưa chuyển khoản.');
      }
    } else if (order.status === 'awaiting_payment' || order.status === 'awaiting_accept') {
      result = changed = await markOrderCancelled(order.id, 'customer', db);
    } else {
      throw new RuleError('ORDER_ALREADY_PREPARING', 'Quán đã bắt đầu pha, không hủy được.');
    }
    return { view: toOrderView(result, await findItemsOfOrder(result.id, db)), changed };
  });
  if (changed) publishOrderChanged(changed); // hủy lại đơn đã hủy: không đổi gì, không báo
  return view;
}

// Nhân viên hoặc chủ quán nhận đơn: Chờ nhận -> Đang pha.
// Bấm lần hai (hoặc người khác đã nhận) đều báo "Đã có người nhận", đơn không bị nhận hai lần.
export async function acceptOrder(orderId, { transaction = inTransaction } = {}) {
  const { view, accepted } = await transaction(async (db) => {
    const order = await lockOrderById(orderId, db);
    if (!order) throw notFound();
    if (order.status === 'cancelled') throw new RuleError('ORDER_CANCELLED', 'Đơn đã bị hủy.');
    if (order.status === 'awaiting_payment') {
      throw new RuleError('ORDER_NOT_READY', 'Đơn chuyển khoản này chưa được thanh toán.');
    }
    if (order.status !== 'awaiting_accept') throw new RuleError('ORDER_ALREADY_ACCEPTED', 'Đã có người nhận đơn này.');

    const accepted = await markOrderAccepted(order.id, db);
    return { view: toOrderView(accepted, await findItemsOfOrder(accepted.id, db)), accepted };
  });
  publishOrderChanged(accepted);
  return view;
}

// Nhân viên hoặc chủ quán báo đơn xong: Đang pha -> Đã xong (việc 14b).
// Bấm lần hai (hoặc người khác đã báo) đều báo "đã báo xong rồi", đơn không đổi hai lần.
export async function markOrderDone(orderId, { transaction = inTransaction } = {}) {
  const { view, done } = await transaction(async (db) => {
    const order = await lockOrderById(orderId, db);
    if (!order) throw notFound();
    if (order.status === 'cancelled') throw new RuleError('ORDER_CANCELLED', 'Đơn đã bị hủy.');
    if (order.status === 'ready') throw new RuleError('ORDER_ALREADY_READY', 'Đơn này đã báo xong rồi.');
    if (order.status !== 'preparing') {
      throw new RuleError('ORDER_NOT_PREPARING', 'Đơn chưa được nhận nên chưa báo xong được.');
    }
    const done = await markOrderReady(order.id, db);
    return { view: toOrderView(done, await findItemsOfOrder(done.id, db)), done };
  });
  publishOrderChanged(done);
  return view;
}
