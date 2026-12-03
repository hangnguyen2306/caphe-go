# Màn hình của app CàPhê Go

Mười hai màn, theo [use-case.md](../use-case.md). Đây là danh sách chữ và nút, **chưa phải giao diện** và chưa có mã.

## Cách đọc

- **[ĐOÁN]**: tài liệu chưa nói, tôi đoán để có thể viết tiếp; cần chủ quán hoặc chủ dự án xác nhận.
- **Cần hỏi chủ quán**: chưa có thông tin, không đoán.
- Tiền, giảm giá, điểm do server tính; màn chỉ hiển thị đúng số server trả về.
- Mọi màn gọi server đều có trạng thái mất mạng: “Chưa kết nối được máy chủ” kèm nút Thử lại (theo use-case).
- Ví dụ món (tên, giá) lấy từ dữ liệu mẫu hiện có trong app, ví dụ “Cà phê sữa 29.000đ”.

---

## 1. Màn chào

**Phục vụ việc:** không thuộc việc nào trong 14 việc. Màn này chỉ quyết định vào Đăng nhập (việc 1) hay vào Trang chủ [ĐOÁN].

**Chữ và số hiện trên màn:**
- Tên quán “CàPhê Go” và dòng “Đặt trước, lấy liền”.
- Biểu tượng hoặc logo của quán [ĐOÁN]; chưa có logo.
- Dòng trạng thái máy chủ (“Đang kết nối máy chủ…”) [ĐOÁN].

**Nút bấm chính:** không có; tự chuyển màn sau khi biết khách đã đăng nhập hay chưa [ĐOÁN].

## 2. Đăng nhập

**Phục vụ việc:** 1 (Đăng nhập).

**Chữ và số hiện trên màn:**
- Bước 1: ô “Email”.
- Bước 2: ô “Mã 6 số” và dòng nói mã được gửi tới email nào.
- Chữ đỏ dưới ô khi email sai định dạng hoặc mã sai.
- Mã sống bao lâu, đồng hồ đếm lùi để gửi lại mã: cần hỏi chủ quán.
- Nhân viên quầy và chủ quán đăng nhập thế nào: cần hỏi chủ quán.

**Nút bấm chính:** “Gửi mã” (bước 1), “Đăng nhập” (bước 2).

## 3. Trang chủ

**Phục vụ việc:** 3 (Xem thực đơn). Cũng là chỗ khách đi tới việc 4, 7 và 9.

**Chữ và số hiện trên màn:**
- Tên quán, giờ mở cửa “6:30 – 21:00”, địa chỉ quán (cần hỏi chủ quán; địa chỉ hiện trong app là địa chỉ giả).
- Danh sách món: tên (“Cà phê sữa”), giá (“29.000đ”), ảnh hoặc khối màu [ĐOÁN]. Món hết thì không hiện.
- Số món đang có trong giỏ [ĐOÁN] và đơn đang xử lý của khách [ĐOÁN].
- Mất mạng: “Chưa kết nối được máy chủ”, không hiện thực đơn cũ.

**Nút bấm chính:** bấm vào một món để mở Chi tiết món; nút giỏ hàng ở góc trên [ĐOÁN].

## 4. Chi tiết món

**Phục vụ việc:** 4 (Bỏ vào giỏ). Khách xem thêm thông tin món theo việc 3.

**Chữ và số hiện trên màn:**
- Tên món, giá.
- Mô tả ngắn [ĐOÁN].
- Chọn size M hoặc L. Giá size L: cần hỏi chủ quán.
- Chọn mức đá và mức đường. Có những mức nào: cần hỏi chủ quán.
- Số lượng từ 1 đến 20; nút − mờ ở 1, nút + mờ ở 20.

**Nút bấm chính:** “Bỏ vào giỏ”.

## 5. Giỏ hàng

**Phục vụ việc:** 4 (xem giỏ), 5 (Đặt đơn mang đi, bước đầu), 8 (nơi nhận món khi đặt lại đơn cũ).

