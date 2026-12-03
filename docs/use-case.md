# Use case CàPhê Go

Mười bốn việc của app, theo [nghiep-vu.md](dac-ta/nghiep-vu.md). Sơ đồ: [use-case.puml](use-case.puml).

## Cách đọc

- **(chốt)**: luật chủ dự án đã quyết. **(đề xuất)**: tôi chọn tạm để câu chuyện chạy được, chờ chủ quán xác nhận.
- **Cần hỏi chủ quán**: chưa có thông tin, không đoán.
- **Server tính tiền, giảm giá, điểm.** App chỉ hiển thị những gì server trả về, không tự cộng, trừ hay làm tròn.
- Việc nào gửi dữ liệu lên server thì có mục trục trặc “mất mạng”. Việc 4 (giỏ) chỉ ở trong app; việc 14 chạy trên server.

## Vai trò

| Vai trò | Làm gì |
|---|---|
| Khách (customer) | Đăng nhập, xem thực đơn, đặt và theo dõi đơn, xem điểm |
| Nhân viên quầy (staff) | Nhận đơn |
| Chủ quán (owner) | Làm được mọi việc của nhân viên quầy, thêm: sửa thực đơn, tạo voucher, xem báo cáo ngày |
| Thời gian | Không phải người: máy chủ tự chạy theo giờ, làm việc 14 |

App Flutter không phải người dùng.

## Từ dùng chung

- **Mã đơn**: do server cấp khi tạo đơn; khách đưa mã này ở quầy.
- **Mã yêu cầu**: chuỗi duy nhất app tạo mỗi lần khách bấm “Đặt”, gửi kèm để server nhận ra yêu cầu gửi lặp (xem việc 5).
- **Trạng thái đơn (đề xuất)**: Chờ thanh toán (chỉ đơn VietQR) → Chờ nhận → Đang pha; hoặc Đã hủy (kèm lý do). Các trạng thái sau “Đang pha” nằm ở mục “Để sau”.

---

## 1. Đăng nhập

**Ai làm, cần có gì trước:** Khách (customer), cần có email. Nhân viên quầy và chủ quán đăng nhập thế nào: cần hỏi chủ quán.

**Các bước suôn sẻ:**
1. Khách nhập email, bấm “Gửi mã”.
2. Server gửi mã 6 số qua email.
3. Khách nhập mã, bấm “Đăng nhập”.
4. Server kiểm tra mã, app vào màn chính. Email chưa có tài khoản thì tạo mới (đề xuất).

**Chuyện trục trặc:**
- Mất mạng: báo “Chưa kết nối được máy chủ”, giữ email đã nhập, có nút Thử lại.
- Nhập sai mã: chữ đỏ dưới ô mã, không dùng hộp thoại.
- Mã hết hạn, nhập sai nhiều lần, gửi lại mã: cần hỏi chủ quán.
- Email sai định dạng: chữ đỏ dưới ô email, chưa gửi gì lên server.

**Kiểm tra:**
- Khi nhập đúng mã 6 số còn hạn thì vào được app.
- Khi nhập sai mã thì hiện chữ đỏ dưới ô và chưa đăng nhập.
- Khi mất mạng lúc bấm “Gửi mã” thì app báo lỗi và email vẫn còn trong ô.

## 2. Xóa tài khoản

**Ai làm, cần có gì trước:** Khách (customer), đã đăng nhập.

**Các bước suôn sẻ:**
1. Khách vào Tài khoản, bấm “Xóa tài khoản”.
2. App nói rõ điều sẽ mất, rồi xin xác nhận (đề xuất: nhập lại mã 6 số gửi qua email).
3. Server xóa tài khoản ngay (chốt: khách tự xóa trong app).
4. App đăng xuất và về màn đăng nhập.

**Chuyện trục trặc:**
- Mất mạng: không xóa gì, báo lỗi, cho thử lại.
- Bấm hai lần hoặc gửi lặp: lần sau không lỗi, app cũng đăng xuất.
- Còn đơn chưa lấy khi xóa: cần hỏi chủ quán.
- Điểm, voucher còn lại; có giữ đơn cũ (đã bỏ tên khách) cho báo cáo không: cần hỏi chủ quán.

**Kiểm tra:**
- Khi khách xác nhận xóa thì đăng nhập lại bằng email đó không còn thấy đơn và điểm cũ.
- Khi mất mạng lúc bấm xóa thì tài khoản vẫn còn.

