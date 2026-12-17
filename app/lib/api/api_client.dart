import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../config.dart';
import 'api_loi.dart';
import 'kho_ve.dart';

const Duration _thoiGianCho = Duration(seconds: 15);

/// Cách duy nhất để app gọi máy chủ. Việc chung làm ở đây:
/// - đính vé ngắn vào header `Authorization: Bearer ...` ở mọi lần gọi;
/// - gặp 401 vì vé ngắn hết hạn thì tự đổi vé bằng vé dài rồi gọi lại đúng một lần;
/// - đọc trả lời `{"data": ...}` hoặc `{"error": {...}}`.
class ApiClient {
  ApiClient({
    required this._kho,
    http.Client? httpClient,
    this._baseUrl = apiBaseUrl,
    this.khiHetPhien,
  }) : _http = httpClient ?? http.Client();

  final KhoVe _kho;
  final http.Client _http;
  final String _baseUrl;

  /// Gọi khi không đổi được vé nữa (vé dài sai, hết hạn hay đã thu hồi):
  /// vé trên máy đã bị xóa, khách phải đăng nhập lại bằng mã.
  final void Function()? khiHetPhien;

  DuLieuVe? _ve;
  Future<void>? _dangDoiVe;

  /// Vé hiện có (null nghĩa là chưa đăng nhập).
  DuLieuVe? get ve => _ve;

  /// Địa chỉ gốc của máy chủ, ví dụ "http://10.0.2.2:3000/api/v1".
  String get baseUrl => _baseUrl;

  /// Đổi vé ngay, khi nơi khác biết vé ngắn đã hết hạn (ví dụ kênh báo tin trực tiếp đóng
  /// với mã 4401). Dùng chung cơ chế đổi một lần với các lần gọi gặp 401.
  /// Không đổi được vì vé dài hỏng thì ném [ApiLoi] mã UNAUTHENTICATED (đã báo hết phiên).
  Future<void> doiVe() {
    final hienTai = _ve;
    if (hienTai == null) return Future.error(_hetPhien);
    return _lamMoiVe(hienTai.accessToken);
  }

  /// Đọc vé đã cất từ lần mở trước.
  Future<void> nap() async => _ve = await _kho.doc();

  /// Nhớ vé mới: cất vào kho an toàn rồi dùng ngay.
  Future<void> datVe(DuLieuVe moi) async {
    _ve = moi;
    await _kho.luu(moi);
  }

  Future<void> xoaVe() async {
    _ve = null;
    await _kho.xoa();
  }

  /// Gọi GET. Trả phần `data` của trả lời; lỗi thì ném [ApiLoi].
  Future<dynamic> get(String duongDan, {Map<String, String>? query}) =>
      _goi('GET', duongDan, query: query);

  /// Gọi POST. `dungVe: false` cho các việc chưa có vé hoặc không cần vé
  /// (xin mã, đăng nhập, đổi vé, đăng xuất).
  Future<dynamic> post(
    String duongDan, {
    Object? body,
    Map<String, String>? headers,
    bool dungVe = true,
  }) => _goi('POST', duongDan, body: body, headers: headers, dungVe: dungVe);

  Future<dynamic> _goi(
    String phuongThuc,
    String duongDan, {
    Object? body,
    Map<String, String>? query,
    Map<String, String>? headers,
    bool dungVe = true,
  }) async {
    final veDung = dungVe ? _ve?.accessToken : null;
    var traLoi = await _guiMotLan(
      phuongThuc,
      duongDan,
      body: body,
      query: query,
      headers: headers,
      veNgan: veDung,
    );

    if (veDung != null && traLoi.laChuaDangNhap) {
      // Vé ngắn hết hạn (hoặc bị thu hồi): đổi vé rồi gọi lại, chỉ một lần.
      await _lamMoiVe(veDung);
      traLoi = await _guiMotLan(
        phuongThuc,
        duongDan,
        body: body,
        query: query,
        headers: headers,
        veNgan: _ve?.accessToken,
      );
      if (traLoi.laChuaDangNhap) {
        // Vé vừa đổi mà vẫn bị từ chối (ví dụ tài khoản đã bị xóa): coi như hết phiên.
        await xoaVe();
        khiHetPhien?.call();
        throw _hetPhien;
      }
    }
    return traLoi.layData();
  }

  /// Đổi vé. Nhiều lần gọi cùng gặp 401 thì chỉ đổi MỘT lần và cùng chờ kết quả:
  /// đổi hai lần bằng cùng một vé dài sẽ bị máy chủ coi là bị lộ vé và thu hồi mọi phiên.
  Future<void> _lamMoiVe(String veNganDaDung) {
    final hienTai = _ve;
    if (hienTai == null) return Future.error(_hetPhien);
    // Lần gọi khác đã đổi xong trong lúc ta chờ: dùng vé mới của họ.
    if (hienTai.accessToken != veNganDaDung) return Future.value();
    return _dangDoiVe ??= _doiVeThat(hienTai).whenComplete(() {
      _dangDoiVe = null;
    });
  }

