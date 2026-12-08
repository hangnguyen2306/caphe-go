# CàPhê Go

Ứng dụng đặt trước cho quán cà phê: đặt trước, lấy liền.

## Cấu trúc thư mục

| Thư mục | Nội dung |
|---|---|
| `app/` | Ứng dụng Flutter cho Android, iOS và web |
| `api/` | Phần máy chủ của dự án |
| `api/src/` | Mã nguồn máy chủ |
| `api/db/migrations/` | Các file thay đổi cấu trúc cơ sở dữ liệu, chạy theo thứ tự |
| `api/db/seeds/` | Dữ liệu mẫu để nạp vào cơ sở dữ liệu |
| `api/tests/` | Kiểm thử cho máy chủ |
| `docs/` | Tài liệu dự án |
| `docs/dac-ta/` | Đặc tả: dự án cần làm gì |
| `docs/adr/` | Ghi chép các quyết định kỹ thuật và lý do |
| `docs/ban-giao/` | Tài liệu bàn giao |
| `.claude/` | Cấu hình Claude Code cho dự án |
| `.claude/commands/` | Lệnh gõ tắt tự định nghĩa |
| `.claude/skills/` | Hướng dẫn cho từng loại việc để Claude làm theo |
| `.claude/agents/` | Định nghĩa các trợ lý phụ chuyên việc |

## Nạp lại dữ liệu mẫu

**Cảnh báo:** lệnh này xóa sạch mọi dữ liệu trong `caphego-db` rồi nạp lại bộ dữ liệu mẫu. Chỉ dùng trên máy phát triển.

Cần trước: database đang chạy (`docker compose up -d --wait`) và đã nạp `api/db/schema.sql`.

Chạy ở thư mục gốc của dự án (dùng được cả PowerShell lẫn Bash):

```
docker cp api/db/seeds/001_du_lieu_mau.sql caphego-db:/tmp/001_du_lieu_mau.sql
docker exec caphego-db sh -c 'psql -v ON_ERROR_STOP=1 -U $POSTGRES_USER -d $POSTGRES_DB -f /tmp/001_du_lieu_mau.sql'
```

Chạy lại bao nhiêu lần cũng ra đúng một bộ dữ liệu. Có lỗi thì dừng ngay và không thay đổi gì.
