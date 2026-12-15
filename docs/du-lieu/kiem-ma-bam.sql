-- CàPhê Go: tự kiểm tra hai bảng đăng nhập không có dòng nào ở dạng nguyên bản.
-- Chỉ ĐỌC (SELECT), không sửa gì. Mã 6 số và vé dài chỉ được lưu dưới dạng băm (hash):
-- một chuỗi 64 ký tự gồm chữ số 0-9 và chữ a-f, không đảo ngược về mã gốc được.
--
-- Chạy bằng Adminer (http://127.0.0.1:8080, dán từng câu), hoặc bằng psql trong Docker:
--   docker cp docs/du-lieu/kiem-ma-bam.sql caphego-db:/tmp/kiem-ma-bam.sql
--   docker exec caphego-db sh -c 'psql -U $POSTGRES_USER -d $POSTGRES_DB -f /tmp/kiem-ma-bam.sql'

-- 1. Hai con số này PHẢI bằng 0: số dòng KHÔNG phải bản băm 64 ký tự.
SELECT 'otp_codes'      AS bang, count(*) AS so_dong_khong_phai_ban_bam FROM otp_codes      WHERE code_hash  !~ '^[0-9a-f]{64}$'
UNION ALL
SELECT 'refresh_tokens' AS bang, count(*) AS so_dong_khong_phai_ban_bam FROM refresh_tokens WHERE token_hash !~ '^[0-9a-f]{64}$';

-- 2. Con số này cũng PHẢI bằng 0: số dòng trông giống một mã 6 số nguyên bản.
SELECT count(*) AS otp_trong_nhu_ma_6_so FROM otp_codes WHERE code_hash ~ '^\d{6}$';

-- 3. Xem tận mắt 10 dòng mới nhất của từng bảng (chỉ hiện 16 ký tự đầu của bản băm).
SELECT id, email,
       left(code_hash, 16) || '…'      AS code_hash_dau,
       length(code_hash)               AS do_dai,
       code_hash ~ '^[0-9a-f]{64}$'    AS la_ban_bam,
       attempts                        AS so_lan_sai,
       expires_at - created_at         AS song_trong,
       used_at
  FROM otp_codes ORDER BY id DESC LIMIT 10;

SELECT id, user_id,
       left(token_hash, 16) || '…'     AS token_hash_dau,
       length(token_hash)              AS do_dai,
       token_hash ~ '^[0-9a-f]{64}$'   AS la_ban_bam,
       expires_at - created_at         AS song_trong,
       revoked_at
  FROM refresh_tokens ORDER BY id DESC LIMIT 10;
