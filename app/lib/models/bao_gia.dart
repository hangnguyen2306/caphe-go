import '../api/api_loi.dart';

/// Một dòng đã có giá do máy chủ tính (`POST /api/v1/orders/preview`).
class DongGia {
  const DongGia({
    required this.donGia,
    required this.soLuong,
    required this.thanhTien,
  });

  /// Giá một ly, đã gồm phụ thu (đồng).
  final int donGia;
  final int soLuong;
  final int thanhTien;
}

/// Giá của cả giỏ do máy chủ báo. App chỉ hiển thị, không tự cộng trừ.
class BaoGia {
  const BaoGia({
    required this.cacDong,
    required this.tamTinh,
    required this.giam,
    required this.tong,
    this.maGiam,
  });

  /// Cùng thứ tự với các dòng đã gửi lên.
  final List<DongGia> cacDong;
  final int tamTinh;

  /// Số tiền giảm do máy chủ tính.
  final int giam;
  final int tong;

  /// Mã giảm giá đang được áp dụng (viết như trong cơ sở dữ liệu); null nếu không dùng mã.
  final String? maGiam;

  /// Dựng từ phần `data`. `soDongGui` là số dòng đã gửi, để chắc trả lời khớp giỏ.
  factory BaoGia.tuJson(Object? data, {required int soDongGui}) {
    if (data is! Map || data['items'] is! List) throw ApiLoi.traLoiLa;
    final dong = <DongGia>[];
    for (final d in data['items'] as List) {
      if (d is! Map ||
          d['unit_price'] is! int ||
          d['quantity'] is! int ||
          d['line_amount'] is! int) {
        throw ApiLoi.traLoiLa;
      }
      dong.add(
        DongGia(
          donGia: d['unit_price'] as int,
          soLuong: d['quantity'] as int,
          thanhTien: d['line_amount'] as int,
        ),
      );
    }
    if (dong.length != soDongGui ||
        data['subtotal_amount'] is! int ||
        data['discount_amount'] is! int ||
        data['total_amount'] is! int) {
      throw ApiLoi.traLoiLa;
    }
    return BaoGia(
      cacDong: dong,
      tamTinh: data['subtotal_amount'] as int,
      giam: data['discount_amount'] as int,
      tong: data['total_amount'] as int,
      maGiam: data['voucher_code'] is String
          ? data['voucher_code'] as String
          : null,
    );
  }
}
