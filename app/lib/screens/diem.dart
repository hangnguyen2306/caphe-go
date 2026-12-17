import 'package:material_ui/material_ui.dart';

import '../widgets/khung_man_tam.dart';

/// Màn 9. Điểm (tạm: chỉ hiện tên màn).
class Diem extends StatelessWidget {
  const Diem({super.key});

  static const ten = 'Điểm';

  @override
  Widget build(BuildContext context) => const KhungManTam(ten: ten);
}
