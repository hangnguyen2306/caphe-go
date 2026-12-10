// Tính toán: đổi trạng thái đơn (hủy, nhận). Mỗi việc là một giao dịch có khóa dòng đơn,
// nên hai bên bấm cùng lúc thì bên đến server trước thắng, bên kia nhận thông báo.
import { inTransaction } from '../data/db.js';
import { findItemsOfOrder, lockOrderById, markOrderAccepted, markOrderCancelled } from '../data/orders.js';
import { toOrderView } from './order-view.js';
import { RuleError } from './rule-error.js';

const notFound = () => new RuleError('ORDER_NOT_FOUND', 'Không tìm thấy đơn này.');

// Khách hủy đơn của mình. Hủy được khi quán chưa pha (Chờ thanh toán hoặc Chờ nhận).
// Hủy lại đơn đã hủy (do khách): vẫn thành công, trả đơn đó.
export function cancelOrderOfCustomer(userId, orderId) {
  return inTransaction(async (db) => {
    const order = await lockOrderById(orderId, db);
    if (!order || order.user_id !== userId) throw notFound(); // đơn người khác cũng báo "không tìm thấy"

    let result = order;
    if (order.status === 'cancelled') {
      if (order.cancel_reason === 'payment_timeout') {
        throw new RuleError('ORDER_CANCELLED_TIMEOUT', 'Đơn đã bị hủy vì quá 15 phút chưa chuyển khoản.');
      }
    } else if (order.status === 'awaiting_payment' || order.status === 'awaiting_accept') {
      result = await markOrderCancelled(order.id, 'customer', db);
    } else {
      throw new RuleError('ORDER_ALREADY_PREPARING', 'Quán đã bắt đầu pha, không hủy được.');
    }
    return toOrderView(result, await findItemsOfOrder(result.id, db));
  });
}

// Nhân viên hoặc chủ quán nhận đơn: Chờ nhận -> Đang pha.
// Bấm lần hai (hoặc người khác đã nhận) đều báo "Đã có người nhận", đơn không bị nhận hai lần.
export function acceptOrder(orderId) {
  return inTransaction(async (db) => {
    const order = await lockOrderById(orderId, db);
    if (!order) throw notFound();
    if (order.status === 'cancelled') throw new RuleError('ORDER_CANCELLED', 'Đơn đã bị hủy.');
    if (order.status === 'awaiting_payment') {
      throw new RuleError('ORDER_NOT_READY', 'Đơn chuyển khoản này chưa được thanh toán.');
    }
    if (order.status !== 'awaiting_accept') throw new RuleError('ORDER_ALREADY_ACCEPTED', 'Đã có người nhận đơn này.');

    const accepted = await markOrderAccepted(order.id, db);
    return toOrderView(accepted, await findItemsOfOrder(accepted.id, db));
  });
}