**Chữ và số hiện trên màn:**
- Mỗi dòng: tên món, size, đá, đường, số lượng, giá của món (giá do server trả).
- **Không có tổng tiền**, vì tiền do server tính; tổng hiện sau khi đặt đơn.
- Khi đặt lại từ lịch sử: lời báo món nào không còn bán.
- Giỏ trống: “Giỏ hàng trống” [ĐOÁN].
- Giỏ có giữ lại khi tắt app không: cần hỏi chủ quán.

**Nút bấm chính:** “Đặt đơn” (sang Thanh toán). Nút phụ: sửa số lượng, xóa món [ĐOÁN].

## 6. Thanh toán

**Phục vụ việc:** 5 (Đặt đơn mang đi): chọn giờ lấy, chọn cách trả, gửi đơn lên server.

**Chữ và số hiện trên màn:**
- Tóm tắt các món trong đơn.
- Giờ lấy: chọn trong 6:30–21:00 và sau giờ hiện tại ít nhất 10 phút; chữ đỏ dưới ô nếu sai.
- Cách trả: “Tiền mặt tại quầy” hoặc “Chuyển khoản VietQR”.
- Voucher, điểm: cách nhập hoặc chọn là cần hỏi chủ quán.
- Sau khi gửi thành công: mã đơn và tổng tiền do server trả về [ĐOÁN: hiện ngay trên màn này rồi chuyển sang Theo dõi đơn].
- Món vừa hết: báo rõ tên món và không tạo đơn.
- Mất mạng: “Chưa gửi được”, giữ nguyên giỏ.

**Nút bấm chính:** “Đặt đơn”. Khi lỗi: “Thử lại”.

## 7. Theo dõi đơn

**Phục vụ việc:** 7 (Theo dõi đơn), 6 (Hủy đơn). Khách cũng thấy kết quả của việc 14 (đơn tự hủy) ở đây.

**Chữ và số hiện trên màn:**
- Mã đơn.
- Các món và tùy chọn (size, đá, đường), số lượng.
- Giờ lấy, cách trả, tổng tiền (từ server).
- Trạng thái: Chờ thanh toán, Chờ nhận, Đang pha, Đã hủy. Đơn Đã hủy ghi lý do: khách hủy, hoặc “quá 15 phút chưa chuyển khoản”.
- Đơn VietQR đang Chờ thanh toán: mã QR và đồng hồ đếm lùi 15 phút [ĐOÁN: đặt ở màn này].
- Mất mạng: dữ liệu lần cuối kèm dòng “Chưa cập nhật”.
- Các trạng thái sau Đang pha (xong, đã lấy): chưa có, xem mục “Để sau” của use-case.

**Nút bấm chính:** “Hủy đơn” (chỉ hiện khi quán chưa pha). Kéo xuống để làm mới.

## 8. Lịch sử

**Phục vụ việc:** 7 (xem đơn cũ), 8 (Đặt lại đơn cũ).

**Chữ và số hiện trên màn:**
- Danh sách đơn cũ: ngày giờ, mã đơn, tóm tắt các món, tổng tiền, trạng thái.
- Lịch sử giữ bao lâu: cần hỏi chủ quán.
- Đơn cũ đã hủy có đặt lại được không: cần hỏi chủ quán.

**Nút bấm chính:** “Đặt lại” trên từng đơn. Bấm “Đặt lại” chỉ đưa món vào giỏ, chưa tạo đơn.

## 9. Điểm

**Phục vụ việc:** 9 (Xem điểm).

**Chữ và số hiện trên màn:**
- Số điểm hiện có (do server tính); khách mới hiện 0.
- Điểm đổi được bao nhiêu ly, điểm có hết hạn không, điểm cộng lúc nào: cần hỏi chủ quán.
- Danh sách voucher của khách: cần hỏi chủ quán.
- Mất mạng: báo lỗi, không hiện số điểm cũ.

**Nút bấm chính:** không có nút chính [ĐOÁN]; chỉ có Thử lại khi lỗi. Nút đổi điểm: cần hỏi chủ quán.

## 10. Thông báo

**Phục vụ việc:** 7 (Theo dõi đơn): báo khi trạng thái đơn đổi [ĐOÁN]. **Thông báo đẩy hiện nằm ở mục “Để sau” của use-case và còn cần hỏi chủ quán**, nên cả màn này là [ĐOÁN].

