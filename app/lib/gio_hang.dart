import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:material_ui/material_ui.dart';

import 'models/gio_hang.dart';

/// Mỗi món trong giỏ từ 1 đến 20 ly (đúng luật quán, `max_quantity` ở `GET /menu`).
const int soLuongToiThieuGio = 1;
const int soLuongToiDaGio = 20;

/// Giỏ tối đa 50 dòng (đúng giới hạn của máy chủ khi đặt đơn).
const int soDongToiDaGio = 50;

/// Kết quả khi thêm một dòng vào giỏ.
enum KetQuaThem {
  /// Món mới, thêm thành dòng mới.
  them,

  /// Đã có dòng cùng món và lựa chọn, đã cộng số lượng.
  gop,

  /// Cộng xong vượt 20 ly nên giữ ở 20.
  catToiDa,

  /// Giỏ đã đủ 50 dòng, không thêm được.
  gioDay,
}

/// Nơi cất giỏ giữa các lần mở app.
abstract class KhoGio {
  Future<String?> doc();
  Future<void> luu(String noiDung);
}

/// Cất giỏ trong kho của máy (cùng nơi với vé đăng nhập). Giỏ không phải bí mật,
/// nhưng dùng lại kho này để khỏi thêm gói mới.
class KhoGioAnToan implements KhoGio {
  KhoGioAnToan([FlutterSecureStorage? kho])
    : _kho = kho ?? const FlutterSecureStorage();

  final FlutterSecureStorage _kho;
  static const _khoa = 'gio_hang';

  @override
  Future<String?> doc() async {
    try {
      return await _kho.read(key: _khoa);
    } catch (_) {
      return null; // kho hỏng: coi như giỏ trống
    }
  }

  @override
  Future<void> luu(String noiDung) => _kho.write(key: _khoa, value: noiDung);
}

/// Kho trong bộ nhớ, dùng cho bài kiểm tra.
class KhoGioBoNho implements KhoGio {
  KhoGioBoNho([this.noiDung]);

  String? noiDung;

  @override
  Future<String?> doc() async => noiDung;

  @override
  Future<void> luu(String moi) async => noiDung = moi;
}

/// Giỏ hàng giữ trong máy. Mỗi dòng lưu: món, size, đá, đường, số lượng (không lưu giá).
/// Giỏ gắn với email đang đăng nhập: đổi tài khoản thì thấy giỏ của tài khoản đó,
/// và giỏ vẫn còn khi hết phiên rồi đăng nhập lại cùng tài khoản.
class GioHangMay extends ChangeNotifier {
  GioHangMay({required this._kho});

  final KhoGio _kho;

  /// Giỏ của từng email.
  Map<String, List<DongGio>> _cacGio = {};
  String _email = '';

  List<DongGio> get cacDong => List.unmodifiable(_cacGio[_email] ?? const []);
  bool get trong => cacDong.isEmpty;

  /// Tổng số ly trong giỏ (để hiện trên nút giỏ).
  int get tongSoLy => cacDong.fold(0, (tong, d) => tong + d.soLuong);

  /// Đọc giỏ đã cất, rồi chọn giỏ của `email`. Gọi một lần trước khi mở app.
  Future<void> khoiDong(String? email) async {
    _cacGio = _giaiMa(await _kho.doc());
    _email = email ?? '';
    notifyListeners();
  }

  /// Đổi sang giỏ của tài khoản khác (đăng nhập, đăng xuất, hết phiên).
  void doiNguoi(String? email) {
    final moi = email ?? '';
    if (moi == _email) return;
    _email = moi;
    notifyListeners();
  }

  /// Thêm một dòng. Cùng món và cùng lựa chọn thì gộp số lượng (tối đa `toiDa`).
  Future<KetQuaThem> them(DongGio dong, {int toiDa = soLuongToiDaGio}) async {
    final cacDong = [...this.cacDong];
    final i = cacDong.indexWhere((d) => d.khoa == dong.khoa);
    final KetQuaThem ketQua;
    if (i >= 0) {
      final tong = cacDong[i].soLuong + dong.soLuong;
      if (tong > toiDa) {
        cacDong[i] = cacDong[i].voiSoLuong(toiDa);
        ketQua = KetQuaThem.catToiDa;
      } else {
        cacDong[i] = cacDong[i].voiSoLuong(tong);
        ketQua = KetQuaThem.gop;
      }
    } else {
      if (cacDong.length >= soDongToiDaGio) return KetQuaThem.gioDay;
      cacDong.add(dong.voiSoLuong(dong.soLuong > toiDa ? toiDa : dong.soLuong));
      ketQua = KetQuaThem.them;
    }
    await _ghi(cacDong);
    return ketQua;
  }

  /// Đổi số lượng một dòng; ngoài khoảng 1 đến 20 thì bỏ qua.
  Future<void> doiSoLuong(String khoa, int soLuong) async {
    if (soLuong < soLuongToiThieuGio || soLuong > soLuongToiDaGio) return;
    final cacDong = [
      for (final d in this.cacDong) d.khoa == khoa ? d.voiSoLuong(soLuong) : d,
    ];
    await _ghi(cacDong);
  }

  Future<void> xoa(String khoa) => _ghi([
    for (final d in cacDong)
      if (d.khoa != khoa) d,
  ]);

  Future<void> xoaHet() => _ghi(const []);

  Future<void> _ghi(List<DongGio> cacDong) async {
    _cacGio = {..._cacGio, _email: cacDong};
    notifyListeners(); // giao diện đổi ngay, rồi mới ghi vào kho
    await _kho.luu(_maHoa());
  }

  String _maHoa() => jsonEncode({
    'v': 1,
    'gio': {
      for (final e in _cacGio.entries)
        if (e.value.isNotEmpty) e.key: [for (final d in e.value) d.toJson()],
    },
  });

  /// Giỏ hỏng hoặc sai dạng thì bỏ phần hỏng, không làm app lỗi.
  static Map<String, List<DongGio>> _giaiMa(String? noiDung) {
    if (noiDung == null) return {};
    try {
      final json = jsonDecode(noiDung);
      final gio = json is Map ? json['gio'] : null;
      if (gio is! Map) return {};
      return {
        for (final e in gio.entries)
          if (e.value is List)
            '${e.key}': [for (final d in e.value as List) ?DongGio.tuJson(d)],
      };
    } catch (_) {
      return {};
    }
  }
}

/// Đưa [GioHangMay] xuống mọi màn: `GioScope.cua(context)`.
class GioScope extends InheritedNotifier<GioHangMay> {
  const GioScope({super.key, required GioHangMay gio, required super.child})
    : super(notifier: gio);

  static GioHangMay cua(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<GioScope>();
    assert(scope != null, 'Thiếu GioScope ở gốc app');
    return scope!.notifier!;
  }
}
