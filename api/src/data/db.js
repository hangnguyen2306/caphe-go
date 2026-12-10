// Đọc ghi dữ liệu: kết nối PostgreSQL. Mọi câu SQL dùng tham số ($1, $2...), không ghép chuỗi.
import pg from 'pg';
import { config } from '../config.js';

// Cột timestamptz trả về chuỗi ISO (UTC) cho gọn; app tự đổi sang giờ Việt Nam khi hiện.
export const pool = new pg.Pool({
  connectionString: config.databaseUrl,
  max: 10,
  connectionTimeoutMillis: 5000,
});

// Chạy nhiều câu trong MỘT giao dịch: lỗi ở đâu thì hoàn lại tất cả.
export async function inTransaction(work) {
  const client = await pool.connect();
  try {
    await client.query('BEGIN');
    const result = await work(client);
    await client.query('COMMIT');
    return result;
  } catch (error) {
    await client.query('ROLLBACK').catch(() => {});
    throw error;
  } finally {
    client.release();
  }
}
