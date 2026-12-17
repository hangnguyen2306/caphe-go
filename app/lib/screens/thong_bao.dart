import 'package:material_ui/material_ui.dart';

import '../widgets/khung_man_tam.dart';

/// Màn 10. Thông báo (tạm: chỉ hiện tên màn).
class ThongBao extends StatelessWidget {
  const ThongBao({super.key});

  static const ten = 'Thông báo';

  @override
  Widget build(BuildContext context) => const KhungManTam(ten: ten);
}
