---
description: Bật máy chủ, máy ảo Android và app CàPhê Go, rồi chụp màn hình kiểm tra
argument-hint: "[tên máy ảo, mặc định Pixel_8_API_36]"
disable-model-invocation: true
---

Chạy CàPhê Go trên máy ảo Android (Windows, PowerShell). Tên máy ảo: `$ARGUMENTS`, để trống thì dùng `Pixel_8_API_36`.

Trước mỗi bước, nói một câu bước đó làm gì. Bước nào lỗi thì dừng, dán nguyên thông báo lỗi và đề xuất cách sửa, chờ tôi quyết.

## Các đường dẫn

- Gốc dự án: thư mục chứa `CLAUDE.md`.
- Flutter: `flutter`; nếu không nhận thì `$env:USERPROFILE\develop\flutter\bin\flutter.bat`.
- adb: `$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe`.
- Trình giả lập: `$env:LOCALAPPDATA\Android\Sdk\emulator\emulator.exe`.

## Bước 1: máy chủ

Gọi `http://127.0.0.1:3000/api/v1/health`.

- Trả `{"data":{"status":"ok"}}`: máy chủ đang chạy, giữ nguyên, không mở thêm.
- Không trả lời và cổng 3000 trống: mở cửa sổ PowerShell mới (`Start-Process powershell` với `-NoExit`) chạy `npm.cmd run dev` trong `api/`. Nếu thiếu `api/node_modules` thì hỏi tôi trước khi chạy `npm install`.
- Cổng 3000 bị chương trình khác chiếm: báo cho tôi, không tắt chương trình đó.

## Bước 2: máy ảo

Xem `adb devices`. Chưa có máy ảo nào thì mở bằng `emulator.exe -avd <tên>`, chờ `getprop sys.boot_completed` trả `1` (tối đa 5 phút). Không có máy ảo đúng tên thì liệt kê `emulator.exe -list-avds` và hỏi tôi.

## Bước 3: app

1. Chỉ đóng cửa sổ `flutter run` do lệnh này mở trước đó: tiến trình `powershell.exe` có dòng lệnh chứa `ca-phe-go-flutter-run.log`. Không đóng cửa sổ nào khác.
2. Mở cửa sổ PowerShell mới (`-NoExit`), thư mục `app/`, chạy `flutter run -d <mã thiết bị>` kèm `| Tee-Object -FilePath "$env:TEMP\ca-phe-go-flutter-run.log"`. Xoá file log cũ trước đó (hỏi tôi nếu được yêu cầu quyền).
3. Chờ log hiện `Flutter run key commands` (tối đa 9 phút). Log có `BUILD FAILED` hoặc `Error launching application` thì dừng và báo.

## Bước 4: kiểm tra

Chờ vài giây, chụp màn hình bằng `cmd /c` với `adb exec-out screencap -p` ra `$env:TEMP\ca-phe-go-screen.png`, rồi mở ảnh xem.

## Báo cáo

Nói ngắn gọn: máy chủ, máy ảo, app đang ở trạng thái nào; chân màn hiện chữ gì; có chữ hay nút nào bị tràn; điều gì chưa kiểm tra. Nhắc phím `r`, `R`, `q`.

Không sửa mã, không đổi cài đặt máy ảo, không commit, và để các cửa sổ tiếp tục chạy.
