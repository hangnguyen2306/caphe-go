import 'package:material_ui/material_ui.dart';

/// Màn đang tải: vòng quay kèm một dòng chữ.
class ManDangTai extends StatelessWidget {
  const ManDangTai({super.key, this.thongBao = 'Đang tải…'});

  final String thongBao;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            Text(thongBao, style: Theme.of(context).textTheme.bodyMedium),
          ],
        ),
      ),
    );
  }
}
