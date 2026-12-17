import 'package:material_ui/material_ui.dart';

/// Dòng báo khi làm mới không tới được máy chủ: thông tin bên dưới là của lần trước.
class ThanhChuaCapNhat extends StatelessWidget {
  const ThanhChuaCapNhat({super.key, required this.onThuLai});

  final VoidCallback onThuLai;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final mauChu = theme.colorScheme.onErrorContainer;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
      decoration: BoxDecoration(
        color: theme.colorScheme.errorContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(Icons.cloud_off, color: mauChu, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Chưa cập nhật: chưa kết nối được máy chủ. Đây là thông tin lần trước.',
              style: theme.textTheme.bodyMedium?.copyWith(color: mauChu),
            ),
          ),
          TextButton(onPressed: onThuLai, child: const Text('Thử lại')),
        ],
      ),
    );
  }
}
