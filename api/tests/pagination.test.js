// Kiểm cách tính thông tin trang, không cần cơ sở dữ liệu. Chạy: node --test tests/pagination.test.js (trong api/).
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { buildPageMeta } from '../src/logic/pagination.js';

test('45 đơn, 20 mỗi trang: trang 1 còn trang sau', () => {
  assert.deepEqual(buildPageMeta(1, 20, 45), { page: 1, limit: 20, total: 45, total_pages: 3, has_next: true });
});
test('trang cuối không còn trang sau', () => {
  assert.deepEqual(buildPageMeta(3, 20, 45), { page: 3, limit: 20, total: 45, total_pages: 3, has_next: false });
});
test('đúng 40 đơn: trang 2 là trang cuối', () => {
  assert.equal(buildPageMeta(2, 20, 40).has_next, false);
  assert.equal(buildPageMeta(1, 20, 40).has_next, true);
});
test('không có đơn nào: 0 trang, không còn trang sau', () => {
  assert.deepEqual(buildPageMeta(1, 20, 0), { page: 1, limit: 20, total: 0, total_pages: 0, has_next: false });
});
test('xin trang quá cuối: vẫn trả thông tin, không còn trang sau', () => {
  assert.deepEqual(buildPageMeta(9, 20, 45), { page: 9, limit: 20, total: 45, total_pages: 3, has_next: false });
});
test('ít đơn hơn một trang', () => {
  assert.deepEqual(buildPageMeta(1, 20, 8), { page: 1, limit: 20, total: 8, total_pages: 1, has_next: false });
});
