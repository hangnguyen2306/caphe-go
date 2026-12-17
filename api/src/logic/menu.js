// Tính toán: xếp các dòng đọc từ cơ sở dữ liệu thành thực đơn lồng nhau. Không đụng cơ sở dữ liệu.
import { RuleError } from './rule-error.js';
import { rules } from './rules.js';

const EMPTY_OPTIONS = () => ({ size: [], ice: [], sugar: [] });

// Xếp các dòng tùy chọn thành { món: { size: [...], ice: [...], sugar: [...] } }.
function groupOptionsByProduct(optionRows) {
  const optionsByProduct = new Map();
  for (const row of optionRows) {
    if (!optionsByProduct.has(row.product_id)) optionsByProduct.set(row.product_id, EMPTY_OPTIONS());
    optionsByProduct.get(row.product_id)[row.option_group].push({
      id: row.id,
      name: row.name,
      extra_price: row.extra_price,
    });
  }
  return optionsByProduct;
}

export function buildMenu(productRows, optionRows) {
  const optionsByProduct = groupOptionsByProduct(optionRows);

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
      options: optionsByProduct.get(row.id) ?? EMPTY_OPTIONS(),
    });
  }

  return { categories, rules };
}

// Một món kèm nhóm và các luật của quán (việc 6a). Cùng dạng món như trong thực đơn.
export function buildProductDetail(productRow, optionRows) {
  const options = groupOptionsByProduct(optionRows).get(productRow.id) ?? EMPTY_OPTIONS();
  return {
    id: productRow.id,
    name: productRow.name,
    description: productRow.description,
    base_price: productRow.base_price,
    image_url: productRow.image_url,
    category: { id: productRow.category_id, name: productRow.category_name },
    options,
    rules,
  };
}

export const productNotFound = () => new RuleError('PRODUCT_NOT_FOUND', 'Món này tạm hết hoặc không còn bán.');
