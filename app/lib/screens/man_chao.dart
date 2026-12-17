import 'package:material_ui/material_ui.dart';

import '../widgets/khung_man_tam.dart';

/// Màn 1. Màn chào (tạm: chỉ hiện tên màn).
class ManChao extends StatelessWidget {
  const ManChao({super.key});

  static const ten = 'Màn chào';

  @override
  Widget build(BuildContext context) => const KhungManTam(ten: ten);
}
