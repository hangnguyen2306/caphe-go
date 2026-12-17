// Nhận và kiểm: việc 6 trong docs/api.md, GET /api/v1/menu (có lọc và sắp xếp, xem mục cuối docs/api.md),
// và việc 6a: GET /api/v1/menu/{id} (xem một món).
import { Router } from 'express';
import { findOptionsOfProducts, findSellableProductById, findSellableProducts } from '../data/menu.js';
import { buildMenu, buildProductDetail, productNotFound } from '../logic/menu.js';
import { parseMenuQuery } from './query.js';

export const menuRouter = Router();

menuRouter.get('/menu', async (req, res) => {
  const filters = parseMenuQuery(req.query);
  const products = await findSellableProducts(filters);
  const options = await findOptionsOfProducts(products.map((p) => p.id));
  res.json({ data: buildMenu(products, options) });
});

// Việc 6a: xem một món. Số món phải là số nguyên dương trong tầm cơ sở dữ liệu; sai dạng, món không có,
// món ẩn hay nhóm đã tắt đều trả cùng một lỗi 404 (không lộ món ẩn).
menuRouter.get('/menu/:id', async (req, res) => {
  const id = /^\d{1,10}$/.test(req.params.id) ? Number(req.params.id) : NaN;
  if (!Number.isInteger(id) || id < 1 || id > 2147483647) throw productNotFound();
  const product = await findSellableProductById(id);
  if (!product) throw productNotFound();
  const options = await findOptionsOfProducts([product.id]);
  res.json({ data: buildProductDetail(product, options) });
});
