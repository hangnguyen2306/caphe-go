import 'package:material_ui/material_ui.dart';

/// Nút chính: rộng hết chiều ngang, màu chủ. `dangXuLy` hiện vòng quay và khóa nút.
class NutChinh extends StatelessWidget {
  const NutChinh({
    super.key,
    required this.nhan,
    required this.onPressed,
    this.dangXuLy = false,
    this.kieuPhu = false,
  });

  final String nhan;
  final VoidCallback? onPressed;
  final bool dangXuLy;

  /// Nút phụ (viền, không tô màu) cho việc không phải việc chính, ví dụ Đăng xuất.
  final bool kieuPhu;

  @override
  Widget build(BuildContext context) {
    final noiDung = dangXuLy
        ? const SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : Text(nhan, maxLines: 1, overflow: TextOverflow.ellipsis);
    final khiBam = dangXuLy ? null : onPressed;

    return SizedBox(
      width: double.infinity,
      child: kieuPhu
          ? OutlinedButton(onPressed: khiBam, child: noiDung)
          : FilledButton(onPressed: khiBam, child: noiDung),
    );
  }
}
