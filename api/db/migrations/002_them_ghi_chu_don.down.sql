-- 002 (down): bỏ cột note khỏi orders, trả bảng về đúng như trước khi chạy 002 up.
-- CẢNH BÁO: mọi ghi chú khách đã nhập sẽ mất theo cột.

BEGIN;

ALTER TABLE orders DROP COLUMN note;

COMMIT;
