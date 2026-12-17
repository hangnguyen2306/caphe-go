// Tính toán: thông tin trang kèm danh sách (docs/api.md, mục "Phân trang").

// page: đang ở trang mấy (từ 1). limit: mỗi trang bao nhiêu. total: tổng số dòng SAU KHI lọc.
// Xin trang quá cuối thì vẫn trả thông tin trang bình thường, has_next là false.
export function buildPageMeta(page, limit, total) {
  const totalPages = Math.ceil(total / limit);
  return { page, limit, total, total_pages: totalPages, has_next: page < totalPages };
}
