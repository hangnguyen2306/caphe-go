/// Một dòng trong giỏ hàng: món, các lựa chọn và số lượng.
/// Không có giá nào ở đây: tiền do máy chủ tính (xem [xemTruocTien]).
class DongGio {
  const DongGio({
    required this.monId,
    required this.tenMon,
    required this.soLuong,
    this.size,
    this.da,
    this.duong,
  });

  final int monId;

  /// Tên món lúc thêm vào giỏ, để hiện khi chưa tải được giá.
  final String tenMon;
  final int soLuong;

  /// Tên lựa chọn đúng như trong thực đơn; null nếu món không có nhóm đó.
  final String? size;
  final String? da;
  final String? duong;

  /// Hai dòng cùng khóa là cùng một món với cùng lựa chọn, nên gộp số lượng.
  String get khoa => '$monId|${size ?? ''}|${da ?? ''}|${duong ?? ''}';

  /// Các lựa chọn để hiện, ví dụ "Size L · Đá: Ít đá · Đường: 50%".
  String get moTaLuaChon => [
    if (size != null) 'Size $size',
    if (da != null) 'Đá: $da',
    if (duong != null) 'Đường: $duong',
  ].join(' · ');

  DongGio voiSoLuong(int moi) => DongGio(
    monId: monId,
    tenMon: tenMon,
    soLuong: moi,
    size: size,
    da: da,
    duong: duong,
  );

  Map<String, dynamic> toJson() => {
    'mon_id': monId,
    'ten_mon': tenMon,
    'so_luong': soLuong,
    'size': size,
    'da': da,
    'duong': duong,
  };

  /// Null nếu thiếu hoặc sai kiểu (giỏ cũ hỏng thì bỏ dòng đó, không làm hỏng cả giỏ).
  static DongGio? tuJson(Object? json) {
    if (json is! Map) return null;
    final monId = json['mon_id'];
    final ten = json['ten_mon'];
    final soLuong = json['so_luong'];
    if (monId is! int || ten is! String || soLuong is! int || soLuong < 1) {
      return null;
    }
    String? chu(Object? v) => v is String && v.isNotEmpty ? v : null;
    return DongGio(
      monId: monId,
      tenMon: ten,
      soLuong: soLuong,
      size: chu(json['size']),
      da: chu(json['da']),
      duong: chu(json['duong']),
    );
  }
}
