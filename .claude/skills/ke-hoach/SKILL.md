---
name: ke-hoach
description: Lập kế hoạch bằng lời dễ hiểu rồi dừng chờ duyệt, chưa sửa file nào. Dùng khi người dùng nói "trình kế hoạch", "viết kế hoạch", "lên kế hoạch", "chờ tôi duyệt", "đừng sửa gì" trước một thay đổi trong dự án.
---

# Lập kế hoạch chờ duyệt

Người đọc có thể chưa biết lập trình. Mục tiêu là họ hiểu đủ để duyệt hoặc đổi ý.

## Trước khi viết

- Đọc `CLAUDE.md` và những file sẽ bị đụng tới. Chỉ đọc: không tạo, sửa, xoá file, không cài gói, không bật máy chủ hay app.
- Kiểm tra app hiện đang làm việc đó thế nào.
- Việc định làm trái “Điều cấm” trong `CLAUDE.md` (ví dụ sửa `app/android/`, thêm gói) thì ghi rõ ở mục “Cần bạn quyết”.

## Khuôn trả lời

1. **Hiện giờ**: hai, ba câu app đang làm gì.
2. **File bị đụng tới**: bảng gồm tên file, một câu file đó lo việc gì, ghi “mới” nếu chưa có.
3. **Các bước**: bảng gồm bước, làm gì (một câu), sau bước đó sẽ thấy gì trên điện thoại. Bước không thấy được thì nói thẳng và nêu cách kiểm tra.
4. **Không nằm trong lần này**: những gì dễ tưởng là có nhưng không làm.
5. **Cần bạn quyết**: mỗi câu hỏi kèm một đề xuất. Điều tự thêm ngoài yêu cầu cũng ghi ở đây.

## Cách viết

- Viết tiếng Việt, câu ngắn. Từ chuyên môn bắt buộc dùng thì giải thích ngay trong ngoặc.
- Điều chưa chắc thì ghi là chưa chắc, không đoán.

## Kết thúc

Nói rõ chưa sửa file nào, rồi **dừng lại chờ duyệt**. Chỉ làm khi người dùng đồng ý, và chỉ làm đúng kế hoạch đã duyệt. Nếu đang có nhiều kế hoạch chờ, hỏi lời đồng ý áp dụng cho kế hoạch nào.
