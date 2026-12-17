import '../api/api_loi.dart';
import 'thuc_don.dart';

/// Một lựa chọn của món (một size, một mức đá, một mức đường).
/// `phuThu` là số nguyên đồng cộng thêm vào giá; chỉ để HIỂN THỊ.
class LuaChon {
  const LuaChon({required this.id, required this.ten, required this.phuThu});

  final int id;
  final String ten;
  final int phuThu;

  factory LuaChon._tuJson(Object? json) {
    if (json is! Map ||
        json['id'] is! int ||
        json['name'] is! String ||
        json['extra_price'] is! int) {
      throw ApiLoi.traLoiLa;
    }
    return LuaChon(
      id: json['id'] as int,
      ten: json['name'] as String,
      phuThu: json['extra_price'] as int,
    );
  }

  static List<LuaChon> _danhSach(Object? json) {
    if (json is! List) throw ApiLoi.traLoiLa;
    return [for (final c in json) LuaChon._tuJson(c)];
  }
}

/// Một món đầy đủ, đúng các trường `GET /api/v1/menu/{id}` trả về.
class MonChiTiet {
  const MonChiTiet({
    required this.mon,
    required this.tenNhom,
    required this.size,
    required this.da,
    required this.duong,
    required this.soLuongToiThieu,
    required this.soLuongToiDa,
  });

  final Mon mon;
  final String tenNhom;

  /// Mỗi nhóm lựa chọn theo thứ tự của quán; nhóm rỗng nghĩa là món không có lựa chọn đó.
  final List<LuaChon> size;
  final List<LuaChon> da;
  final List<LuaChon> duong;
  final int soLuongToiThieu;
  final int soLuongToiDa;

  /// Dựng từ phần `data` của `GET /api/v1/menu/{id}`. Sai dạng thì ném [ApiLoi.traLoiLa].
  factory MonChiTiet.tuJson(Object? data) {
    if (data is! Map) throw ApiLoi.traLoiLa;
    final nhom = data['category'];
    final tuyChon = data['options'];
    final luat = data['rules'];
    if (nhom is! Map || nhom['name'] is! String) throw ApiLoi.traLoiLa;
    if (tuyChon is! Map) throw ApiLoi.traLoiLa;
    if (luat is! Map ||
        luat['min_quantity'] is! int ||
        luat['max_quantity'] is! int) {
      throw ApiLoi.traLoiLa;
    }
    return MonChiTiet(
      mon: Mon.tuJson(data),
      tenNhom: nhom['name'] as String,
      size: LuaChon._danhSach(tuyChon['size']),
      da: LuaChon._danhSach(tuyChon['ice']),
      duong: LuaChon._danhSach(tuyChon['sugar']),
      soLuongToiThieu: luat['min_quantity'] as int,
      soLuongToiDa: luat['max_quantity'] as int,
    );
  }
}