## 3. Xem thực đơn

**Ai làm, cần có gì trước:** Khách (customer). Chưa đăng nhập có xem được không: cần hỏi chủ quán.

**Các bước suôn sẻ:**
1. Khách mở app, vào màn thực đơn.
2. App tải danh sách món từ server.
3. Hiện tên, giá, tùy chọn size M/L, đá, đường. Món hết thì tạm ẩn, không hiện.

**Chuyện trục trặc:**
- Mất mạng: hiện “Chưa kết nối được máy chủ” kèm nút Thử lại. Không dùng thực đơn cũ đã lưu, vì giá và món hết có thể đã đổi (đề xuất). Quán muốn xử lý khác không: cần hỏi chủ quán.
- Món hết sau khi khách đã xem: khách vẫn thấy cho tới lần tải sau; kiểm tra lại lúc đặt đơn (việc 5).

**Kiểm tra:**
- Khi chủ quán tạm ẩn một món thì lần tải sau khách không thấy món đó.
- Khi mất mạng thì app báo lỗi và không hiện giá cũ.

## 4. Bỏ vào giỏ

**Ai làm, cần có gì trước:** Khách (customer). Giỏ chỉ ở trong app, không gửi server (đề xuất).

**Các bước suôn sẻ:**
1. Khách chọn món, chọn size, đá, đường.
2. Chọn số lượng từ 1 đến 20.
3. Bấm “Bỏ vào giỏ”; giỏ hiện món vừa thêm.

**Chuyện trục trặc:**
- Số lượng ngoài 1–20: nút − và + bị mờ, không đi quá.
- Món bị ẩn hoặc hết sau khi đã bỏ vào giỏ: giỏ không biết; server kiểm tra lúc đặt đơn (việc 5).
- Giỏ có giữ lại khi tắt app không: cần hỏi chủ quán.
- Giá size L, các mức đá và đường: cần hỏi chủ quán.
- Giỏ không cộng tổng tiền, vì tiền do server tính (xem mục “Để sau”).

**Kiểm tra:**
- Khi số lượng đang là 20 thì nút + mờ và không tăng thêm.
- Khi thêm cùng một món với tùy chọn khác nhau thì thành hai dòng riêng (đề xuất).

## 5. Đặt đơn mang đi

**Ai làm, cần có gì trước:** Khách (customer), đã đăng nhập, giỏ có ít nhất một món.

**Các bước suôn sẻ:**
1. Khách mở giỏ, bấm “Đặt đơn”.
2. Chọn giờ lấy: trong 6:30–21:00 và sau giờ hiện tại ít nhất 10 phút (luật đã dùng cho form đặt trước).
3. Chọn cách trả: tiền mặt tại quầy hoặc chuyển khoản VietQR.
4. Nếu khách có voucher hoặc điểm: áp dụng ở bước này. Cách dùng: cần hỏi chủ quán.
5. App tạo **mã yêu cầu**, rồi gửi lên server: các món và tùy chọn, giờ lấy, cách trả, voucher nếu có.
6. Server kiểm tra: khách đã đăng nhập, từng món còn bán, giờ lấy hợp lệ. Server tính giá, giảm giá, điểm.
7. Server tạo đơn, cấp **mã đơn**, trả về tổng tiền. App hiện mã đơn và tổng tiền đúng như server trả.
8. Đơn tiền mặt vào trạng thái Chờ nhận. Đơn VietQR vào Chờ thanh toán, app hiện mã QR và đồng hồ 15 phút (việc 14).
9. Giỏ được dọn sạch.

**Chuyện trục trặc:**

*a) Món vừa hết (đề xuất).*
- Khách bấm Đặt đúng lúc một món vừa hết hoặc bị ẩn. Server từ chối **cả đơn**, không tạo đơn nào.
- App báo rõ món nào hết, giữ nguyên giỏ. Khách bỏ món đó rồi đặt lại.
- Lý do: không tạo đơn thiếu món mà khách đã chuyển tiền.

*b) Giờ lấy ngoài 6:30–21:00.*
- App chặn: chữ đỏ dưới ô giờ lấy, không gửi đi. Server **cũng kiểm lại** và từ chối nếu app bị lách.
- Giờ lấy sớm hơn 10 phút sau bây giờ cũng bị từ chối, báo riêng.
- Bây giờ cộng 10 phút đã quá 21:00: hôm nay không còn giờ lấy. Có cho đặt sang ngày mai không: cần hỏi chủ quán.
- Đúng 21:00 có tính trong giờ không: cần hỏi chủ quán.

