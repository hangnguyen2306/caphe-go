/// Lỗi khi gọi máy chủ. `message` là câu tiếng Việt để hiện cho khách:
/// lấy nguyên từ máy chủ, trừ lỗi mất mạng (do app tự báo).
class ApiLoi implements Exception {
  const ApiLoi({
    required this.statusCode,
    required this.code,
    required this.message,
    this.fields = const {},
    this.retryAfterSeconds,
    this.chiTiet = const {},
  });

  /// Mã HTTP; 0 nghĩa là chưa nhận được trả lời nào.
  final int statusCode;

  /// Mã lỗi tiếng Anh viết hoa, ví dụ OTP_WRONG, UNAUTHENTICATED.
  final String code;
  final String message;

  /// Lỗi theo từng ô, ví dụ {'code': 'Mã gồm đúng 6 chữ số.'}.
  final Map<String, String> fields;
  final int? retryAfterSeconds;

  /// Toàn bộ phần `error` máy chủ trả (ví dụ `products` khi có món hết).
  final Map<String, dynamic> chiTiet;

  /// Mất mạng, quá giờ, hoặc app không được phép gọi địa chỉ này.
  static const maMatMang = 'NETWORK';

  /// Máy chủ trả lời nhưng không đọc được.
  static const maTraLoiLa = 'BAD_RESPONSE';

  static const maChuaDangNhap = 'UNAUTHENTICATED';

  /// Món không có, đang ẩn (tạm hết) hoặc nhóm đã tắt (xem một món).
  static const maMonKhongCo = 'PRODUCT_NOT_FOUND';

  /// Mã giảm giá sai, hết hạn, hết lượt... (xem trước tiền, đặt đơn).
  static const maMaGiamSai = 'VOUCHER_INVALID';

  /// Nhập sai mã giảm giá quá nhiều lần.
  static const maMaGiamQuaNhieu = 'VOUCHER_TOO_MANY';

  /// Có món trong giỏ đã hết hoặc không còn bán.
  static const maMonHet = 'PRODUCT_UNAVAILABLE';

  /// Đơn không có, hoặc không phải của người đang đăng nhập (xem một đơn).
  static const maDonKhongCo = 'ORDER_NOT_FOUND';

  /// Quầy bấm Nhận đơn nhưng người khác đã nhận (hoặc bấm lần hai).
  static const maDaCoNguoiNhan = 'ORDER_ALREADY_ACCEPTED';

  /// Quầy bấm Báo xong nhưng đơn đã báo xong rồi.
  static const maDaBaoXong = 'ORDER_ALREADY_READY';

  /// Đơn đã bị hủy (quầy bấm Nhận đơn hoặc Báo xong).
  static const maDonDaHuy = 'ORDER_CANCELLED';

  bool get laMatMang => code == maMatMang;

  static const ApiLoi matMang = ApiLoi(
    statusCode: 0,
    code: maMatMang,
    message: 'Chưa kết nối được máy chủ',
  );

  static const ApiLoi traLoiLa = ApiLoi(
    statusCode: 0,
    code: maTraLoiLa,
    message: 'Máy chủ trả lời không đọc được, bạn thử lại sau nhé.',
  );

  /// Dựng từ phần `error` trong trả lời của máy chủ.
  factory ApiLoi.tuMayChu(int statusCode, Map<String, dynamic> error) {
    final fields = error['fields'];
    return ApiLoi(
      statusCode: statusCode,
      code: error['code'] is String ? error['code'] as String : 'UNKNOWN',
      message: error['message'] is String
          ? error['message'] as String
          : 'Có lỗi xảy ra, bạn thử lại sau nhé.',
      fields: fields is Map
          ? {
              for (final e in fields.entries)
                if (e.value is String) '${e.key}': e.value as String,
            }
          : const {},
      retryAfterSeconds: error['retry_after_seconds'] is int
          ? error['retry_after_seconds'] as int
          : null,
      chiTiet: error,
    );
  }

  @override
  String toString() => 'ApiLoi($statusCode $code: $message)';
}
