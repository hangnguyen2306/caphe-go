import 'package:material_ui/material_ui.dart';

import '../widgets/khung_man_tam.dart';

/// Màn 12. Màn quản lý của quán (tạm: chỉ hiện tên màn).
class QuanLyQuan extends StatelessWidget {
  const QuanLyQuan({super.key});

  static const ten = 'Màn quản lý của quán';

  @override
  Widget build(BuildContext context) => const KhungManTam(ten: ten);
}