*c) Mất mạng rồi bấm lại: chỉ ra một đơn.*
- Mất mạng **trước khi gửi**: không có đơn nào. App báo “Chưa gửi được”, giữ nguyên giỏ, có nút Thử lại.
- Gửi đi, server **đã tạo đơn**, nhưng trả lời bị mất. App không biết đơn đã có hay chưa.
- Khách bấm lại. App gửi lại với **cùng mã yêu cầu**. Server thấy mã đã có, **trả về đơn cũ, không tạo đơn thứ hai** (đề xuất). Mã yêu cầu được giữ ít nhất 24 giờ (đề xuất).
- Khách sửa giỏ, giờ lấy hoặc cách trả giữa chừng thì app tạo mã yêu cầu mới. App nhắc khách xem mục Theo dõi đơn trước khi đặt lại.

*d) Khác.*
- Đăng nhập hết hạn: hỏi đăng nhập lại, giữ nguyên giỏ.
- Voucher hết hạn hoặc sai: cần hỏi chủ quán.
- Giới hạn số ly mỗi khung giờ cao điểm (7:00–8:30, khoảng 120 ly): cần hỏi chủ quán.

**Kiểm tra:**
- Khi một món trong giỏ vừa hết thì không có đơn nào được tạo và app nêu đúng tên món đó.
- Khi giờ lấy là 6:00 hoặc 21:30 thì app và server đều từ chối.
- Khi giờ lấy chỉ sau bây giờ 5 phút thì bị từ chối.
- Khi gửi hai lần cùng một mã yêu cầu thì chỉ có **một** đơn, và hai lần trả về cùng mã đơn.
- Khi mất mạng trước khi gửi thì không có đơn nào và giỏ còn nguyên.
- Khi chọn VietQR thì đơn ở trạng thái Chờ thanh toán; khi chọn tiền mặt thì đơn ở Chờ nhận.
- Khi app hiển thị tổng tiền thì số đó bằng đúng số server trả về.

## 6. Hủy đơn

**Ai làm, cần có gì trước:** Khách (customer), có đơn chưa được pha. Quầy có được hủy đơn không: cần hỏi chủ quán.

**Các bước suôn sẻ:**
1. Khách mở đơn trong mục Theo dõi đơn, bấm “Hủy đơn”.
2. App xin xác nhận.
3. Server kiểm tra trạng thái. Đơn còn Chờ thanh toán hoặc Chờ nhận thì chuyển sang Đã hủy (lý do: khách hủy). Luật chốt: hủy được khi quán chưa pha.

**Chuyện trục trặc:**
- Đơn đã Đang pha: server từ chối, app báo “Quán đã bắt đầu pha, không hủy được”.
- Khách bấm Hủy đúng lúc nhân viên bấm Nhận: yêu cầu đến server trước thì thắng, bên còn lại nhận thông báo (đề xuất).
- Mất mạng: app không biết đã hủy chưa, báo “Chưa chắc đã hủy”, cho thử lại. Hủy lại đơn đã hủy trả về “đã hủy”, không lỗi.
- Đơn đã bị hủy do quá 15 phút (việc 14): báo “Đơn đã bị hủy”.
- Đơn đã chuyển khoản rồi hủy: hoàn tiền thế nào, cần hỏi chủ quán.

**Kiểm tra:**
- Khi đơn đang Chờ nhận và khách hủy thì đơn thành Đã hủy.
- Khi đơn đang Đang pha và khách hủy thì bị từ chối và đơn không đổi.
- Khi bấm Hủy hai lần thì kết quả vẫn là một đơn Đã hủy.

## 7. Theo dõi đơn

**Ai làm, cần có gì trước:** Khách (customer), đã đăng nhập, có ít nhất một đơn.

**Các bước suôn sẻ:**
1. Khách mở mục Đơn của tôi: đơn đang xử lý ở trên, lịch sử ở dưới.
2. Mở một đơn: thấy mã đơn, các món và tùy chọn, giờ lấy, cách trả, tổng tiền, trạng thái.
3. Kéo xuống để làm mới trạng thái.

