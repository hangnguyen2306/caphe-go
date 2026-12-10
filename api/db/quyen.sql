-- CàPhê Go: tài khoản app_api cho máy chủ API.
-- Quyền:
--   * Đọc, thêm, sửa dòng ở mọi bảng (SELECT, INSERT, UPDATE), kèm quyền dùng bộ đếm của cột số tự tăng.
--   * Chỉ otp_codes và refresh_tokens được xóa dòng (DELETE). Các bảng khác không xóa được.
--   * Không đổi được cấu trúc: không tạo, sửa, xóa bảng, không TRUNCATE.
--
-- Mật khẩu KHÔNG ghi trong file này. Truyền vào lúc chạy, lấy từ APP_API_PASSWORD trong .env:
--   psql -v ON_ERROR_STOP=1 -v app_api_password="$APP_API_PASSWORD" -f api/db/quyen.sql
-- Chạy bằng tài khoản quản trị (POSTGRES_USER). Chạy lại nhiều lần được: quyền được đặt lại từ đầu.
-- Thêm bảng mới (migration) thì chạy lại file này để app_api có quyền trên bảng mới.

\set ON_ERROR_STOP on

\if :{?app_api_password}
\else
  DO $$ BEGIN RAISE EXCEPTION 'Thiếu mật khẩu: chạy với -v app_api_password=... (APP_API_PASSWORD trong .env)'; END $$;
\endif
SELECT (:'app_api_password' = '') AS mat_khau_rong \gset
\if :mat_khau_rong
  DO $$ BEGIN RAISE EXCEPTION 'APP_API_PASSWORD đang rỗng'; END $$;
\endif

BEGIN;

-- 1. Tạo tài khoản nếu chưa có, rồi đặt mật khẩu và các giới hạn (không phải quản trị, không tạo database hay tài khoản).
SELECT 'CREATE ROLE app_api' WHERE NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'app_api') \gexec
ALTER ROLE app_api WITH LOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE NOINHERIT NOREPLICATION NOBYPASSRLS
  PASSWORD :'app_api_password';

-- 2. Đặt lại quyền từ đầu, để chạy lại file không để sót quyền cũ.
REVOKE ALL ON ALL TABLES    IN SCHEMA public FROM app_api;
REVOKE ALL ON ALL SEQUENCES IN SCHEMA public FROM app_api;
REVOKE CREATE ON SCHEMA public FROM app_api;

-- 3. Được kết nối vào database này và nhìn thấy các bảng.
GRANT CONNECT ON DATABASE :"DBNAME" TO app_api;
GRANT USAGE ON SCHEMA public TO app_api;

-- 4. Đọc, thêm, sửa dòng ở mọi bảng.
GRANT SELECT, INSERT, UPDATE ON ALL TABLES IN SCHEMA public TO app_api;

-- 5. Chỉ hai bảng phụ được xóa dòng: mã đăng nhập đã dùng hoặc hết hạn, phiên đăng nhập cũ.
GRANT DELETE ON otp_codes, refresh_tokens TO app_api;

-- 6. Dùng bộ đếm của các cột số tự tăng (id).
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO app_api;

COMMIT;

-- Xem lại quyền của app_api trên từng bảng.
SELECT table_name AS bang,
       string_agg(privilege_type, ', ' ORDER BY privilege_type) AS quyen
FROM information_schema.role_table_grants
WHERE grantee = 'app_api'
GROUP BY table_name
ORDER BY table_name;
