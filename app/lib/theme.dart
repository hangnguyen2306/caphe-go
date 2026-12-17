import 'package:material_ui/material_ui.dart';

// Nơi DUY NHẤT khai báo màu và cỡ chữ của app. Chỗ khác dùng Theme.of(context)
// (colorScheme, textTheme, context.mauQuan), không tự ghi màu hay cỡ chữ.

/// Màu chủ của quán.
const Color mauChu = Color(0xFFC2410C);

// Màu khối thay cho ảnh món (món chưa có ảnh). Mỗi món một màu cố định theo số của món.
const List<Color> _mauAnhMon = [
  Color(0xFF8D5A3B),
  Color(0xFFD7B899),
  Color(0xFFF4A261),
  Color(0xFFE0A84E),
  Color(0xFFB08968),
  Color(0xFFC9A66B),
];

/// Màu khối thay ảnh của món có số `id`.
Color mauAnhCuaMon(int id) => _mauAnhMon[id % _mauAnhMon.length];

// Màu riêng của quán, mỗi chế độ một màu để chữ luôn đủ rõ.
const Color _mauGiaSang = mauChu;
const Color _mauGiaToi = Color(
  0xFFFB923C,
); // mauChu trên nền tối quá tối, dùng cam sáng hơn
const Color _mauThanhCongSang = Color(0xFF15803D);
const Color _mauThanhCongToi = Color(0xFF4ADE80);

// Cỡ chữ của cả app (đơn vị: điểm ảnh logic).
const TextTheme _chuChung = TextTheme(
  headlineSmall: TextStyle(fontSize: 24, fontWeight: FontWeight.w600),
  titleLarge: TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
  titleMedium: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
  titleSmall: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
  bodyLarge: TextStyle(fontSize: 16),
  bodyMedium: TextStyle(fontSize: 14),
  bodySmall: TextStyle(fontSize: 12),
  labelLarge: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
  labelMedium: TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
  labelSmall: TextStyle(fontSize: 11, fontWeight: FontWeight.w500),
);

/// Các màu riêng của quán ngoài bảng màu Material: màu giá và màu thành công.
/// Lấy ra bằng `context.mauQuan`.
@immutable
class MauCuaQuan extends ThemeExtension<MauCuaQuan> {
  const MauCuaQuan({required this.gia, required this.thanhCong});

  final Color gia;
  final Color thanhCong;

  @override
  MauCuaQuan copyWith({Color? gia, Color? thanhCong}) {
    return MauCuaQuan(
      gia: gia ?? this.gia,
      thanhCong: thanhCong ?? this.thanhCong,
    );
  }

  @override
  MauCuaQuan lerp(ThemeExtension<MauCuaQuan>? other, double t) {
    if (other is! MauCuaQuan) return this;
    return MauCuaQuan(
      gia: Color.lerp(gia, other.gia, t)!,
      thanhCong: Color.lerp(thanhCong, other.thanhCong, t)!,
    );
  }
}

extension GiaoDienTienIch on BuildContext {
  MauCuaQuan get mauQuan => Theme.of(this).extension<MauCuaQuan>()!;
}

ThemeData _taoGiaoDien(Brightness doSang) {
  final toi = doSang == Brightness.dark;
  return ThemeData(
    useMaterial3: true,
    // fromSeed tự pha lại màu, nên đặt primary để nút đúng màu chủ ở cả hai chế độ.
    colorScheme: ColorScheme.fromSeed(
      seedColor: mauChu,
      brightness: doSang,
    ).copyWith(primary: mauChu, onPrimary: Colors.white),
    textTheme: _chuChung,
    extensions: [
      MauCuaQuan(
        gia: toi ? _mauGiaToi : _mauGiaSang,
        thanhCong: toi ? _mauThanhCongToi : _mauThanhCongSang,
      ),
    ],
  );
}

/// Giao diện chế độ sáng.
ThemeData giaoDienSang() => _taoGiaoDien(Brightness.light);

/// Giao diện chế độ tối.
ThemeData giaoDienToi() => _taoGiaoDien(Brightness.dark);