**Chuyện trục trặc:**
- Mất mạng: hiện dữ liệu tải lần cuối kèm dòng “Chưa cập nhật”, có nút Thử lại (đề xuất).
- Đơn đã bị hủy: ghi rõ lý do (khách hủy hoặc quá 15 phút chưa chuyển khoản).
- Thông báo đẩy khi đổi trạng thái; khách tắt thông báo thì sao: cần hỏi chủ quán.
- Lịch sử giữ bao lâu: cần hỏi chủ quán.
- Các trạng thái sau “Đang pha” (xong, đã lấy): xem mục “Để sau”.

**Kiểm tra:**
- Khi nhân viên bấm Nhận đơn thì lần làm mới sau khách thấy Đang pha.
- Khi đơn bị tự hủy thì khách thấy lý do “quá 15 phút chưa chuyển khoản”.
- Khi mất mạng thì app hiện “Chưa cập nhật” chứ không báo đơn đã xong.

## 8. Đặt lại đơn cũ

**Ai làm, cần có gì trước:** Khách (customer), đã đăng nhập, có đơn trong lịch sử.

**Các bước suôn sẻ:**
1. Khách mở lịch sử đơn (chốt: đặt lại từ lịch sử đơn), mở một đơn cũ, bấm “Đặt lại”.
2. App hỏi server món nào còn bán và giá hiện tại.
3. Các món còn bán, cùng tùy chọn cũ, được đưa vào giỏ.
4. Khách kiểm tra giỏ rồi tiếp tục như việc 5. App **không** tự đặt, giờ lấy chọn lại.

**Chuyện trục trặc:**
- Món cũ đã hết hoặc không còn trên thực đơn: báo rõ món nào, không đưa vào giỏ (đề xuất).
- Giá đã đổi: dùng giá hiện tại, không dùng giá của đơn cũ.
- Tất cả món đều không còn: báo, giỏ trống.
- Mất mạng: giỏ không đổi, báo lỗi, cho thử lại.
- Đặt lại từ đơn đã bị hủy: cần hỏi chủ quán.

**Kiểm tra:**
- Khi một món của đơn cũ đã hết thì giỏ chỉ có các món còn lại và có lời báo tên món thiếu.
- Khi giá đã tăng thì giỏ dùng giá mới.
- Khi bấm Đặt lại thì chưa có đơn mới nào được tạo.

## 9. Xem điểm

**Ai làm, cần có gì trước:** Khách (customer), đã đăng nhập.

**Các bước suôn sẻ:**
1. Khách mở mục Điểm.
2. App lấy số điểm từ server và hiển thị.

**Chuyện trục trặc:**
- Mất mạng: báo lỗi và Thử lại, không hiện số điểm cũ (đề xuất).
- Chưa có điểm: hiện 0.
- Cách tính điểm, bao nhiêu điểm đổi một ly, điểm có hết hạn không, cộng điểm lúc nào: cần hỏi chủ quán.
- Cách đổi điểm lấy ly nằm ở việc đặt đơn (việc 5, bước 4), cần hỏi chủ quán.

**Kiểm tra:**
- Khi server trả 120 điểm thì app hiện đúng 120, app không tự cộng trừ.
- Khi khách mới chưa có điểm thì app hiện 0.

## 10. Nhận đơn

**Ai làm, cần có gì trước:** Nhân viên quầy (staff); chủ quán (owner) cũng làm được. Đã đăng nhập; cách đăng nhập: cần hỏi chủ quán.

**Các bước suôn sẻ:**
1. Nhân viên mở danh sách đơn Chờ nhận, xếp theo giờ lấy (đề xuất).
2. Mở một đơn: thấy mã đơn, món và tùy chọn, giờ lấy, cách trả.
3. Khi bắt đầu pha, bấm “Nhận đơn” (đề xuất: bấm nhận đánh dấu quán đã bắt đầu pha, nên từ lúc này khách không hủy được).
4. Server đổi trạng thái thành Đang pha; khách thấy ở việc 7.

**Chuyện trục trặc:**
- Khách vừa hủy: báo “Đơn đã bị hủy”, không nhận được.
- Hai người cùng bấm Nhận: một người được, người kia thấy “Đã có người nhận” (đề xuất). Quán có mấy nhân viên: cần hỏi chủ quán.
- Mất mạng: báo lỗi; bấm lại không làm đơn bị nhận hai lần.
- Đơn VietQR chưa trả tiền: chưa hiện trong danh sách Chờ nhận (đề xuất).
- Danh sách tự cập nhật, có âm báo khi có đơn mới: cần hỏi chủ quán.
- Cao điểm 7:00–8:30 khoảng 120 ly: nhân viên xử lý thế nào, cần hỏi chủ quán.
- Báo đơn xong, giao món theo mã đơn, xác nhận đã nhận tiền: xem mục “Để sau”.

