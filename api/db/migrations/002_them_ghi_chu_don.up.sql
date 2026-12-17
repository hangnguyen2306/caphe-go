-- 002 (up): thêm cột note vào orders, là ghi chú của khách cho đơn, ví dụ "ít ngọt giúp em".
--
-- Làm theo ba bước, mỗi bước một lần phát hành, để app bản cũ không bị hỏng:
--
--   Bước 1 (lần phát hành này, file này): thêm cột note CHO PHÉP RỖNG, không giá trị mặc định.
--     App bản cũ không gửi note thì đơn vẫn tạo được, note để trống (NULL).
--     App bản mới bắt đầu gửi note.
--
--   Bước 2 (lần phát hành sau, khi server đã luôn tự ghi note cho mọi đơn mới,
--     kể cả khi app cũ không gửi, ví dụ ghi chuỗi rỗng ''):
--     điền giá trị cho đơn cũ: UPDATE orders SET note = '' WHERE note IS NULL;
--
--   Bước 3 (lần phát hành sau bước 2, khi đã chắc không còn chỗ nào tạo đơn mà thiếu note):
--     đặt bắt buộc: ALTER TABLE orders ALTER COLUMN note SET NOT NULL;
--     Nếu làm bước 3 khi app cũ hay chỗ nào đó còn tạo đơn không có note, đơn sẽ bị từ chối.
--
-- Bước 2 và 3 KHÔNG nằm trong file này; mỗi bước sẽ là một migration riêng.

BEGIN;

ALTER TABLE orders ADD COLUMN note text;

COMMIT;
