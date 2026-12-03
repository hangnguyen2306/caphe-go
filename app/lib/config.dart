/// Địa chỉ gốc của máy chủ. Mặc định dùng cho máy ảo Android
/// (10.0.2.2 trỏ về máy tính đang chạy máy ảo).
///
/// Đổi khi cần: flutter run --dart-define=API_BASE_URL=http://...
const String apiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://10.0.2.2:3000/api/v1',
);
