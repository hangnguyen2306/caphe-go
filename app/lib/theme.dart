import 'package:material_ui/material_ui.dart';

/// Màu chủ của quán.
const Color mauChu = Color(0xFFC2410C);

ThemeData taoGiaoDien() {
  return ThemeData(
    useMaterial3: true,
    // fromSeed tự pha lại màu, nên đặt primary để nút và giá đúng màu chủ.
    colorScheme: ColorScheme.fromSeed(
      seedColor: mauChu,
    ).copyWith(primary: mauChu, onPrimary: Colors.white),
  );
}
