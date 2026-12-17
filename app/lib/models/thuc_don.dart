import '../api/api_loi.dart';

/// Một món trong thực đơn, đúng các trường `GET /api/v1/menu` trả về.
/// `gia` là số nguyên đồng do máy chủ trả; app chỉ hiển thị.
class Mon {
  const Mon({
    required this.id,
    required this.ten,
    required this.gia,
    this.moTa,
    this.anh,
  });

  final int id;
  final String ten;
  final int gia;
  final String? moTa;

  /// Địa chỉ ảnh; null nghĩa là chưa có ảnh (hiện khối màu thay thế).
  final String? anh;

  factory Mon.tuJson(Object? json) {
    if (json is! Map || json['id'] is! int || json['name'] is! String) {
      throw ApiLoi.traLoiLa;
    }
    if (json['base_price'] is! int) throw ApiLoi.traLoiLa;
    return Mon(
      id: json['id'] as int,
      ten: json['name'] as String,
      gia: json['base_price'] as int,
      moTa: json['description'] is String
          ? json['description'] as String
          : null,
      anh: json['image_url'] is String ? json['image_url'] as String : null,
    );
  }
}

/// Một nhóm món (Cà phê, Trà...) cùng các món đang bán của nhóm.
class Nhom {
  const Nhom({required this.id, required this.ten, required this.cacMon});

  final int id;
  final String ten;
  final List<Mon> cacMon;

  factory Nhom._tuJson(Object? json) {
    if (json is! Map || json['id'] is! int || json['name'] is! String) {
      throw ApiLoi.traLoiLa;
    }
    final mon = json['products'];
    if (mon is! List) throw ApiLoi.traLoiLa;
    return Nhom(
      id: json['id'] as int,
      ten: json['name'] as String,
      cacMon: [for (final m in mon) Mon.tuJson(m)],
    );
  }
}

/// Thực đơn: các nhóm (theo thứ tự của quán) và giờ mở cửa do máy chủ báo.
class ThucDon {
  const ThucDon({required this.cacNhom, this.gioMoCua, this.gioDongCua});

  final List<Nhom> cacNhom;

  /// Dạng "6:30" (đã bỏ số 0 đầu); null nếu máy chủ không trả.
  final String? gioMoCua;
  final String? gioDongCua;

  int get tongSoMon => cacNhom.fold(0, (tong, n) => tong + n.cacMon.length);

  /// Dựng từ phần `data` của `GET /api/v1/menu`. Sai dạng thì ném [ApiLoi.traLoiLa].
  factory ThucDon.tuJson(Object? data) {
    if (data is! Map || data['categories'] is! List) throw ApiLoi.traLoiLa;
    final luat = data['rules'];
    return ThucDon(
      cacNhom: [for (final n in data['categories'] as List) Nhom._tuJson(n)],
      gioMoCua: luat is Map ? _boSoKhongDau(luat['open_time']) : null,
      gioDongCua: luat is Map ? _boSoKhongDau(luat['close_time']) : null,
    );
  }

  /// "06:30" thành "6:30".
  static String? _boSoKhongDau(Object? gio) {
    if (gio is! String || !RegExp(r'^\d{2}:\d{2}$').hasMatch(gio)) return null;
    return gio.startsWith('0') ? gio.substring(1) : gio;
  }
}
