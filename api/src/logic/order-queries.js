// Tính toán: các việc chỉ đọc về đơn (danh sách, chi tiết, chờ nhận, đặt lại).
import { inReadSnapshot } from '../data/db.js';
import {
  countOrdersOfUser, findAvailableOptions, findItemsOfOrder, findItemsOfOrders, findOrderById, findProductsByIds,
  listOrdersForCounter, listOrdersOfUser,
} from '../data/orders.js';
import { vietnamDayRange } from './pickup.js';
import { toOrderSummary, toOrderView } from './order-view.js';
import { buildPageMeta } from './pagination.js';
import { groupOptions } from './pricing.js';
import { RuleError } from './rule-error.js';

const notFound = () => new RuleError('ORDER_NOT_FOUND', 'Không tìm thấy đơn này.');

// Việc 9: đơn của khách, mặc định mới nhất trước; lọc theo trạng thái, chia trang.
// Trả { items, meta }. Tổng đếm SAU KHI lọc, và đếm cùng ảnh chụp dữ liệu với lấy trang.
export async function listMyOrders(userId, { status, newestFirst, page, limit }) {
  const { rows, total } = await inReadSnapshot(async (db) => ({
    total: await countOrdersOfUser(userId, status, db),
    rows: await listOrdersOfUser(userId, { status, newestFirst, limit, offset: (page - 1) * limit }, db),
  }));
  return { items: rows.map(toOrderSummary), meta: buildPageMeta(page, limit, total) };
}

// Việc 10: khách chỉ xem đơn của mình; nhân viên và chủ quán xem mọi đơn.
export async function getOrder(user, orderId) {
  const order = await findOrderById(orderId);
  if (!order || (user.role === 'customer' && order.user_id !== user.id)) throw notFound();
  return toOrderView(order, await findItemsOfOrder(order.id));
}

// Việc 13 (và 13b): đơn của quầy, xếp theo giờ lấy, đủ món và tùy chọn. Không gửi trạng thái thì
// như cũ: chỉ đơn Chờ nhận. Đơn Đã xong chỉ lấy đơn có giờ lấy hôm nay (giờ Việt Nam).
export async function listWaitingOrders(statuses = ['awaiting_accept'], now = new Date()) {
  const today = vietnamDayRange(now);
  const orders = await listOrdersForCounter(statuses, today.start, today.end);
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
