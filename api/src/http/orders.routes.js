// Nhận và kiểm: các việc về đơn trong docs/api.md (việc 7, 8, 9, 10, 11, 13, 14).
import { Router } from 'express';
import { acceptOrder, cancelOrderOfCustomer } from '../logic/order-actions.js';
import { getOrder, listMyOrders, listWaitingOrders, reorderOf } from '../logic/order-queries.js';
import { placeOrder } from '../logic/place-order.js';
import { RuleError } from '../logic/rule-error.js';
import { parseCreateOrder } from './orders.validate.js';
import { parseOrdersQuery } from './query.js';
import { authenticate, requireRole } from './auth-middleware.js';

export const ordersRouter = Router();

const customerOnly = [authenticate, requireRole('customer')];
const counterOnly = [authenticate, requireRole('staff', 'owner')];

// Mã đơn trong địa chỉ phải là số nguyên dương trong tầm cơ sở dữ liệu; không thì coi như không có đơn đó.
ordersRouter.param('id', (req, res, next, value) => {
  const id = /^\d{1,10}$/.test(value) ? Number(value) : NaN;
  if (!Number.isInteger(id) || id < 1 || id > 2147483647) {
    throw new RuleError('ORDER_NOT_FOUND', 'Không tìm thấy đơn này.');
  }
  req.orderId = id;
  next();
});

// Việc 8: đặt đơn. 201: đơn mới. 200: gửi lại cùng Idempotency-Key, trả đơn cũ.
ordersRouter.post('/orders', ...customerOnly, async (req, res) => {
  const request = parseCreateOrder(req.headers, req.body);
  const { order, created } = await placeOrder(req.user.id, request);
  res.status(created ? 201 : 200).json({ data: order });
});

// Việc 9: toàn bộ đơn của tôi.
ordersRouter.get('/orders', ...customerOnly, async (req, res) => {
  const { items, meta } = await listMyOrders(req.user.id, parseOrdersQuery(req.query));
  res.json({ data: items, meta });
});

// Việc 13: đơn chờ nhận (đặt trước /orders/:id cho dễ đọc, hai địa chỉ không đụng nhau).
ordersRouter.get('/staff/orders', ...counterOnly, async (req, res) => {
  res.json({ data: await listWaitingOrders() });
});

// Việc 10: chi tiết một đơn.
ordersRouter.get('/orders/:id', authenticate, async (req, res) => {
  res.json({ data: await getOrder(req.user, req.orderId) });
});

// Việc 7: đặt lại, chỉ hỏi món nào còn bán.
ordersRouter.get('/orders/:id/reorder', ...customerOnly, async (req, res) => {
  res.json({ data: await reorderOf(req.user.id, req.orderId) });
});

// Việc 11: hủy đơn.
ordersRouter.post('/orders/:id/cancel', ...customerOnly, async (req, res) => {
  res.json({ data: await cancelOrderOfCustomer(req.user.id, req.orderId) });
});

// Việc 14: nhận đơn.
ordersRouter.post('/orders/:id/accept', ...counterOnly, async (req, res) => {
  res.json({ data: await acceptOrder(req.orderId) });
});
