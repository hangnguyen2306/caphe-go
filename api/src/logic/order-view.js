// Tính toán: đổi dòng đọc từ cơ sở dữ liệu thành đơn trả cho app (docs/api.md, việc 8).

export function toOrderView(order, items) {
  return {
    id: order.id,
    order_code: order.order_code,
    status: order.status,
    payment_method: order.payment_method,
    pickup_at: order.pickup_at,
    items: items.map((i) => ({
      product_id: i.product_id,
      product_name: i.product_name,
      size_name: i.size_name,
      ice_name: i.ice_name,
      sugar_name: i.sugar_name,
      unit_price: i.unit_price,
      quantity: i.quantity,
      line_amount: i.line_amount,
    })),
    voucher_code: order.voucher_code,
    note: order.note ?? null,
    subtotal_amount: order.subtotal_amount,
    discount_amount: order.discount_amount,
    total_amount: order.total_amount,
    payment_deadline_at: order.payment_deadline_at,
    created_at: order.created_at,
    accepted_at: order.accepted_at,
    cancelled_at: order.cancelled_at,
    cancel_reason: order.cancel_reason,
  };
}

// Dòng tóm tắt cho danh sách đơn của khách (docs/api.md, việc 9).
export function toOrderSummary(order) {
  return {
    id: order.id,
    order_code: order.order_code,
    status: order.status,
    total_amount: order.total_amount,
    pickup_at: order.pickup_at,
    created_at: order.created_at,
  };
}

// Gửi lại cùng mã yêu cầu: đúng nội dung cũ thì trả đơn cũ, khác nội dung thì từ chối.
export function isSameRequest(order, items, request) {
  const lineKey = (i) => [i.product_id, i.size ?? '', i.ice ?? '', i.sugar ?? '', i.quantity].join('|');
  const stored = items.map((i) => lineKey({ ...i, size: i.size_name, ice: i.ice_name, sugar: i.sugar_name })).sort();
  const sent = request.items.map(lineKey).sort();
  return (
    order.payment_method === request.payment_method &&
    order.pickup_at.getTime() === request.pickup_at.getTime() &&
    (order.voucher_code ?? '').toUpperCase() === (request.voucher_code ?? '').toUpperCase() &&
    (order.note ?? '') === (request.note ?? '') &&
    stored.length === sent.length &&
    stored.every((key, n) => key === sent[n])
  );
}