**Chữ và số hiện trên màn:**
- Danh sách thông báo: nội dung (ví dụ “Đơn 1234 đã được nhận”, “Đơn 1234 đã bị hủy: quá 15 phút chưa chuyển khoản”), thời gian [ĐOÁN].
- Khách tắt thông báo thì xử lý thế nào: cần hỏi chủ quán.
- Nhân viên có nhận thông báo khi có đơn mới không: cần hỏi chủ quán.

**Nút bấm chính:** bấm vào một thông báo để mở Theo dõi đơn của đơn đó [ĐOÁN].

## 11. Hồ sơ

**Phục vụ việc:** 2 (Xóa tài khoản).

**Chữ và số hiện trên màn:**
- Email đang đăng nhập.
- Vai trò: Khách (customer), Nhân viên quầy (staff) hoặc Chủ quán (owner) [ĐOÁN: chỉ hiện cho nhân viên và chủ quán].
- Lời nói rõ điều sẽ mất khi xóa tài khoản. Còn đơn chưa lấy, còn điểm hoặc voucher thì sao: cần hỏi chủ quán.
- Số phiên bản app [ĐOÁN].

**Nút bấm chính:** “Xóa tài khoản” (có bước xác nhận). Nút “Đăng xuất” [ĐOÁN].

## 12. Màn quản lý của quán

**Phục vụ việc:** 10 (Nhận đơn), 11 (Sửa thực đơn), 12 (Tạo voucher), 13 (Xem báo cáo ngày). Chỉ dành cho nhân viên quầy và chủ quán.

Màn này gồm bốn phần chuyển bằng thẻ tab [ĐOÁN]. Nhân viên chỉ thấy phần Đơn chờ nhận; chủ quán thấy cả bốn. Nếu bốn phần quá nặng cho một màn, nên tách riêng khi vẽ giao diện [ĐOÁN].

**Chữ và số hiện trên màn:**
- **Đơn chờ nhận:** danh sách xếp theo giờ lấy; mỗi đơn: mã đơn, món và tùy chọn, giờ lấy, cách trả. Đơn VietQR chưa trả chưa hiện.
- **Thực đơn:** tên món, giá, size M/L, đá, đường, công tắc “Tạm ẩn”. Chữ đỏ khi giá không hợp lệ.
- **Voucher:** các thông tin của voucher (cần hỏi chủ quán: giảm theo % hay theo tiền, hạn dùng, số lần dùng, điều kiện).
- **Báo cáo ngày:** ô chọn ngày (mặc định hôm nay); những con số nào: cần hỏi chủ quán.

**Nút bấm chính:** “Nhận đơn” (Đơn chờ nhận), “Lưu” (Thực đơn), “Tạo voucher” (Voucher). Báo cáo ngày không có nút chính [ĐOÁN].

---

## 14 việc và màn tương ứng

| Việc | Màn |
|---|---|
| 1. Đăng nhập | 2 (và 1 điều hướng) |
| 2. Xóa tài khoản | 11 |
| 3. Xem thực đơn | 3, 4 |
| 4. Bỏ vào giỏ | 4, 5 |
| 5. Đặt đơn mang đi | 5, 6 |
| 6. Hủy đơn | 7 |
| 7. Theo dõi đơn | 7, 8, 10 |
| 8. Đặt lại đơn cũ | 8 (rồi 5) |
| 9. Xem điểm | 9 |
| 10. Nhận đơn | 12 |
| 11. Sửa thực đơn | 12 |
| 12. Tạo voucher | 12 |
| 13. Xem báo cáo ngày | 12 |
| 14. Tự hủy đơn chuyển khoản quá 15 phút | Không có màn riêng (chạy trên server); khách thấy kết quả ở màn 7 và 10 |

## Chỗ phải đoán

1. Màn 1 (chào): tồn tại để làm gì, có logo không.
2. Màn 10 (thông báo): cả màn, vì thông báo đẩy chưa được quyết.
3. Mã QR và đồng hồ 15 phút nằm ở màn 7 hay màn 6.
4. Tách “giỏ hàng” và “thanh toán” thành hai màn.
5. Màn 12 gộp bốn phần bằng thẻ tab.
6. Một số chữ nhỏ: mô tả món, nút “Đăng xuất”, số phiên bản.
