// Tính toán: các việc chỉ đọc về đơn (danh sách, chi tiết, chờ nhận, đặt lại).
import {
  findAvailableOptions, findItemsOfOrder, findItemsOfOrders, findOrderById, findProductsByIds,
  listOrdersByStatus, listOrdersOfUser,
} from '../data/orders.js';
import { toOrderSummary, toOrderView } from './order-view.js';
import { groupOptions } from './pricing.js';
import { RuleError } from './rule-error.js';

const notFound = () => new RuleError('ORDER_NOT_FOUND', 'Không tìm thấy đơn này.');

// Việc 9: toàn bộ đơn của khách, mặc định mới nhất trước; có thể lọc theo trạng thái.
export async function listMyOrders(userId, options = {}) {
  return (await listOrdersOfUser(userId, options)).map(toOrderSummary);
}

// Việc 10: khách chỉ xem đơn của mình; nhân viên và chủ quán xem mọi đơn.
export async function getOrder(user, orderId) {
  const order = await findOrderById(orderId);
  if (!order || (user.role === 'customer' && order.user_id !== user.id)) throw notFound();
  return toOrderView(order, await findItemsOfOrder(order.id));
}

// Việc 13: đơn Chờ nhận, xếp theo giờ lấy, đủ món và tùy chọn.
export async function listWaitingOrders() {
  const orders = await listOrdersByStatus('awaiting_accept');
  const items = await findItemsOfOrders(orders.map((o) => o.id));
  return orders.map((o) => toOrderView(o, items.filter((i) => i.order_id === o.id)));
}

// Việc 7: đặt lại. Chỉ trả món còn bán cùng tùy chọn cũ và GIÁ HIỆN TẠI, không tạo đơn.
// Món hay tùy chọn không còn thì nằm ở unavailable, kèm lý do.
export async function reorderOf(userId, orderId) {
  const order = await findOrderById(orderId);
  if (!order || order.user_id !== userId) throw notFound();
  const items = await findItemsOfOrder(order.id);

  const productIds = [...new Set(items.map((i) => i.product_id))];
  const products = new Map((await findProductsByIds(productIds)).map((p) => [p.id, p]));
  const options = groupOptions(await findAvailableOptions(productIds));

  const available = [];
  const unavailable = [];
  for (const item of items) {
    const product = products.get(item.product_id);
    if (!product?.is_sellable) {
      unavailable.push({ product_name: item.product_name, reason: 'Món đã hết hoặc không còn bán.' });
      continue;
    }
    const groups = options.get(item.product_id) ?? { size: [], ice: [], sugar: [] };
    const wanted = { size: item.size_name, ice: item.ice_name, sugar: item.sugar_name };
    const missing = Object.entries(wanted).find(([group, name]) =>
      name != null && !groups[group].some((o) => o.name === name));
    if (missing) {
      unavailable.push({ product_name: item.product_name, reason: `Lựa chọn "${missing[1]}" không còn, bạn chọn lại nhé.` });
      continue;
    }
    const extra = Object.entries(wanted).reduce(
      (sum, [group, name]) => sum + (name == null ? 0 : groups[group].find((o) => o.name === name).extra_price),
      0,
    );
    available.push({
      product_id: item.product_id,
      product_name: product.name,
      size: item.size_name,
      ice: item.ice_name,
      sugar: item.sugar_name,
      quantity: item.quantity,
      unit_price: product.base_price + extra,
    });
  }
  return { available, unavailable };
}
