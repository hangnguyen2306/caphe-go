import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Vé đăng nhập và thông tin người dùng, lưu chung một chỗ để ghi cùng lúc.
class DuLieuVe {
  const DuLieuVe({
    required this.accessToken,
    required this.refreshToken,
    required this.email,
    required this.role,
  });

  /// Vé ngắn (15 phút), gửi ở header Authorization.
  final String accessToken;

  /// Vé dài (30 ngày), chỉ dùng để đổi vé mới. Mỗi lần đổi, vé cũ bị thu hồi.
  final String refreshToken;
  final String email;

  /// customer, staff hoặc owner. Chỉ để HIỂN THỊ; máy chủ tự kiểm quyền.
  final String role;

  DuLieuVe voi({
    String? accessToken,
    String? refreshToken,
    String? email,
    String? role,
  }) {
    return DuLieuVe(
      accessToken: accessToken ?? this.accessToken,
      refreshToken: refreshToken ?? this.refreshToken,
      email: email ?? this.email,
      role: role ?? this.role,
    );
  }

  Map<String, dynamic> toJson() => {
    'access_token': accessToken,
    'refresh_token': refreshToken,
    'email': email,
    'role': role,
  };

  /// Null nếu thiếu hoặc sai kiểu bất kỳ trường nào.
  static DuLieuVe? tuJson(Object? json) {
    if (json is! Map) return null;
    final access = json['access_token'];
    final refresh = json['refresh_token'];
    final email = json['email'];
    final role = json['role'];
    if (access is! String || refresh is! String) return null;
    if (email is! String || role is! String) return null;
    return DuLieuVe(
      accessToken: access,
      refreshToken: refresh,
      email: email,
      role: role,
    );
  }
}

/// Nơi cất vé giữa các lần mở app.
abstract class KhoVe {
  Future<DuLieuVe?> doc();
  Future<void> luu(DuLieuVe ve);
  Future<void> xoa();
}

/// Cất vé trong kho khóa của máy (Android Keystore, iOS Keychain),
/// không để ở file thường.
class KhoVeAnToan implements KhoVe {
  KhoVeAnToan([FlutterSecureStorage? kho])
    : _kho = kho ?? const FlutterSecureStorage();

  final FlutterSecureStorage _kho;
  static const _khoa = 'phien_dang_nhap';

  @override
  Future<DuLieuVe?> doc() async {
    try {
      final chuoi = await _kho.read(key: _khoa);
      if (chuoi == null) return null;
      return DuLieuVe.tuJson(jsonDecode(chuoi));
    } catch (_) {
      // Kho hỏng (ví dụ khôi phục từ bản sao lưu nên mất khóa): coi như chưa đăng nhập.
      return null;
    }
  }

  @override
  Future<void> luu(DuLieuVe ve) =>
      _kho.write(key: _khoa, value: jsonEncode(ve.toJson()));

  @override
  Future<void> xoa() async {
    try {
      await _kho.delete(key: _khoa);
    } catch (_) {
      // Xóa không được thì lần mở sau vé vẫn còn; vé đã bị thu hồi ở máy chủ nên không dùng được.
    }
  }
}

/// Kho trong bộ nhớ, dùng cho bài kiểm tra.
class KhoVeBoNho implements KhoVe {
  KhoVeBoNho([this.ve]);

  DuLieuVe? ve;

  @override
  Future<DuLieuVe?> doc() async => ve;

  @override
  Future<void> luu(DuLieuVe moi) async => ve = moi;

  @override
  Future<void> xoa() async => ve = null;
}
