# Kiến trúc CàPhê Go

Dành cho người không học lập trình. Hình dung app như một quầy cà phê: điện thoại là tờ phiếu gọi món, máy chủ là người thu ngân giữ luật, cơ sở dữ liệu là cuốn sổ cái.

Công nghệ đã chốt và lý do: [adr/001-chon-cong-nghe.md](adr/001-chon-cong-nghe.md).

## Sơ đồ

```
  +--------------------------------+
  | ĐIỆN THOẠI                     |
  | App CàPhê Go (Flutter)         |
  | khách · nhân viên · chủ quán   |
  +--------------------------------+
                 |  ^
     gửi yêu cầu |  | trả lời       (đường HTTPS)
                 v  |
=== MÁY CHỦ CỦA QUÁN (đóng gói bằng Docker Compose) ===
  +----------------------+    +--------------------+
  | Máy chủ              |    | Cơ sở dữ liệu      |
  | Node.js + Express    |<-->| PostgreSQL         |
  | (có bộ hẹn giờ)      |    | (cuốn sổ cái)      |
  +----------------------+    +--------------------+
             |
============|============================================
         +---+-----------------+-----------------------+
         v                     v                      v
  +--------------+   +-------------------+   +------------------+
  | Email        |   | Báo về điện thoại |   | VietQR           |
  | gửi mã 6 số  |   | (món xong)        |   | mã QR, tiền về   |
  +--------------+   +-------------------+   +------------------+
                               |
                               v
                       điện thoại của khách
```

## Các khối và việc của từng khối

| Khối | Hình dung | Lo việc gì | Không làm |
|---|---|---|---|
| App (Flutter) | Tờ phiếu gọi món | Hiện màn hình và nhận thao tác. Một app cho cả ba vai trò (khách, nhân viên quầy, chủ quán); mỗi người thấy màn của mình | Không tự tính tiền, giảm giá, điểm. Không giữ mật khẩu hay khóa bí mật |
| Máy chủ (Node.js + Express) | Người thu ngân giữ luật | Kiểm tra đăng nhập và vai trò; món còn bán không; giờ lấy trong 6:30–21:00 và sau bây giờ ít nhất 10 phút; tính tiền, giảm giá, điểm; chống tạo hai đơn khi khách bấm lại; cấp mã đơn; đổi trạng thái đơn; gọi các dịch vụ bên ngoài | Không hiện giao diện |
| Bộ hẹn giờ (nằm trong máy chủ) | Đồng hồ báo thức | Mỗi phút tìm đơn VietQR quá 15 phút chưa trả để tự hủy | Không có việc nào khác |
| Cơ sở dữ liệu (PostgreSQL) | Cuốn sổ cái | Lưu tài khoản, thực đơn, đơn, điểm, voucher. Tắt máy chủ thì dữ liệu vẫn còn | Không tự quyết luật |
| Docker Compose | Thùng đóng gói | Chạy máy chủ và cơ sở dữ liệu giống hệt nhau trên máy lập trình và máy thật | Không chứa luật nghiệp vụ |

## Ba dịch vụ bên ngoài dùng lúc nào

| Dịch vụ | Dùng lúc nào | Nếu trục trặc |
|---|---|---|
| Email | Khi bấm “Gửi mã” lúc đăng nhập: máy chủ gửi mã 6 số | Chưa đăng nhập được; app báo và cho gửi lại |
| Báo về điện thoại | Khi nhân viên báo món xong. Có thể cả khi đơn được nhận hoặc bị hủy (đề xuất) | Không nhận được thì khách vẫn thấy trạng thái ở màn Theo dõi đơn |
| VietQR | Khi khách chọn chuyển khoản: máy chủ tạo mã QR (số tài khoản quán, số tiền do server tính, mã đơn làm nội dung). Khi tiền về thì xác nhận đã trả | Quá 15 phút chưa trả thì đơn tự hủy |

Chỉ máy chủ gọi các dịch vụ này, app không gọi trực tiếp, để khóa bí mật không nằm trong app.

## Một đơn VietQR đi qua các khối thế nào

1. Khách chọn giờ lấy và “VietQR”, bấm Đặt đơn: app gửi yêu cầu cho máy chủ.
2. Máy chủ kiểm tra luật, tính tiền, lưu đơn vào cơ sở dữ liệu và tạo mã QR.
3. App hiện mã QR và đồng hồ 15 phút.
4. Khách chuyển khoản; máy chủ xác nhận tiền đã về, đơn chuyển sang “Chờ nhận”.
5. Nhân viên nhận đơn, pha, rồi báo xong; máy chủ nhờ dịch vụ báo về điện thoại của khách.
6. Khách tới quầy, đưa mã đơn.

Nếu quá 15 phút khách chưa trả, bộ hẹn giờ tự hủy đơn.

## Vì sao một máy chủ là đủ

Một quán, khoảng 120 ly trong 90 phút cao điểm, tức dưới 2 ly mỗi phút. Chưa cần chia thành nhiều máy chủ.

## Chưa chốt

- Máy chủ đặt ở đâu (máy của quán hay thuê), cách có HTTPS, cách sao lưu dữ liệu.
- Cách xác nhận VietQR đã về: nhân viên bấm tay, hay dịch vụ báo biến động số dư của ngân hàng.
- Nhà cung cấp email và nhà cung cấp báo về điện thoại.
- Màn của nhân viên thấy đơn mới bằng cách hỏi máy chủ mỗi vài giây (đề xuất, đơn giản nhất).
