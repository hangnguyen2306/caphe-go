import 'package:material_ui/material_ui.dart';

import 'api/kho_ve.dart';
import 'config.dart';
import 'gio_hang.dart';
import 'khung_chinh.dart';
import 'phien.dart';
import 'screens/dang_nhap.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Cấu hình build sai (thiếu API_BASE_URL, bản phát hành dùng http...): báo rõ, không gọi máy chủ.
  final loiCauHinh = kiemTraCauHinh();
  if (loiCauHinh != null) {
    runApp(ManLoiCauHinh(loi: loiCauHinh));
    return;
  }
  final phien = Phien(kho: KhoVeAnToan());
  // Đọc vé đã cất để biết mở thẳng Trang chủ hay vào màn Đăng nhập.
  await phien.khoiDong();
  // Giỏ hàng giữ trong máy, gắn với email đang đăng nhập.
  final gio = GioHangMay(kho: KhoGioAnToan());
  await gio.khoiDong(phien.email);
  runApp(MyApp(phien: phien, gio: gio));
}

class MyApp extends StatefulWidget {
  const MyApp({super.key, required this.phien, required this.gio});

  final Phien phien;
  final GioHangMay gio;

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  final _dieuHuong = GlobalKey<NavigatorState>();

  @override
  void initState() {
    super.initState();
    widget.phien.addListener(_khiPhienDoi);
  }

  @override
  void dispose() {
    widget.phien.removeListener(_khiPhienDoi);
    super.dispose();
  }

  // Đăng xuất hay hết phiên: đóng các màn đang mở chồng lên để lộ màn Đăng nhập.
  void _khiPhienDoi() {
    // Đổi tài khoản thì chuyển sang giỏ của tài khoản đó.
    widget.gio.doiNguoi(widget.phien.email);
    if (!widget.phien.daDangNhap) {
      _dieuHuong.currentState?.popUntil((route) => route.isFirst);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PhienScope(
      phien: widget.phien,
      child: GioScope(
        gio: widget.gio,
        child: MaterialApp(
          navigatorKey: _dieuHuong,
          title: 'CàPhê Go',
          debugShowCheckedModeBanner: false,
          theme: giaoDienSang(),
          darkTheme: giaoDienToi(),
          // Theo cài đặt sáng/tối của điện thoại.
          themeMode: ThemeMode.system,
          home: const _CongVao(),
        ),
      ),
    );
  }
}

/// Màn báo bản cài bị build sai cấu hình (xem `env/README.md`). Không có nút nào: phải build lại.
class ManLoiCauHinh extends StatelessWidget {
  const ManLoiCauHinh({super.key, required this.loi});

  final String loi;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CàPhê Go',
      debugShowCheckedModeBanner: false,
      theme: giaoDienSang(),
      darkTheme: giaoDienToi(),
      themeMode: ThemeMode.system,
      home: Builder(
        builder: (context) {
          final theme = Theme.of(context);
          return Scaffold(
            body: SafeArea(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.settings_outlined,
                        size: 56,
                        color: theme.colorScheme.error,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Bản cài chưa được cấu hình đúng',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        loi,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Cổng vào: đã đăng nhập thì Trang chủ, chưa thì màn Đăng nhập.
class _CongVao extends StatelessWidget {
  const _CongVao();

  @override
  Widget build(BuildContext context) {
    final phien = PhienScope.cua(context);
    return phien.daDangNhap ? const KhungChinh() : const DangNhap();
  }
}
