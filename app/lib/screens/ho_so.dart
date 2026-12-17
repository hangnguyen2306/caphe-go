import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../models/thuc_don.dart';
import '../phien.dart';
import '../widgets/nut_chinh.dart';
import 'chi_tiet_mon.dart';
import 'dang_nhap.dart';
import 'gio_hang.dart';
import 'man_chao.dart';
import 'quan_ly_quan.dart';
import 'thanh_phan_mau.dart';
import 'thanh_toan.dart';
import 'theo_doi_don.dart';
import 'thong_bao.dart';

/// Một dòng trong danh sách màn phụ: chữ hiện và nơi mở tới.
typedef _ManPhu = ({String ten, WidgetBuilder moRa});

final List<_ManPhu> _cacManPhu = [
  (ten: ManChao.ten, moRa: (_) => const ManChao()),
  (ten: DangNhap.ten, moRa: (_) => const DangNhap()),
  (
    ten: ChiTietMon.ten,
    moRa: (_) =>
        const ChiTietMon(mon: Mon(id: 5, ten: 'Cà phê đen đá', gia: 25000)),
  ),
  (ten: GioHang.ten, moRa: (_) => const GioHang()),
  (ten: ThanhToan.ten, moRa: (_) => const ThanhToan()),
  // Đơn số 1 có thể không phải của bạn: dùng để thử trạng thái "Không tìm thấy".
  (ten: TheoDoiDon.ten, moRa: (_) => const TheoDoiDon(donId: 1)),
  (ten: ThongBao.ten, moRa: (_) => const ThongBao()),
  (ten: QuanLyQuan.ten, moRa: (_) => const QuanLyQuan()),
  (ten: ThanhPhanMau.ten, moRa: (_) => const ThanhPhanMau()),
];

/// Màn 11. Hồ sơ (tab cuối).
///
/// TẠM THỜI: ở bản chạy thử (debug) có thêm danh sách các màn phụ để bấm thử.
/// Bản phát hành không hiện danh sách này. Bài sau mỗi màn sẽ mở từ đúng chỗ của nó
/// và danh sách này bị xóa.
class HoSo extends StatefulWidget {
  const HoSo({super.key});

  static const ten = 'Hồ sơ';

  @override
  State<HoSo> createState() => _HoSoState();
}

class _HoSoState extends State<HoSo> {
  bool _dangXuLy = false;

  Future<void> _dangXuat() async {
    setState(() => _dangXuLy = true);
    final phien = PhienScope.cua(context);
    try {
      // Xong thì giao diện tự về màn Đăng nhập (phiên đổi).
      await phien.dangXuat();
    } finally {
      if (mounted) setState(() => _dangXuLy = false);
    }
  }

  // Khách thì không cần ghi vai trò; chỉ nhân viên và chủ quán mới hiện.
  String? _tenVaiTro(String? role) => switch (role) {
    'staff' => 'Nhân viên quầy',
    'owner' => 'Chủ quán',
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final phien = PhienScope.cua(context);
    final vaiTro = _tenVaiTro(phien.role);

    return Scaffold(
      appBar: AppBar(title: const Text(HoSo.ten)),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Email đang đăng nhập',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                Text(phien.email ?? '', style: theme.textTheme.titleMedium),
                if (vaiTro != null) ...[
                  const SizedBox(height: 4),
                  Text(vaiTro, style: theme.textTheme.bodyMedium),
                ],
                const SizedBox(height: 16),
                NutChinh(
                  nhan: 'Đăng xuất',
                  kieuPhu: true,
                  dangXuLy: _dangXuLy,
                  onPressed: _dangXuat,
                ),
              ],
            ),
          ),
          if (kDebugMode) ...[
            const Divider(),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: Text(
                'Màn phụ (chỉ hiện ở bản chạy thử)',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            for (final man in _cacManPhu)
              ListTile(
                title: Text(
                  man.ten,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(builder: man.moRa),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