  static const ApiLoi _hetPhien = ApiLoi(
    statusCode: 401,
    code: ApiLoi.maChuaDangNhap,
    message: 'Phiên đăng nhập đã hết hạn, bạn đăng nhập lại nhé.',
  );

  Future<void> _doiVeThat(DuLieuVe cu) async {
    final traLoi = await _guiMotLan(
      'POST',
      '/auth/refresh',
      body: {'refresh_token': cu.refreshToken},
    );
    if (traLoi.thanhCong) {
      final data = traLoi.layData();
      final access = data is Map ? data['access_token'] : null;
      final refresh = data is Map ? data['refresh_token'] : null;
      if (access is! String || refresh is! String) throw ApiLoi.traLoiLa;
      final nguoi = data['user'];
      await datVe(
        cu.voi(
          accessToken: access,
          refreshToken: refresh,
          email: nguoi is Map && nguoi['email'] is String
              ? nguoi['email'] as String
              : null,
          role: nguoi is Map && nguoi['role'] is String
              ? nguoi['role'] as String
              : null,
        ),
      );
      return;
    }
    if (traLoi.statusCode == 401) {
      // Vé dài không dùng được nữa: bỏ vé và báo cho app đưa khách về màn Đăng nhập.
      await xoaVe();
      khiHetPhien?.call();
      throw _hetPhien;
    }
    // Mất mạng, bị giới hạn, máy chủ lỗi...: giữ nguyên vé, lần sau thử lại.
    traLoi.layData();
  }

  Future<_TraLoi> _guiMotLan(
    String phuongThuc,
    String duongDan, {
    Object? body,
    Map<String, String>? query,
    Map<String, String>? headers,
    String? veNgan,
  }) async {
    final diaChi = Uri.parse('$_baseUrl$duongDan')
        .replace(queryParameters: query);
    // Thư viện mạng của Dart không theo thiết lập cleartext của Android,
    // nên phải tự chặn: chỉ bản debug được gọi http.
    if (!kDebugMode && diaChi.scheme != 'https') throw ApiLoi.matMang;

    final yeuCau = http.Request(phuongThuc, diaChi)
      ..headers['Accept'] = 'application/json';
    if (headers != null) yeuCau.headers.addAll(headers);
    if (veNgan != null) yeuCau.headers['Authorization'] = 'Bearer $veNgan';
    if (body != null) {
      yeuCau.headers['Content-Type'] = 'application/json; charset=utf-8';
      yeuCau.body = jsonEncode(body);
    }

    try {
      final phanHoi = await http.Response.fromStream(
        await _http.send(yeuCau).timeout(_thoiGianCho),
      );
      return _TraLoi.tu(phanHoi);
    } on ApiLoi {
      rethrow;
    } catch (loi) {
      // Mất mạng, quá giờ, máy chủ tắt: đều là chưa kết nối được.
      // Ở bản chạy thử ghi lý do thật ra nhật ký để dễ tìm lỗi (không có thông tin đăng nhập).
      if (kDebugMode) debugPrint('ApiClient: $phuongThuc $diaChi lỗi: $loi');
      throw ApiLoi.matMang;
    }
  }
}

/// Một trả lời đã đọc: mã HTTP và phần JSON (nếu đọc được).
class _TraLoi {
  _TraLoi(this.statusCode, this.json);

  factory _TraLoi.tu(http.Response phanHoi) {
    Object? json;
    try {
      json = jsonDecode(utf8.decode(phanHoi.bodyBytes));
    } catch (_) {
      json = null;
    }
    return _TraLoi(phanHoi.statusCode, json);
  }

  final int statusCode;
  final Object? json;

  bool get thanhCong => statusCode >= 200 && statusCode < 300;

  Map<String, dynamic>? get _error {
    final j = json;
    if (j is Map && j['error'] is Map) {
      return Map<String, dynamic>.from(j['error'] as Map);
    }
    return null;
  }

  /// 401 do vé ngắn sai hoặc hết hạn.
  bool get laChuaDangNhap =>
      statusCode == 401 && _error?['code'] == ApiLoi.maChuaDangNhap;

  /// Trả phần `data`, hoặc ném [ApiLoi] nếu là trả lời lỗi.
  dynamic layData() {
    final loi = _error;
    if (loi != null) throw ApiLoi.tuMayChu(statusCode, loi);
    final j = json;
    if (thanhCong && j is Map && j.containsKey('data')) return j['data'];
    throw ApiLoi.traLoiLa;
  }
}
