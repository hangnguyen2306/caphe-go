import 'package:flutter/foundation.dart';

/// Địa chỉ gốc của máy chủ, đọc LÚC BUILD từ biến `API_BASE_URL`:
///
///   flutter run --dart-define-from-file=env/dev.json        (máy ảo Android)
///   flutter build apk --dart-define-from-file=env/prod.json (bản phát hành)
///
/// Các file `env/*.json` được đóng vào app: ai cài app cũng đọc được.
/// Chỉ để địa chỉ công khai ở đó, KHÔNG BAO GIỜ để bí mật (khóa, mật khẩu, token).
const String _apiBaseUrlLucBuild = String.fromEnvironment('API_BASE_URL');

/// Địa chỉ máy ảo Android (10.0.2.2 trỏ về máy tính đang chạy máy ảo), giống `env/dev.json`.
const String _diaChiMayAo = 'http://10.0.2.2:3000/api/v1';

/// Địa chỉ app dùng. Bản debug quên kèm file (ví dụ `flutter test`) thì dùng địa chỉ máy ảo;
/// bản phát hành không có mặc định: thiếu thì [kiemTraCauHinh] báo lỗi và app không gọi máy chủ.
const String apiBaseUrl = _apiBaseUrlLucBuild != ''
    ? _apiBaseUrlLucBuild
    : (kDebugMode ? _diaChiMayAo : '');

/// Kiểm cấu hình lúc mở app. Trả câu báo lỗi tiếng Việt, hoặc null nếu dùng được.
/// Hai tham số chỉ để bài kiểm tra thay.
String? kiemTraCauHinh({
  String diaChi = apiBaseUrl,
  bool banPhatHanh = !kDebugMode,
}) {
  if (diaChi.isEmpty) {
    return 'Bản cài này thiếu địa chỉ máy chủ (API_BASE_URL). '
        'Build lại kèm --dart-define-from-file=env/prod.json sau khi đã điền địa chỉ.';
  }
  final uri = Uri.tryParse(diaChi);
  if (uri == null ||
      !(uri.scheme == 'http' || uri.scheme == 'https') ||
      uri.host.isEmpty) {
    return 'API_BASE_URL phải là địa chỉ http:// hoặc https:// đầy đủ, '
        'ví dụ https://api.ten-mien/api/v1.';
  }
  if (diaChi.endsWith('/')) {
    return 'API_BASE_URL không được kết thúc bằng dấu /.';
  }
  // Chỉ bản debug được gọi http (CLAUDE.md, "Quy ước API").
  if (banPhatHanh && uri.scheme != 'https') {
    return 'Bản phát hành phải dùng https cho API_BASE_URL.';
  }
  return null;
}
