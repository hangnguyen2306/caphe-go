import 'package:material_ui/material_ui.dart';

import 'phien.dart';
import 'screens/diem.dart';
import 'screens/don_cua_quan.dart';
import 'screens/ho_so.dart';
import 'screens/lich_su.dart';
import 'screens/trang_chu.dart';

/// Một tab ở đáy: màn và nút của nó.
typedef _Tab = ({Widget man, NavigationDestination nut});

/// Nhân viên quầy và chủ quán (đều làm được việc của quầy theo docs/api.md).
bool laNguoiCuaQuan(String? role) => role == 'staff' || role == 'owner';

/// Khung chính của app, tab ở đáy theo vai trò:
/// - Khách: Trang chủ, Lịch sử, Điểm, Hồ sơ.
/// - Nhân viên, chủ quán: Đơn của quán, Hồ sơ.
/// Ẩn tab chỉ để giao diện gọn; máy chủ vẫn kiểm quyền ở từng việc.
class KhungChinh extends StatefulWidget {
  const KhungChinh({super.key});

  @override
  State<KhungChinh> createState() => _KhungChinhState();
}

class _KhungChinhState extends State<KhungChinh> {
  int _tab = 0;

  static const _tabKhach = <_Tab>[
    (
      man: TrangChu(),
      nut: NavigationDestination(
        icon: Icon(Icons.home_outlined),
        selectedIcon: Icon(Icons.home),
        label: TrangChu.ten,
      ),
    ),
    (
      man: LichSu(),
      nut: NavigationDestination(
        icon: Icon(Icons.receipt_long_outlined),
        selectedIcon: Icon(Icons.receipt_long),
        label: LichSu.ten,
      ),
    ),
    (
      man: Diem(),
      nut: NavigationDestination(
        icon: Icon(Icons.stars_outlined),
        selectedIcon: Icon(Icons.stars),
        label: Diem.ten,
      ),
    ),
    _tabHoSo,
  ];

  static const _tabQuay = <_Tab>[
    (
      man: DonCuaQuan(),
      nut: NavigationDestination(
        icon: Icon(Icons.storefront_outlined),
        selectedIcon: Icon(Icons.storefront),
        label: DonCuaQuan.ten,
      ),
    ),
    _tabHoSo,
  ];

  static const _Tab _tabHoSo = (
    man: HoSo(),
    nut: NavigationDestination(
      icon: Icon(Icons.person_outline),
      selectedIcon: Icon(Icons.person),
      label: HoSo.ten,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final cacTab = laNguoiCuaQuan(PhienScope.cua(context).role)
        ? _tabQuay
        : _tabKhach;
    // Vai trò đổi (đăng nhập tài khoản khác) mà số tab ít đi thì về tab đầu.
    final tab = _tab < cacTab.length ? _tab : 0;

    return Scaffold(
      // IndexedStack giữ nguyên trạng thái từng tab khi chuyển qua lại.
      body: IndexedStack(index: tab, children: [for (final t in cacTab) t.man]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: [for (final t in cacTab) t.nut],
      ),
    );
  }
}
