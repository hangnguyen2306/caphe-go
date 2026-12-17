import '../api/api_loi.dart';

/// Các trạng thái đơn của máy chủ (api/db/schema.sql). Chưa có "đã lấy": xem mục "Để sau"
/// của docs/use-case.md.
const String choThanhToan = 'awaiting_payment';
const String choNhan = 'awaiting_accept';
const String dangPha = 'preparing';
const String daXong = 'ready';
const String daHuy = 'cancelled';

/// Các trạng thái mà đơn còn đang làm (chưa hủy, chưa lấy).
const List<String> cacTrangThaiDangLam = [
  choThanhToan,
  choNhan,
  dangPha,
  daXong,
];

/// Tên trạng thái để hiện cho khách.
String tenTrangThai(String trangThai) => switch (trangThai) {
  choThanhToan => 'Chờ thanh toán',
  choNhan => 'Chờ nhận',
  dangPha => 'Đang pha',
  daXong => 'Đã xong, chờ lấy',
  daHuy => 'Đã hủy',
  _ => 'Đang xử lý',
};

/// Cách trả để hiện cho khách.
String tenCachTra(String cachTra) =>
    cachTra == 'vietqr' ? 'Chuyển khoản VietQR' : 'Tiền mặt tại quầy';

String? _chu(Object? v) => v is String && v.isNotEmpty ? v : null;

/// Đơn vừa đặt, đúng các trường máy chủ trả ở việc 8 (chỉ những trường màn cần).
/// Số tiền là của máy chủ; app chỉ hiển thị.
class DonDaDat {
  const DonDaDat({
    required this.id,
    required this.maDon,
    required this.trangThai,
    required this.cachTra,
    required this.tong,
    this.gioLay,
    this.hanThanhToan,
    this.ghiChu,
  });

  final int id;

  /// Mã đơn ngắn để đọc ở quầy, ví dụ "CG7K2M9".
  final String maDon;

  /// awaiting_payment, awaiting_accept...
  final String trangThai;

  /// cash hoặc vietqr.
  final String cachTra;
  final int tong;

  /// Thời điểm dạng ISO do máy chủ trả.
  final String? gioLay;
  final String? hanThanhToan;
  final String? ghiChu;

  factory DonDaDat.tuJson(Object? data) {
    if (data is! Map ||
        data['id'] is! int ||
        data['order_code'] is! String ||
        data['status'] is! String ||
        data['payment_method'] is! String ||
        data['total_amount'] is! int) {
      throw ApiLoi.traLoiLa;
    }
    return DonDaDat(
      id: data['id'] as int,
      maDon: data['order_code'] as String,
      trangThai: data['status'] as String,
      cachTra: data['payment_method'] as String,
      tong: data['total_amount'] as int,
      gioLay: _chu(data['pickup_at']),
      hanThanhToan: _chu(data['payment_deadline_at']),
      ghiChu: _chu(data['note']),
    );
  }
}

/// Một dòng tóm tắt trong danh sách đơn của khách (việc 9).
class DonTomTat {
  const DonTomTat({
    required this.id,
    required this.maDon,
    required this.trangThai,
    required this.gioLay,
  });

  final int id;
  final String maDon;
  final String trangThai;

  /// Giờ lấy dạng ISO do máy chủ trả.
  final String gioLay;

  /// Null nếu thiếu trường (bỏ dòng hỏng, không làm hỏng cả danh sách).
  static DonTomTat? tuJson(Object? json) {
    if (json is! Map ||
        json['id'] is! int ||
        json['order_code'] is! String ||
        json['status'] is! String ||
        json['pickup_at'] is! String) {
      return null;
    }
    return DonTomTat(
      id: json['id'] as int,
      maDon: json['order_code'] as String,
      trangThai: json['status'] as String,
      gioLay: json['pickup_at'] as String,
    );
  }
}

/// Một món trong đơn, đúng như máy chủ đã ghi lúc đặt.
class MonTrongDon {
  const MonTrongDon({
    required this.tenMon,
    required this.soLuong,
    this.size,
    this.da,
    this.duong,
  });

  final String tenMon;
  final int soLuong;
  final String? size;
  final String? da;
  final String? duong;

  /// Giống cách giỏ hàng ghi: "Size L · Đá: Ít đá · Đường: 50%".
  String get moTaLuaChon => [
    if (size != null) 'Size $size',
    if (da != null) 'Đá: $da',
    if (duong != null) 'Đường: $duong',
  ].join(' · ');
}

/// Đơn đầy đủ của việc 10 (`GET /api/v1/orders/{id}`).
class ChiTietDon {
  const ChiTietDon({
    required this.id,
    required this.maDon,
    required this.trangThai,
    required this.cachTra,
    required this.gioLay,
    required this.cacMon,
    required this.tong,
    this.giam = 0,
    this.hanThanhToan,
    this.ghiChu,
    this.lyDoHuy,
  });

  final int id;
  final String maDon;
  final String trangThai;
  final String cachTra;

  /// Giờ lấy dạng ISO.
  final String gioLay;
  final List<MonTrongDon> cacMon;
  final int tong;
  final int giam;
  final String? hanThanhToan;
  final String? ghiChu;

  /// customer (khách hủy) hoặc payment_timeout (quá 15 phút chưa chuyển khoản).
  final String? lyDoHuy;

  /// Bản sao với trạng thái mới (tin từ kênh báo tin chỉ có trạng thái, không có món hay tiền).
  ChiTietDon voiTrangThai(String trangThaiMoi, String? lyDoHuyMoi) =>
      ChiTietDon(
        id: id,
        maDon: maDon,
        trangThai: trangThaiMoi,
        cachTra: cachTra,
        gioLay: gioLay,
        cacMon: cacMon,
        tong: tong,
        giam: giam,
        hanThanhToan: hanThanhToan,
        ghiChu: ghiChu,
        lyDoHuy: lyDoHuyMoi,
      );

  factory ChiTietDon.tuJson(Object? data) {
    if (data is! Map ||
        data['id'] is! int ||
        data['order_code'] is! String ||
        data['status'] is! String ||
        data['payment_method'] is! String ||
        data['pickup_at'] is! String ||
        data['total_amount'] is! int ||
        data['items'] is! List) {
      throw ApiLoi.traLoiLa;
    }
    final cacMon = <MonTrongDon>[];
    for (final m in data['items'] as List) {
      if (m is! Map || m['product_name'] is! String || m['quantity'] is! int) {
        throw ApiLoi.traLoiLa;
      }
      cacMon.add(
        MonTrongDon(
          tenMon: m['product_name'] as String,
          soLuong: m['quantity'] as int,
          size: _chu(m['size_name']),
          da: _chu(m['ice_name']),
          duong: _chu(m['sugar_name']),
        ),
      );
    }
    return ChiTietDon(
      id: data['id'] as int,
      maDon: data['order_code'] as String,
      trangThai: data['status'] as String,
      cachTra: data['payment_method'] as String,
      gioLay: data['pickup_at'] as String,
      cacMon: cacMon,
      tong: data['total_amount'] as int,
      giam: data['discount_amount'] is int ? data['discount_amount'] as int : 0,
      hanThanhToan: _chu(data['payment_deadline_at']),
      ghiChu: _chu(data['note']),
      lyDoHuy: _chu(data['cancel_reason']),
    );
  }
}
