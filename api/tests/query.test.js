// Kiểm phần đọc cách lọc và sắp xếp, không cần cơ sở dữ liệu. Chạy: node --test tests/query.test.js (trong api/).
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { parseMenuQuery, parseOrdersQuery } from '../src/http/query.js';

// Trả về mã lỗi và các ô sai nếu bị từ chối, null nếu được nhận.
const rejected = (fn) => {
  try { fn(); } catch (e) { return { code: e.code, status: e.status, fields: e.extra.fields, message: e.message }; }
  return null;
};

test('thực đơn: không có gì thì không lọc, giữ thứ tự của quán', () => {
  assert.deepEqual(parseMenuQuery({}), { categoryId: null, search: null, sort: null, order: 'asc' });
});
test('thực đơn: ?category_id=2&sort=price', () => {
  assert.deepEqual(parseMenuQuery({ category_id: '2', sort: 'price' }), { categoryId: 2, search: null, sort: 'price', order: 'asc' });
});
test('thực đơn: tìm theo tên, giảm dần, bỏ khoảng trắng hai đầu', () => {
  assert.deepEqual(parseMenuQuery({ q: '  trà ', sort: 'name', order: 'desc' }), { categoryId: null, search: 'trà', sort: 'name', order: 'desc' });
});
test('thực đơn: q để trống thì coi như không tìm', () => assert.equal(parseMenuQuery({ q: '   ' }).search, null));

test('cột sắp xếp lạ bị từ chối bằng câu tiếng Việt', () => {
  const r = rejected(() => parseMenuQuery({ sort: 'color' }));
  assert.equal(r.code, 'VALIDATION_FAILED');
  assert.equal(r.status, 400);
  assert.match(r.fields.sort, /Chỉ nhận: price, name/);
});
test('tên lọc lạ bị từ chối, kể cả tên đặc biệt của JavaScript', () => {
  for (const key of ['color', 'constructor', '__proto__', 'toString']) {
    const r = rejected(() => parseMenuQuery(Object.fromEntries([[key, '1']])));
    assert.equal(r?.code, 'VALIDATION_FAILED', key);
    assert.match(Object.values(r.fields)[0], /Chỉ nhận: category_id, q, sort, order/);
  }
});
test('category_id sai bị từ chối', () => {
  for (const v of ['abc', '0', '-1', '1.5', '2147483648', '1 OR 1=1', '']) {
    assert.equal(rejected(() => parseMenuQuery({ category_id: v }))?.code, 'VALIDATION_FAILED', `"${v}"`);
  }
});
test('hướng sắp xếp lạ và order không có sort bị từ chối', () => {
  assert.ok(rejected(() => parseMenuQuery({ sort: 'price', order: 'up' })).fields.order);
  assert.ok(rejected(() => parseMenuQuery({ order: 'desc' })).fields.order);
});
test('gửi một tên hai lần (mảng) bị từ chối', () => {
  assert.equal(rejected(() => parseMenuQuery({ sort: ['price', 'name'] })).fields.sort, 'Chỉ nhận một giá trị.');
});
test('q quá dài bị từ chối', () => assert.ok(rejected(() => parseMenuQuery({ q: 'a'.repeat(101) })).fields.q));
test('nhiều lỗi cùng lúc thì báo hết, mỗi ô một câu', () => {
  const r = rejected(() => parseMenuQuery({ sort: 'x', category_id: 'y', foo: 'z' }));
  assert.deepEqual(Object.keys(r.fields).sort(), ['category_id', 'foo', 'sort']);
});

test('đơn: mặc định mới nhất trước, không lọc', () => {
  assert.deepEqual(parseOrdersQuery({}), { status: null, newestFirst: true, page: 1, limit: 20 });
});
test('đơn: ?status=preparing&sort=oldest', () => {
  assert.deepEqual(parseOrdersQuery({ status: 'preparing', sort: 'oldest' }), { status: 'preparing', newestFirst: false, page: 1, limit: 20 });
});
test('đơn: trạng thái lạ, cột sắp xếp lạ, tên lạ đều bị từ chối', () => {
  assert.match(rejected(() => parseOrdersQuery({ status: 'done' })).fields.status, /awaiting_payment, awaiting_accept, preparing, ready, cancelled/);
  assert.match(rejected(() => parseOrdersQuery({ sort: 'total_amount' })).fields.sort, /newest, oldest/);
  assert.ok(rejected(() => parseOrdersQuery({ category_id: '2' })).fields.category_id);
});

test('đơn: trang và số đơn mỗi trang', () => {
  assert.deepEqual(parseOrdersQuery({ page: '3', limit: '50' }), { status: null, newestFirst: true, page: 3, limit: 50 });
  assert.equal(parseOrdersQuery({ limit: '100' }).limit, 100); // đúng mức tối đa thì được
});
test('đơn: xin quá 100 đơn mỗi trang bị từ chối bằng câu tiếng Việt', () => {
  const r = rejected(() => parseOrdersQuery({ limit: '101' }));
  assert.equal(r.code, 'VALIDATION_FAILED');
  assert.equal(r.fields.limit, 'Mỗi trang tối đa 100 đơn, bạn xin ít hơn nhé.');
});
test('đơn: limit và page sai bị từ chối', () => {
  for (const v of ['0', '-1', '1.5', 'abc', '', '1e2', '20 OR 1=1']) {
    assert.match(rejected(() => parseOrdersQuery({ limit: v })).fields.limit, /từ 1 đến 100/, `limit="${v}"`);
    assert.match(rejected(() => parseOrdersQuery({ page: v })).fields.page, /từ 1 trở lên/, `page="${v}"`);
  }
  assert.equal(rejected(() => parseOrdersQuery({ page: '1000001' })).fields.page, 'Số trang quá lớn.');
  assert.equal(rejected(() => parseOrdersQuery({ page: ['1', '2'] })).fields.page, 'Chỉ nhận một giá trị.');
});
test('đơn: dùng chung được với lọc và sắp xếp', () => {
  assert.deepEqual(parseOrdersQuery({ status: 'cancelled', sort: 'oldest', page: '2', limit: '5' }),
    { status: 'cancelled', newestFirst: false, page: 2, limit: 5 });
});
test('thực đơn không chia trang: page và limit là tên lạ', () => {
  assert.ok(rejected(() => parseMenuQuery({ page: '1' })).fields.page);
  assert.ok(rejected(() => parseMenuQuery({ limit: '5' })).fields.limit);
});
