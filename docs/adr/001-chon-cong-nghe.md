# ADR 001: Chọn công nghệ

Trạng thái: đã chốt, 2026-12-03, bởi chủ dự án.

## Bối cảnh

Một quán cà phê mang đi, khoảng 120 ly trong giờ cao điểm. Ba vai trò (khách, nhân viên quầy, chủ quán), đăng nhập bằng mã gửi qua email, báo về điện thoại khi món xong, trả tiền mặt hoặc VietQR. Có những luật phải chạy ở máy chủ: tiền, giảm giá, điểm do server tính; chống đặt trùng khi bấm lại; tự hủy đơn chuyển khoản sau 15 phút.

## Các lựa chọn

- **A.** Flutter + Node.js/Express + PostgreSQL + Docker Compose (tự viết máy chủ).
- **B.** Flutter + Supabase (dịch vụ thuê sẵn, bên trong là PostgreSQL, có sẵn đăng nhập bằng mã email).
- **C.** Flutter + Firebase (dịch vụ thuê sẵn của Google, dữ liệu dạng Firestore).

## Quyết định

Chọn **A**: Flutter, Node.js 22 + Express, PostgreSQL 16, chạy bằng Docker Compose.

## Lý do

- Luật nghiệp vụ nằm gọn một chỗ, trong mã máy chủ, dễ đọc và dễ kiểm tra. Với B và C vẫn phải viết mã máy chủ riêng cho các luật trên, nên luật bị chia ra hai nơi.
- Báo cáo ngày, voucher và điểm cần cộng trừ chính xác và tổng hợp theo ngày: hợp với cơ sở dữ liệu dạng bảng (PostgreSQL). Firebase (Firestore) làm các việc này khó hơn.
- Chi phí dễ đoán. Firebase tính tiền theo số lần đọc và ghi; dịch vụ thuê sẵn phụ thuộc bảng giá của nhà cung cấp.
- Chạy giống nhau trên máy lập trình và máy thật (Docker Compose), ít bị khóa vào một nhà cung cấp.
- **Vì sao không Supabase:** đây là lựa chọn nhanh nhất để có bản đầu và không tệ. Không chọn vì các luật trên vẫn phải viết riêng, và dữ liệu nằm ở nhà cung cấp.
- **Vì sao không Firebase:** dữ liệu Firestore bất tiện cho báo cáo và voucher, và khóa vào Google. Lưu ý: vẫn dùng kênh báo về điện thoại của Google (chỉ để gửi thông báo), không dùng Firebase để chứa dữ liệu.

## Được và mất

- **Được:** kiểm soát toàn bộ luật và dữ liệu, chi phí dễ đoán, không bị khóa nhà cung cấp.
- **Mất:** phải tự làm đăng nhập bằng mã email, tự vận hành máy chủ (HTTPS, sao lưu, cập nhật bảo mật), và bản đầu tiên chậm hơn so với dịch vụ thuê sẵn.

## Điều cần xem lại

Chủ dự án ban đầu chốt Node.js 20. Node.js 20 đã hết hỗ trợ từ 30/4/2026, và mã hiện có cần Node.js từ 22.9, nên ADR này ghi Node.js 22. Ngày 17/12/2026, khi viết `api/Dockerfile`, chủ dự án đã xác nhận dùng Node.js 22 (image `node:22-alpine`). Về sau, nâng phiên bản Node.js trước khi bản đang dùng hết hỗ trợ.
