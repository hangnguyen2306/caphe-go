import 'package:material_ui/material_ui.dart';

/// Màn trống: dùng khi chưa có gì để hiện (giỏ trống, chưa có đơn...).
class ManTrong extends StatelessWidget {
  const ManTrong({
    super.key,
    required this.tieuDe,
    this.moTa,
    this.bieuTuong = Icons.inbox_outlined,
    this.hanhDong,
  });

  final String tieuDe;
  final String? moTa;
  final IconData bieuTuong;

  /// Nút bấm dưới chữ, ví dụ "Xem tất cả".
  final Widget? hanhDong;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(bieuTuong, size: 56, color: theme.colorScheme.outline),
            const SizedBox(height: 12),
            Text(
              tieuDe,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
            if (moTa != null) ...[
              const SizedBox(height: 4),
              Text(
                moTa!,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            if (hanhDong != null) ...[const SizedBox(height: 16), hanhDong!],
          ],
        ),
      ),
    );
  }
}
