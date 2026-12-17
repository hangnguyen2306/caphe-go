// Kiểm tra lớp gọi máy chủ bằng máy chủ giả (không cần mạng, không cần cơ sở dữ liệu).
// Trọng tâm: đính vé, tự đổi vé khi vé ngắn hết hạn, và KHÔNG đổi hai lần bằng cùng một vé dài.
import 'dart:convert';

import 'package:ca_phe_go/api/api_client.dart';
import 'package:ca_phe_go/api/api_loi.dart';
import 'package:ca_phe_go/api/kho_ve.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

http.Response _json(int status, Object body) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

http.Response _loi(int status, String code, String message, [Map? extra]) =>
    _json(status, {
      'error': {'code': code, 'message': message, ...?extra},
    });

const _veCu = DuLieuVe(
  accessToken: 'ngan-cu',
  refreshToken: 'dai-cu',
  email: 'lan@example.com',
  role: 'customer',
);

void main() {
  late KhoVeBoNho kho;
  late List<http.BaseRequest> nhatKy;
  late int soLanDoiVe;
  late bool hetPhienDuocBao;

  /// Máy chủ giả: /orders chỉ nhận vé ngắn "ngan-moi"; /auth/refresh nhận vé dài "dai-cu".
  ApiClient taoClient(
    Future<http.Response> Function(http.Request) xuLy, {
    DuLieuVe? ve = _veCu,
  }) {
    kho = KhoVeBoNho(ve);
    nhatKy = [];
    soLanDoiVe = 0;
    hetPhienDuocBao = false;
    return ApiClient(
      kho: kho,
      baseUrl: 'http://may-chu-gia/api/v1',
      httpClient: MockClient((request) {
        nhatKy.add(request);
        return xuLy(request);
      }),
      khiHetPhien: () => hetPhienDuocBao = true,
    );
  }

  Future<http.Response> mayChuBinhThuong(http.Request r) async {
    if (r.url.path.endsWith('/auth/refresh')) {
      soLanDoiVe++;
      await Future<void>.delayed(const Duration(milliseconds: 20));
      if (jsonDecode(r.body)['refresh_token'] != 'dai-cu') {
        return _loi(401, 'REFRESH_INVALID', 'Vé đã bị thu hồi.');
      }
      return _json(200, {
        'data': {
          'access_token': 'ngan-moi',
          'refresh_token': 'dai-moi',
          'expires_in': 900,
          'user': {'id': 3, 'email': 'lan@example.com', 'role': 'customer'},
        },
      });
    }
    if (r.headers['Authorization'] == 'Bearer ngan-moi') {
      return _json(200, {
        'data': ['don-1'],
      });
    }
    return _loi(401, 'UNAUTHENTICATED', 'Bạn cần đăng nhập lại.');
  }

  test('mọi lần gọi đều đính vé ngắn vào header Authorization', () async {
    final api = taoClient((r) async => _json(200, {'data': {}}));
    await api.nap();
    await api.get('/orders');
    expect(nhatKy.single.headers['Authorization'], 'Bearer ngan-cu');
  });

  test('xin mã và đăng nhập không đính vé', () async {
    final api = taoClient((r) async => _json(200, {'data': {}}));
    await api.nap();
    await api.post('/auth/otp', body: {'email': 'a@b.c'}, dungVe: false);
    expect(nhatKy.single.headers.containsKey('Authorization'), isFalse);
  });

  test('vé ngắn hết hạn: tự đổi vé, gọi lại, cất vé mới', () async {
    final api = taoClient(mayChuBinhThuong);
    await api.nap();

    final kq = await api.get('/orders');

    expect(kq, ['don-1']);
    expect(soLanDoiVe, 1);
    // Thứ tự: gọi (401) → đổi vé → gọi lại bằng vé mới.
    expect(nhatKy.map((r) => r.url.path).toList(), [
      '/api/v1/orders',
      '/api/v1/auth/refresh',
      '/api/v1/orders',
    ]);
    expect(nhatKy.last.headers['Authorization'], 'Bearer ngan-moi');
    expect(kho.ve?.accessToken, 'ngan-moi');
    expect(kho.ve?.refreshToken, 'dai-moi');
    expect(api.ve?.refreshToken, 'dai-moi');
  });

  test(
    'nhiều lần gọi cùng gặp 401: chỉ đổi vé MỘT lần, tất cả đều thành công',
    () async {
      final api = taoClient(mayChuBinhThuong);
      await api.nap();

      final kq = await Future.wait([
        api.get('/orders'),
        api.get('/orders'),
        api.get('/orders'),
      ]);

      expect(kq, everyElement(['don-1']));
      // Đổi hai lần bằng cùng một vé dài là dấu hiệu bị lộ vé: máy chủ sẽ thu hồi mọi phiên.
      expect(soLanDoiVe, 1);
    },
  );

  test(
    'vé dài bị từ chối: xóa vé, báo hết phiên, ném UNAUTHENTICATED',
    () async {
      final api = taoClient((r) async {
        if (r.url.path.endsWith('/auth/refresh')) {
          return _loi(401, 'REFRESH_INVALID', 'Vé đã bị thu hồi.');
        }
        return _loi(401, 'UNAUTHENTICATED', 'Bạn cần đăng nhập lại.');
      });
      await api.nap();

      await expectLater(
        api.get('/orders'),
        throwsA(
          isA<ApiLoi>().having((e) => e.code, 'code', ApiLoi.maChuaDangNhap),
        ),
      );

      expect(hetPhienDuocBao, isTrue);
      expect(api.ve, isNull);
      expect(kho.ve, isNull);
    },
  );

  test(
    'mất mạng lúc đổi vé: báo mất mạng và GIỮ vé, không đăng xuất',
    () async {
      final api = taoClient((r) async {
        if (r.url.path.endsWith('/auth/refresh')) throw Exception('mất mạng');
        return _loi(401, 'UNAUTHENTICATED', 'Bạn cần đăng nhập lại.');
      });
      await api.nap();

      await expectLater(
        api.get('/orders'),
        throwsA(isA<ApiLoi>().having((e) => e.laMatMang, 'laMatMang', isTrue)),
      );

      expect(hetPhienDuocBao, isFalse);
      expect(api.ve?.refreshToken, 'dai-cu');
      expect(kho.ve?.refreshToken, 'dai-cu');
    },
  );

  test(
    'chưa đăng nhập mà gặp 401: không đổi vé, ném lỗi của máy chủ',
    () async {
      final api = taoClient(mayChuBinhThuong, ve: null);
      await api.nap();

      await expectLater(
        api.get('/orders'),
        throwsA(
          isA<ApiLoi>().having((e) => e.code, 'code', ApiLoi.maChuaDangNhap),
        ),
      );
      expect(soLanDoiVe, 0);
    },
  );

  test(
    'lỗi của máy chủ: giữ nguyên câu tiếng Việt, mã lỗi và lỗi theo ô',
    () async {
      final api = taoClient(
        (r) async => _loi(400, 'VALIDATION_FAILED', 'Dữ liệu chưa đúng.', {
          'fields': {'code': 'Mã gồm đúng 6 chữ số.'},
        }),
      );
      await api.nap();

      await expectLater(
        api.post('/auth/login', body: {}, dungVe: false),
        throwsA(
          isA<ApiLoi>()
              .having((e) => e.message, 'message', 'Dữ liệu chưa đúng.')
              .having(
                (e) => e.fields['code'],
                'fields.code',
                'Mã gồm đúng 6 chữ số.',
              )
              .having((e) => e.statusCode, 'statusCode', 400),
        ),
      );
    },
  );

  test('máy chủ tắt: báo "Chưa kết nối được máy chủ"', () async {
    final api = taoClient((r) async => throw Exception('không nối được'));
    await api.nap();

    await expectLater(
      api.get('/health'),
      throwsA(
        isA<ApiLoi>().having(
          (e) => e.message,
          'message',
          'Chưa kết nối được máy chủ',
        ),
      ),
    );
  });
}
