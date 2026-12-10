// Tính toán: xếp các dòng đọc từ cơ sở dữ liệu thành thực đơn lồng nhau. Không đụng cơ sở dữ liệu.
import { rules } from './rules.js';

export function buildMenu(productRows, optionRows) {
  const optionsByProduct = new Map();
  for (const row of optionRows) {
    if (!optionsByProduct.has(row.product_id)) {
      optionsByProduct.set(row.product_id, { size: [], ice: [], sugar: [] });
    }
    optionsByProduct.get(row.product_id)[row.option_group].push({
      id: row.id,
      name: row.name,
      extra_price: row.extra_price,
    });
  }

  const categories = [];
  const categoryById = new Map();
  for (const row of productRows) {
    let category = categoryById.get(row.category_id);
    if (!category) {
      category = { id: row.category_id, name: row.category_name, products: [] };
      categoryById.set(row.category_id, category);
      categories.push(category);
    }
    category.products.push({
      id: row.id,
      name: row.name,
      description: row.description,
      base_price: row.base_price,
      image_url: row.image_url,
      options: optionsByProduct.get(row.id) ?? { size: [], ice: [], sugar: [] },
    });
  }

  return { categories, rules };
}
