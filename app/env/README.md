# Cấu hình app theo nơi chạy

Mỗi file là một bộ biến đọc **lúc build** (`--dart-define-from-file`). App đọc chúng ở `lib/config.dart`.

| File | Dùng khi | `API_BASE_URL` |
|---|---|---|
| `dev.json` | Chạy trên máy ảo Android, server chạy trên máy tính | `http://10.0.2.2:3000/api/v1` |
| `prod.json` | Bản phát hành | Để trống, điền ở bài 7.4. Phải là `https://...`, không có dấu `/` ở cuối |

Lệnh (trong `app/`):

```
flutter run --dart-define-from-file=env/dev.json
flutter build apk --dart-define-from-file=env/prod.json
```

**Không để bí mật ở đây** (khóa, mật khẩu, token, khóa Firebase riêng tư...). Mọi giá trị trong các file này được đóng thẳng vào app: ai cài app cũng lấy ra đọc được. Bí mật chỉ nằm ở máy chủ (`api/.env`).

Bản phát hành thiếu `API_BASE_URL`, hoặc dùng `http://`, thì app mở ra màn báo lỗi cấu hình, không gọi máy chủ nào.
