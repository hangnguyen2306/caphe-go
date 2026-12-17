import 'package:material_ui/material_ui.dart';

import '../widgets/khung_man_tam.dart';

/// Màn 8. Lịch sử (tạm: chỉ hiện tên màn).
class LichSu extends StatelessWidget {
  const LichSu({super.key});

  static const ten = 'Lịch sử';

  @override
  Widget build(BuildContext context) => const KhungManTam(ten: ten);
}
