import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import 'api/api_client.dart';
import 'api/api_loi.dart';
import 'api/kho_ve.dart';

/// Phiên đăng nhập của app: ai đang đăng nhập, xin mã, đăng nhập, đăng xuất.
/// Báo cho giao diện khi trạng thái đổi (đăng nhập, đăng xuất, hết phiên).
class Phien extends ChangeNotifier {
  Phien({required KhoVe kho, http.Client? httpClient}) {
    api = ApiClient(
      kho: kho,
      httpClient: httpClient,
      khiHetPhien: _khiHetPhien,
    );
  }

  /// Dùng cho mọi lần gọi máy chủ.
  late final ApiClient api;

  bool get daDangNhap => api.ve != null;
  String? get email => api.ve?.email;

  /// customer, staff hoặc owner; chỉ để hiển thị.
  String? get role => api.ve?.role;

  /// Câu báo ở màn Đăng nhập khi khách bị đưa về đó vì hết phiên. Hiện một lần.
  String? thongBaoHetPhien;

  /// Đọc vé đã cất từ lần mở trước. Gọi một lần trước khi mở app.
  Future<void> khoiDong() async {
    await api.nap();
    notifyListeners();
  }

  void _khiHetPhien() {
    thongBaoHetPhien = 'Phiên đăng nhập đã hết hạn, bạn đăng nhập lại nhé.';
    notifyListeners();
  }

  void xoaThongBaoHetPhien() {
    thongBaoHetPhien = null;
  }

  /// Xin mã 6 số qua email. Trả câu của máy chủ, ví dụ "Nếu email hợp lệ, mã đã được gửi.".
  Future<String> guiMa(String email) async {
    final data = await api.post(
      '/auth/otp',
      body: {'email': email},
      dungVe: false,
    );
    return data is Map && data['message'] is String
        ? data['message'] as String
        : 'Mã đã được gửi.';
  }

  /// Đăng nhập bằng mã. Thành công thì cất vé vào kho an toàn rồi báo giao diện.
  Future<void> dangNhap(String email, String ma) async {
    final data = await api.post(
      '/auth/login',
      body: {'email': email, 'code': ma},
      dungVe: false,
    );
    final nguoi = data is Map ? data['user'] : null;
    final access = data is Map ? data['access_token'] : null;
    final refresh = data is Map ? data['refresh_token'] : null;
    if (access is! String ||
        refresh is! String ||
        nguoi is! Map ||
        nguoi['email'] is! String ||
        nguoi['role'] is! String) {
      throw ApiLoi.traLoiLa;
    }
    await api.datVe(
      DuLieuVe(
        accessToken: access,
        refreshToken: refresh,
        email: nguoi['email'] as String,
        role: nguoi['role'] as String,
      ),
    );
    thongBaoHetPhien = null;
    notifyListeners();
  }

  /// Đăng xuất: báo máy chủ thu hồi vé dài rồi xóa vé trên máy.
  /// Máy chủ không trả lời được thì vẫn đăng xuất trên máy này.
  Future<void> dangXuat() async {
    final refresh = api.ve?.refreshToken;
    if (refresh != null) {
      try {
        await api.post(
          '/auth/logout',
          body: {'refresh_token': refresh},
          dungVe: false,
        );
      } on ApiLoi {
        // Bỏ qua: xóa vé ở máy là đủ để app không dùng nữa.
      }
    }
    await api.xoaVe();
    thongBaoHetPhien = null;
    notifyListeners();
  }
}

/// Đưa [Phien] xuống mọi màn: `PhienScope.cua(context)`.
class PhienScope extends InheritedNotifier<Phien> {
  const PhienScope({super.key, required Phien phien, required super.child})
    : super(notifier: phien);

  static Phien cua(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<PhienScope>();
    assert(scope != null, 'Thiếu PhienScope ở gốc app');
    return scope!.notifier!;
  }
}
