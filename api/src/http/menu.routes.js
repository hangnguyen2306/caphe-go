// Nhận và kiểm: việc 6 trong docs/api.md, GET /api/v1/menu (có lọc và sắp xếp, xem mục cuối docs/api.md).
import { Router } from 'express';
import { findOptionsOfProducts, findSellableProducts } from '../data/menu.js';
import { buildMenu } from '../logic/menu.js';
import { parseMenuQuery } from './query.js';

export const menuRouter = Router();

menuRouter.get('/menu', async (req, res) => {
  const filters = parseMenuQuery(req.query);
  const products = await findSellableProducts(filters);
  const options = await findOptionsOfProducts(products.map((p) => p.id));
  res.json({ data: buildMenu(products, options) });
});