**Kiểm tra:**
- Khi nhân viên bấm Nhận một đơn Chờ nhận thì đơn thành Đang pha.
- Khi khách đã hủy đơn thì bấm Nhận bị từ chối.
- Khi bấm Nhận hai lần thì đơn chỉ được nhận một lần.

## 11. Sửa thực đơn

**Ai làm, cần có gì trước:** Chủ quán (owner), đã đăng nhập.

**Các bước suôn sẻ:**
1. Chủ quán mở mục Quản lý thực đơn.
2. Thêm món mới hoặc sửa món: tên, giá, tùy chọn size M/L, đá, đường. Hoặc bật “tạm ẩn” cho món hết.
3. Bấm “Lưu”. Server lưu; khách thấy ở lần tải thực đơn sau.

**Chuyện trục trặc:**
- Giá không phải số hoặc nhỏ hơn hoặc bằng 0: chữ đỏ dưới ô, không gửi.
- Mất mạng: không lưu, giữ nguyên nội dung đang nhập để Thử lại.
- Sửa giá khi đã có đơn đặt: đơn cũ giữ giá lúc đặt (đề xuất).
- Món đang nằm trong giỏ của khách bị ẩn: server báo lúc khách đặt (việc 5).
- Hai người sửa cùng một món: cần hỏi chủ quán.
- Nhân viên quầy có được tạm ẩn món hết không: cần hỏi chủ quán.

**Kiểm tra:**
- Khi chủ quán đổi giá một món thì đơn mới tính giá mới, đơn cũ giữ giá cũ.
- Khi tạm ẩn một món thì khách không thấy món đó ở lần tải sau.
- Khi nhập giá 0 thì hiện chữ đỏ và không lưu.

## 12. Tạo voucher

**Ai làm, cần có gì trước:** Chủ quán (owner), đã đăng nhập.

**Các bước suôn sẻ:**
1. Chủ quán mở mục Voucher, bấm “Tạo voucher”.
2. Nhập các thông tin của voucher. Voucher gồm những gì (giảm theo % hay theo tiền, hạn dùng, số lần dùng, điều kiện): cần hỏi chủ quán.
3. Bấm “Lưu”. Server tạo voucher; mức giảm do server tính khi khách dùng.

**Chuyện trục trặc:**
- Thiếu hoặc sai thông tin: chữ đỏ dưới ô.
- Trùng mã voucher: báo trùng, không tạo.
- Mất mạng: không tạo, giữ nội dung đang nhập; bấm lại không tạo hai voucher.
- Voucher hết hạn khi khách đang đặt đơn: cần hỏi chủ quán.
- Khách nhập hoặc chọn voucher ở đâu: cần hỏi chủ quán.

**Kiểm tra:**
- Khi tạo voucher mới với mã đã có thì bị từ chối.
- Khi bấm Lưu hai lần thì chỉ có một voucher.

## 13. Xem báo cáo ngày

**Ai làm, cần có gì trước:** Chủ quán (owner), đã đăng nhập.

**Các bước suôn sẻ:**
1. Chủ quán mở mục Báo cáo, chọn ngày (mặc định hôm nay, tính theo giờ Việt Nam, đề xuất).
2. Server tính báo cáo, app hiển thị.

**Chuyện trục trặc:**
- Mất mạng: báo lỗi, Thử lại.
- Ngày chưa có đơn: hiện báo cáo trống hoặc 0, không báo lỗi.
- Báo cáo gồm những con số nào: cần hỏi chủ quán.
- Đơn bị hủy có tính vào số liệu không: cần hỏi chủ quán.

**Kiểm tra:**
- Khi chọn một ngày không có đơn thì báo cáo hiện 0.
- Khi hủy một đơn trong ngày thì báo cáo theo đúng cách quán đã chọn (cần hỏi chủ quán trước).

## 14. Tự hủy đơn chuyển khoản quá 15 phút

**Ai làm, cần có gì trước:** Thời gian (máy chủ tự chạy, không phải người). Có đơn VietQR đang Chờ thanh toán.

