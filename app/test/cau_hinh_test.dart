// Kiểm cấu hình build của app (API_BASE_URL từ --dart-define-from-file) và màn báo lỗi cấu hình.
import 'dart:convert';
import 'dart:io';

import 'package:ca_phe_go/config.dart';
import 'package:ca_phe_go/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('kiemTraCauHinh', () {
    test('bản debug, địa chỉ máy ảo http: dùng được', () {
      expect(
        kiemTraCauHinh(
          diaChi: 'http://10.0.2.2:3000/api/v1',
          banPhatHanh: false,
        ),
        isNull,
      );
    });

    test('bản phát hành, https: dùng được', () {
      expect(
        kiemTraCauHinh(
          diaChi: 'https://api.example.com/api/v1',
          banPhatHanh: true,
        ),
        isNull,
      );
    });

    test('thiếu địa chỉ (prod.json còn trống): báo cách build lại', () {
      expect(
        kiemTraCauHinh(diaChi: '', banPhatHanh: true),
        contains('--dart-define-from-file=env/prod.json'),
      );
    });

    test('bản phát hành dùng http: từ chối', () {
      expect(
        kiemTraCauHinh(
          diaChi: 'http://api.example.com/api/v1',
          banPhatHanh: true,
        ),
        'Bản phát hành phải dùng https cho API_BASE_URL.',
      );
    });

    test('không phải địa chỉ http(s), hoặc có / ở cuối: báo rõ', () {
      for (final sai in ['10.0.2.2:3000', 'ftp://may/api', 'khong co']) {
        expect(
          kiemTraCauHinh(diaChi: sai, banPhatHanh: false),
          startsWith('API_BASE_URL phải là địa chỉ'),
          reason: sai,
        );
      }
      expect(
        kiemTraCauHinh(
          diaChi: 'http://10.0.2.2:3000/api/v1/',
          banPhatHanh: false,
        ),
        'API_BASE_URL không được kết thúc bằng dấu /.',
      );
    });

    test('chạy bài kiểm tra không kèm file (bản debug): dùng địa chỉ máy ảo, không lỗi', () {
      expect(apiBaseUrl, 'http://10.0.2.2:3000/api/v1');
      expect(kiemTraCauHinh(), isNull);
    });
  });

  group('app/env', () {
    Map<String, dynamic> doc(String ten) =>
        jsonDecode(File('env/$ten').readAsStringSync()) as Map<String, dynamic>;

    test(
      'dev.json: địa chỉ máy ảo Android, qua được kiểm tra của bản debug',
      () {
        final dev = doc('dev.json');
        expect(dev['API_BASE_URL'], 'http://10.0.2.2:3000/api/v1');
        expect(
          kiemTraCauHinh(diaChi: dev['API_BASE_URL'], banPhatHanh: false),
          isNull,
        );
      },
    );

    test('prod.json: còn trống (điền ở bài 7.4) nên bản phát hành báo lỗi', () {
      final prod = doc('prod.json');
      expect(prod['API_BASE_URL'], '');
      expect(
        kiemTraCauHinh(diaChi: prod['API_BASE_URL'], banPhatHanh: true),
        isNotNull,
      );
    });

    test('chỉ có API_BASE_URL, không có biến nào khác (không bí mật)', () {
      for (final ten in ['dev.json', 'prod.json']) {
        expect(doc(ten).keys, ['API_BASE_URL'], reason: ten);
      }
    });
  });

  testWidgets('màn báo lỗi cấu hình: hiện câu lỗi, không tràn ở rộng 360', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360 * 3, 720 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final loi = kiemTraCauHinh(diaChi: '', banPhatHanh: true)!;
    await tester.pumpWidget(ManLoiCauHinh(loi: loi));
    expect(find.text('Bản cài chưa được cấu hình đúng'), findsOneWidget);
    expect(find.text(loi), findsOneWidget);
  });
}
