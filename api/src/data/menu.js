// Đọc ghi dữ liệu: thực đơn. Chỉ đọc bảng, không tính toán.
import { pool } from './db.js';

// Món "còn bán" = món bật is_visible VÀ nhóm bật is_active (xem docs/erd.md, bảng products).
// Lọc theo nhóm (categoryId) và tìm theo tên (search, không phân biệt chữ hoa thường).
// Sắp xếp (sort: 'price' | 'name' | null, order: 'asc' | 'desc') chỉ áp dụng cho món trong CÙNG một nhóm;
// các nhóm vẫn theo thứ tự của quán. Mọi giá trị là tham số, kể cả hướng sắp xếp, không ghép chuỗi.
export async function findSellableProducts(
  { categoryId = null, search = null, sort = null, order = 'asc' } = {},
  db = pool,
) {
  // Dấu \ % _ trong ô tìm kiếm là chữ thường, không phải ký tự thay thế của LIKE.
  const pattern = search == null ? null : search.replace(/[\\%_]/g, '\\$&');
  const { rows } = await db.query(
    `SELECT p.id, p.category_id, p.name, p.description, p.base_price, p.image_url,
            c.name AS category_name, c.sort_order AS category_sort
       FROM products p
       JOIN categories c ON c.id = p.category_id
      WHERE p.is_visible AND c.is_active
        AND ($1::int IS NULL OR p.category_id = $1)
        AND ($2::text IS NULL OR p.name ILIKE '%' || $2 || '%')
      ORDER BY c.sort_order, c.id,
               CASE WHEN $3::text = 'price' AND $4::text = 'asc'  THEN p.base_price END ASC,
               CASE WHEN $3::text = 'price' AND $4::text = 'desc' THEN p.base_price END DESC,
               CASE WHEN $3::text = 'name'  AND $4::text = 'asc'  THEN p.name END ASC,
               CASE WHEN $3::text = 'name'  AND $4::text = 'desc' THEN p.name END DESC,
               p.sort_order, p.id`,
    [categoryId, pattern, sort, order],
  );
  return rows;
}

// Tùy chọn chỉ lấy khi is_available bật.
export async function findOptionsOfProducts(productIds, db = pool) {
  if (productIds.length === 0) return [];
  const { rows } = await db.query(
    `SELECT id, product_id, option_group, name, extra_price
       FROM product_options
      WHERE product_id = ANY($1::int[]) AND is_available
      ORDER BY product_id, option_group, sort_order, id`,
    [productIds],
  );
  return rows;
}

// Một món còn bán theo số món, cùng luật "còn bán" như findSellableProducts
// (món bật is_visible VÀ nhóm bật is_active). Món ẩn, nhóm tắt hoặc không có món thì trả null.
export async function findSellableProductById(productId, db = pool) {
  const { rows } = await db.query(
    `SELECT p.id, p.category_id, p.name, p.description, p.base_price, p.image_url,
            c.name AS category_name
       FROM products p
       JOIN categories c ON c.id = p.category_id
      WHERE p.id = $1 AND p.is_visible AND c.is_active`,
    [productId],
  );
  return rows[0] ?? null;
}