**Các bước suôn sẻ:**
1. Server định kỳ quét các đơn VietQR đang Chờ thanh toán (đề xuất: mỗi phút).
2. Đơn nào quá 15 phút kể từ lúc đặt (đề xuất) mà chưa trả thì chuyển sang Đã hủy, lý do “quá 15 phút chưa chuyển khoản” (chốt: quá 15 phút chưa trả thì tự hủy).
3. Khách thấy đơn đã hủy ở việc 7.

**Chuyện trục trặc:**
- Việc này chạy trên server nên không có chuyện “mất mạng” của điện thoại.
- Server tắt lúc đến hạn: khi bật lại thì quét bù, hủy các đơn đã quá hạn (đề xuất).
- Khách chuyển khoản sát giờ, xác nhận đến sau khi đơn đã bị hủy: cần hỏi chủ quán (hoàn tiền hay khôi phục đơn).
- Xác nhận đã chuyển khoản được xử lý bằng cách nào (tự động hay nhân viên bấm): cần hỏi chủ quán.
- Đơn tiền mặt khách không tới lấy: cần hỏi chủ quán.
- Xác nhận thanh toán đến cùng lúc với lệnh hủy: lệnh nào đến server trước thì thắng.

**Kiểm tra:**
- Khi đơn VietQR chưa trả và đã quá 15 phút thì đơn thành Đã hủy.
- Khi đơn VietQR đã trả trong 15 phút thì không bị hủy.
- Khi đơn tiền mặt chờ quá 15 phút thì không bị tự hủy.

---

## Chỗ cần hỏi chủ quán

1. Nhân viên quầy và chủ quán đăng nhập thế nào? Mã đăng nhập sống bao lâu, sai mấy lần thì khóa?
2. Khi khách xóa tài khoản mà còn đơn chưa lấy, còn điểm hoặc voucher thì sao? Có giữ đơn cũ cho báo cáo không?
3. Chưa đăng nhập có xem được thực đơn không? Mất mạng thì quán muốn hiện gì?
4. Các mức đá và đường, giá size L. Giỏ có giữ lại khi tắt app không?
5. Đúng 21:00 có được lấy không? Quá 20:50 thì có cho đặt sang ngày mai không?
6. Có giới hạn số ly mỗi khung giờ không, nhất là cao điểm 7:00–8:30 khoảng 120 ly?
7. Voucher gồm những gì và khách dùng ở đâu? Điểm tính, đổi, hết hạn thế nào?
8. Quầy có được hủy đơn không? Đơn đã chuyển khoản rồi hủy thì hoàn tiền thế nào?
9. “Nhận đơn” có đúng là lúc bắt đầu pha, tức mốc cuối cùng khách còn hủy được?
10. Quán có mấy nhân viên cùng nhận đơn? Có cần âm báo khi có đơn mới?
11. Nhân viên có được tạm ẩn món hết không? Hai người sửa cùng một món thì sao?
12. Báo cáo ngày gồm những con số nào? Đơn bị hủy có tính không?
13. Xác nhận khách đã chuyển khoản VietQR làm bằng cách nào? Chuyển khoản sát 15 phút thì xử lý sao?
14. Khách không tới lấy đơn tiền mặt thì sao?
15. Khách tắt thông báo, không cập nhật app, hoặc mất mạng: quán muốn xử lý thế nào (câu 12 của phiếu chưa có trả lời)?
16. Lịch sử đơn giữ bao lâu? Đặt lại từ đơn đã hủy có được không?

## Để sau

Ý tưởng ngoài 14 việc. Chưa làm, nhưng một số việc ở trên cần đến chúng:

- Báo đơn đã xong, và trạng thái “Đã lấy” (cần cho việc cộng điểm).
- Giao món theo mã đơn: nhân viên đối chiếu mã đơn khi khách tới lấy.
- Nhân viên xác nhận đã nhận tiền chuyển khoản (nếu quán xác nhận thủ công).
- Thông báo đẩy khi đổi trạng thái đơn.
- Xem tổng tiền trước khi đặt (server báo giá), vì giỏ hiện không cộng tổng.
- Hoàn tiền khi hủy đơn đã chuyển khoản.
- Đặt đơn cho ngày khác.
- Xóa hẳn món khỏi thực đơn (hiện chỉ tạm ẩn).
