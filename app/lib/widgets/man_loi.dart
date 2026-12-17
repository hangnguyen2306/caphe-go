import 'package:material_ui/material_ui.dart';

import 'nut_chinh.dart';

/// Màn lỗi: báo lỗi bằng câu tiếng Việt kèm nút "Thử lại".
/// Mặc định là lỗi mất kết nối theo docs/dac-ta/man-hinh.md.
class ManLoi extends StatelessWidget {
  const ManLoi({
    super.key,
    required this.onThuLai,
    this.thongBao = 'Chưa kết nối được máy chủ',
  });

  final VoidCallback onThuLai;
  final String thongBao;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off, size: 56, color: theme.colorScheme.error),
            const SizedBox(height: 12),
            Text(
              thongBao,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
            const SizedBox(height: 16),
            NutChinh(nhan: 'Thử lại', onPressed: onThuLai),
          ],
        ),
      ),
    );
  }
}
