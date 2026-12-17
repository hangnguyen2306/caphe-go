import 'dart:math';

final Random _ngauNhien = Random.secure();

/// Mã yêu cầu dạng uuid (phiên bản 4) cho header `Idempotency-Key` khi đặt đơn.
/// Gửi lại cùng mã thì máy chủ trả lại đơn cũ, không tạo đơn thứ hai.
String taoMaYeuCau() {
  final b = List<int>.generate(16, (_) => _ngauNhien.nextInt(256));
  b[6] = (b[6] & 0x0f) | 0x40; // phiên bản 4
  b[8] = (b[8] & 0x3f) | 0x80; // biến thể RFC 4122
  final hex = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-'
      '${hex.substring(16, 20)}-${hex.substring(20)}';
}
