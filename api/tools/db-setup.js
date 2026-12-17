// Dựng cơ sở dữ liệu trên máy chủ (ví dụ Railway), nơi không có psql. Chạy lại nhiều lần được:
//   1. Chưa có bảng nào: nạp api/db/schema.sql.
//   2. Chưa có cột orders.note: chạy migration 002 (up).
//   3. Tài khoản app_api: tạo nếu chưa có, đặt mật khẩu và quyền GIỐNG api/db/quyen.sql (đặt lại mỗi lần).
//   4. SEED_SAMPLE_DATA=true và CHƯA có tài khoản nào: nạp dữ liệu mẫu (file đó xóa sạch 12 bảng,
//      nên không bao giờ chạy khi đã có dữ liệu).
//
// Biến môi trường:
//   ADMIN_DATABASE_URL  bắt buộc, tài khoản quản trị (chỉ dịch vụ dựng cơ sở dữ liệu giữ, API không giữ)
//   APP_API_PASSWORD    bắt buộc, mật khẩu của app_api (cùng giá trị ghép vào DATABASE_URL của API)
//   SEED_SAMPLE_DATA    true để nạp dữ liệu mẫu khi cơ sở dữ liệu còn trống
// Không in giá trị nào của các biến trên.
// Chạy: node tools/db-setup.js (trong api/)
import { readFile } from 'node:fs/promises';
import pg from 'pg';

const dbFile = (path) => readFile(new URL(`../db/${path}`, import.meta.url), 'utf8');

const problems = [];
if (!process.env.ADMIN_DATABASE_URL) problems.push('Thiếu ADMIN_DATABASE_URL (tài khoản quản trị cơ sở dữ liệu).');
if (!process.env.APP_API_PASSWORD) problems.push('Thiếu APP_API_PASSWORD (mật khẩu của app_api).');
if (problems.length > 0) {
  for (const p of problems) console.error(`db-setup: ${p}`);
  process.exit(1);
}

const client = new pg.Client({ connectionString: process.env.ADMIN_DATABASE_URL, connectionTimeoutMillis: 15_000 });

async function exists(sql) {
  const { rows } = await client.query(sql);
  return rows[0].exists;
}

async function main() {
  await client.connect();

  // 1. Cấu trúc 12 bảng.
  if (await exists(`SELECT EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = 'public' AND table_name = 'orders')`)) {
    console.log('db-setup: đã có bảng, bỏ qua schema.sql.');
  } else {
    await client.query(await dbFile('schema.sql'));
    console.log('db-setup: đã nạp schema.sql.');
  }

  // 2. Migration 002: cột ghi chú đơn.
  if (await exists(`SELECT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name = 'orders' AND column_name = 'note')`)) {
    console.log('db-setup: đã có cột orders.note, bỏ qua migration 002.');
  } else {
    await client.query(await dbFile('migrations/002_them_ghi_chu_don.up.sql'));
    console.log('db-setup: đã chạy migration 002.');
  }

  // 3. Tài khoản app_api, quyền giống api/db/quyen.sql. Mật khẩu đi qua format(%L), không ghép chuỗi tay.
  await client.query('BEGIN');
  if (!(await exists(`SELECT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'app_api')`))) {
    await client.query('CREATE ROLE app_api');
  }
  const { rows: alter } = await client.query(
    `SELECT format('ALTER ROLE app_api WITH LOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE NOINHERIT NOREPLICATION NOBYPASSRLS PASSWORD %L', $1::text) AS sql`,
    [process.env.APP_API_PASSWORD],
  );
  await client.query(alter[0].sql);
  await client.query('REVOKE ALL ON ALL TABLES IN SCHEMA public FROM app_api');
  await client.query('REVOKE ALL ON ALL SEQUENCES IN SCHEMA public FROM app_api');
  await client.query('REVOKE CREATE ON SCHEMA public FROM app_api');
  const { rows: grant } = await client.query(`SELECT format('GRANT CONNECT ON DATABASE %I TO app_api', current_database()) AS sql`);
  await client.query(grant[0].sql);
  await client.query('GRANT USAGE ON SCHEMA public TO app_api');
  await client.query('GRANT SELECT, INSERT, UPDATE ON ALL TABLES IN SCHEMA public TO app_api');
  await client.query('GRANT DELETE ON otp_codes, refresh_tokens TO app_api');
  await client.query('GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO app_api');
  await client.query('COMMIT');
  console.log('db-setup: đã đặt mật khẩu và quyền cho app_api.');

  // 4. Dữ liệu mẫu: chỉ khi được bật VÀ cơ sở dữ liệu chưa có tài khoản nào.
  if (process.env.SEED_SAMPLE_DATA !== 'true') {
    console.log('db-setup: không nạp dữ liệu mẫu (SEED_SAMPLE_DATA khác true).');
  } else if (await exists('SELECT EXISTS (SELECT 1 FROM users)')) {
    console.log('db-setup: đã có tài khoản, KHÔNG nạp dữ liệu mẫu (file mẫu xóa sạch dữ liệu).');
  } else {
    await client.query(await dbFile('seeds/001_du_lieu_mau.sql'));
    console.log('db-setup: đã nạp dữ liệu mẫu.');
  }

  const { rows } = await client.query(
    `SELECT (SELECT count(*) FROM products)::int AS mon, (SELECT count(*) FROM users)::int AS tai_khoan`,
  );
  console.log(`db-setup: xong. Số món: ${rows[0].mon}, số tài khoản: ${rows[0].tai_khoan}.`);
}

try {
  await main();
} catch (error) {
  await client.query('ROLLBACK').catch(() => {});
  // Chỉ in câu lỗi của PostgreSQL, không in chuỗi kết nối.
  console.error(`db-setup: lỗi: ${error.message}`);
  process.exitCode = 1;
} finally {
  await client.end().catch(() => {});
}
