// Kiểm tra màn Giỏ hàng với máy chủ giả. Trọng tâm: mọi số tiền (giá dòng, số tiền giảm, tổng)
// lấy từ trả lời của máy chủ, app không tự tính. Khung màn 360 × 720.
import 'dart:async';
import 'dart:convert';

import 'package:ca_phe_go/api/kho_ve.dart';
import 'package:ca_phe_go/gio_hang.dart';
import 'package:ca_phe_go/models/gio_hang.dart';
import 'package:ca_phe_go/phien.dart';
import 'package:ca_phe_go/screens/gio_hang.dart';
import 'package:ca_phe_go/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

http.Response _json(int status, Object body) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

http.Response _loi(
  int status,
  String code,
  String message, [
  Map<String, dynamic>? them,
]) => _json(status, {
  'error': {'code': code, 'message': message, ...?them},
});

const _ca = DongGio(
  monId: 4,
  tenMon: 'Cà phê sữa đá',
  soLuong: 2,
  size: 'L',
  da: 'Ít đá',
  duong: '50%',
);
const _tra = DongGio(
  monId: 8,
  tenMon: 'Trà đào cam sả',
  soLuong: 1,
  size: 'M',
  da: 'Bình thường',
  duong: '100%',
);

// Số giảm của máy chủ giả CỐ Ý là số lạ: nếu app tự tính thì sẽ không ra đúng số này.
const _soGiamCuaMayChu = 12345;

void main() {
  late List<Map<String, dynamic>> cacYeuCau; // thân các lần hỏi giá
  late GioHangMay gio;

  /// Máy chủ giả của việc 8a: giá 29.000 đ mỗi ly (L thêm 10.000 đ).
  /// Mã: GIAM20K áp được; HETHAN, SAI, NHIEU báo lỗi.
  http.Response baoGia(Map<String, dynamic> body, {bool maConDung = true}) {
    final items = (body['items'] as List).cast<Map<String, dynamic>>();
    final dong = [
      for (final i in items)
        {
          'product_id': i['product_id'],
          'product_name': 'Món ${i['product_id']}',
          'size_name': i['size'],
          'ice_name': i['ice'],
          'sugar_name': i['sugar'],
          'unit_price': 29000 + (i['size'] == 'L' ? 10000 : 0),
          'quantity': i['quantity'],
          'line_amount':
              (29000 + (i['size'] == 'L' ? 10000 : 0)) * (i['quantity'] as int),
        },
    ];
    final tamTinh = dong.fold<int>(0, (t, d) => t + (d['line_amount'] as int));
    final ma = body['voucher_code'] as String?;
    if (ma != null) {
      switch (ma.toUpperCase()) {
        case 'GIAM20K' when maConDung:
          return _json(200, {
            'data': {
              'items': dong,
              'voucher_code': 'GIAM20K',
              'subtotal_amount': tamTinh,
              'discount_amount': _soGiamCuaMayChu,
              'total_amount': tamTinh - _soGiamCuaMayChu,
            },
          });
        case 'GIAM20K':
        case 'HETHAN':
          return _loi(409, 'VOUCHER_INVALID', 'Mã giảm giá đã hết hạn.');
        case 'NHIEU':
          return _loi(
            429,
            'VOUCHER_TOO_MANY',
            'Bạn nhập sai mã giảm giá quá nhiều lần. Hãy thử lại sau 15 phút.',
            {'retry_after_seconds': 899},
          );
        default:
          return _loi(409, 'VOUCHER_INVALID', 'Mã giảm giá không đúng.');
      }
    }
    return _json(200, {
      'data': {
        'items': dong,
        'voucher_code': null,
        'subtotal_amount': tamTinh,
        'discount_amount': 0,
        'total_amount': tamTinh,
      },
    });
  }

  Future<void> moMan(
    WidgetTester tester, {
    List<DongGio> cacDong = const [_ca],
    Future<http.Response> Function(http.Request r)? xuLy,
  }) async {
    tester.view.physicalSize = const Size(360 * 3, 720 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    cacYeuCau = [];
    final phien = Phien(
      kho: KhoVeBoNho(),
      httpClient: MockClient((r) async {
        final body = jsonDecode(r.body) as Map<String, dynamic>;
        cacYeuCau.add(body);
        return xuLy != null ? xuLy(r) : baoGia(body);
      }),
    );
    gio = GioHangMay(kho: KhoGioBoNho());
    await gio.khoiDong('lan@example.com');
    for (final d in cacDong) {
      await gio.them(d);
    }
    await tester.pumpWidget(
      PhienScope(
        phien: phien,
        child: GioScope(
          gio: gio,
          child: MaterialApp(
            theme: giaoDienSang(),
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(builder: (_) => const GioHang()),
                  ),
                  child: const Text('mo-gio'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('mo-gio'));
    await tester.pumpAndSettle();
  }

  // Đổi số lượng xong chờ hết thời gian gộp lần bấm rồi mới có giá mới.
  Future<void> choTinhGia(WidgetTester tester) async {
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'giỏ trống: hiện "Giỏ hàng trống" và nút Xem thực đơn (bấm thì về màn trước); không hỏi giá',
    (tester) async {
      await moMan(tester, cacDong: const []);

      expect(find.text('Giỏ hàng trống'), findsOneWidget);
      expect(find.text('Xem thực đơn'), findsOneWidget);
      expect(find.textContaining('Thanh toán'), findsNothing);
      expect(cacYeuCau, isEmpty, reason: 'giỏ trống thì không gọi máy chủ');

      await tester.tap(find.text('Xem thực đơn'));
      await tester.pumpAndSettle();
      expect(find.text('Giỏ hàng trống'), findsNothing);
      expect(find.text('mo-gio'), findsOneWidget);
    },
  );

  testWidgets(
    'có món: hiện món kèm size, đá, đường, số lượng; giá và tổng lấy từ máy chủ; có giá thì nút Thanh toán bấm được',
    (tester) async {
      await moMan(tester, cacDong: const [_ca, _tra]);

      expect(find.text('Cà phê sữa đá'), findsOneWidget);
      expect(find.text('Size L · Đá: Ít đá · Đường: 50%'), findsOneWidget);
      expect(find.text('Trà đào cam sả'), findsOneWidget);
      expect(
        find.text('Size M · Đá: Bình thường · Đường: 100%'),
        findsOneWidget,
      );
      // Giá từng dòng: 2 ly L = 2 × 39.000; 1 ly M = 29.000. Do máy chủ giả báo.
      expect(find.text('78.000 đ'), findsOneWidget);
      expect(find.text('29.000 đ'), findsWidgets);
      expect(find.text('Tạm tính'), findsOneWidget);
      expect(find.text('Tổng cộng'), findsOneWidget);
      expect(
        find.text('107.000 đ'),
        findsNWidgets(2),
      ); // tạm tính và tổng (chưa có mã)
      expect(find.textContaining('Giảm giá ('), findsNothing);

      final nut = tester.widget<FilledButton>(
        find.ancestor(
          of: find.text('Thanh toán'),
          matching: find.byType(FilledButton),
        ),
      );
      expect(nut.onPressed, isNotNull);
      expect(find.textContaining('Sắp có'), findsNothing);

      // App gửi món, size, đá, đường, số lượng; KHÔNG gửi giá nào.
      expect(cacYeuCau, hasLength(1));
      expect(cacYeuCau.single['items'][0], {
        'product_id': 4,
        'size': 'L',
        'ice': 'Ít đá',
        'sugar': '50%',
        'quantity': 2,
      });
      expect(jsonEncode(cacYeuCau.single).contains('price'), isFalse);
      expect(cacYeuCau.single.containsKey('voucher_code'), isFalse);
    },
  );

  testWidgets(
    'đổi số lượng 1–20: nút − mờ ở 1, + mờ ở 20; bấm xong giá được hỏi lại và đổi theo máy chủ',
    (tester) async {
      await moMan(tester, cacDong: [_tra]);
      IconButton tru() => tester.widget<IconButton>(
        find.widgetWithIcon(IconButton, Icons.remove),
      );
      IconButton cong() =>
          tester.widget<IconButton>(find.widgetWithIcon(IconButton, Icons.add));
      expect(tru().onPressed, isNull, reason: 'đang ở 1');
      expect(find.text('29.000 đ'), findsWidgets);

      await tester.tap(find.byIcon(Icons.add));
      await choTinhGia(tester);
      expect(find.text('2'), findsOneWidget);
      expect(find.text('58.000 đ'), findsWidgets);
      expect(cacYeuCau.last['items'][0]['quantity'], 2);
      expect(tru().onPressed, isNotNull);

      // Lên tới 20 thì nút + mờ.
      await gio.doiSoLuong(gio.cacDong.single.khoa, 20);
      await choTinhGia(tester);
      expect(cong().onPressed, isNull);
      expect(find.text('580.000 đ'), findsWidgets);
    },
  );

  testWidgets('bấm liên tục: gộp lại, chỉ hỏi giá một lần', (tester) async {
    await moMan(tester, cacDong: [_tra]);
    final truoc = cacYeuCau.length;

    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byIcon(Icons.add));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await choTinhGia(tester);

    expect(cacYeuCau.length, truoc + 1);
    expect(cacYeuCau.last['items'][0]['quantity'], 4);
  });

  testWidgets(
    'xóa món: dòng biến mất, giá tính lại; xóa hết thì hiện giỏ trống',
    (tester) async {
      await moMan(tester, cacDong: const [_ca, _tra]);

      await tester.tap(find.byTooltip('Xóa Cà phê sữa đá khỏi giỏ'));
      await choTinhGia(tester);
      expect(find.text('Cà phê sữa đá'), findsNothing);
      expect(find.text('Trà đào cam sả'), findsOneWidget);
      expect(cacYeuCau.last['items'], hasLength(1));
      expect(find.text('29.000 đ'), findsWidgets);
      expect(gio.cacDong, hasLength(1));

      final soLan = cacYeuCau.length;
      await tester.tap(find.byTooltip('Xóa Trà đào cam sả khỏi giỏ'));
      await tester.pumpAndSettle();
      expect(find.text('Giỏ hàng trống'), findsOneWidget);
      expect(find.text('Xem thực đơn'), findsOneWidget);
      expect(
        cacYeuCau.length,
        soLan,
        reason: 'giỏ trống thì không gọi máy chủ',
      );
    },
  );

  testWidgets(
    'mã đúng: số tiền giảm và tổng là số của MÁY CHỦ, app không tự tính',
    (tester) async {
      await moMan(tester, cacDong: [_ca]); // tạm tính 78.000
      await tester.enterText(find.byType(TextField), 'giam20k');
      await tester.tap(find.text('Áp dụng'));
      await tester.pumpAndSettle();

      // 12.345 là số máy chủ giả trả (không phải 20.000 như tên mã), nên không thể là app tự tính.
      expect(find.text('Mã GIAM20K: −12.345 đ'), findsOneWidget);
      expect(find.text('Giảm giá (GIAM20K)'), findsOneWidget);
      expect(find.text('−12.345 đ'), findsOneWidget);
      expect(
        find.text('65.655 đ'),
        findsOneWidget,
      ); // tổng 78.000 − 12.345 do máy chủ tính
      expect(cacYeuCau.last['voucher_code'], 'giam20k');
      expect(
        find.text('Mã giảm giá'),
        findsNothing,
        reason: 'đã áp mã thì ẩn ô nhập',
      );
    },
  );

  testWidgets(
    'mã sai: câu tiếng Việt của máy chủ hiện dưới ô, giữ chữ đã nhập, không giảm',
    (tester) async {
      await moMan(tester, cacDong: [_ca]);
      await tester.enterText(find.byType(TextField), 'SAI');
      await tester.tap(find.text('Áp dụng'));
      await tester.pumpAndSettle();

      expect(find.text('Mã giảm giá không đúng.'), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        'SAI',
      );
      expect(find.textContaining('Giảm giá ('), findsNothing);
      expect(
        find.text('78.000 đ'),
        findsNWidgets(3),
      ); // dòng, tạm tính, tổng: không đổi

      // Gõ lại thì câu lỗi biến mất.
      await tester.enterText(find.byType(TextField), 'SAI2');
      await tester.pump();
      expect(find.text('Mã giảm giá không đúng.'), findsNothing);
    },
  );

  testWidgets(
    'mã hết hạn và nhập sai quá nhiều lần: hiện đúng câu của máy chủ dưới ô',
    (tester) async {
      await moMan(tester, cacDong: [_ca]);

      await tester.enterText(find.byType(TextField), 'HETHAN');
      await tester.tap(find.text('Áp dụng'));
      await tester.pumpAndSettle();
      expect(find.text('Mã giảm giá đã hết hạn.'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'NHIEU');
      await tester.tap(find.text('Áp dụng'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Bạn nhập sai mã giảm giá quá nhiều lần. Hãy thử lại sau 15 phút.',
        ),
        findsOneWidget,
      );
      expect(find.text('Mã giảm giá đã hết hạn.'), findsNothing);
    },
  );

  testWidgets('bỏ ô trống rồi bấm Áp dụng: nhắc nhập mã, không gọi máy chủ', (
    tester,
  ) async {
    await moMan(tester, cacDong: [_ca]);
    final truoc = cacYeuCau.length;

    await tester.tap(find.text('Áp dụng'));
    await tester.pump();

    expect(find.text('Bạn nhập mã giảm giá trước nhé.'), findsOneWidget);
    expect(cacYeuCau.length, truoc);
  });

  testWidgets('bấm Áp dụng: khóa nút trong lúc chờ', (tester) async {
    final cho = Completer<http.Response>();
    var daVaoDung = false;
    await moMan(
      tester,
      cacDong: [_ca],
      xuLy: (r) {
        final body = jsonDecode(r.body) as Map<String, dynamic>;
        if (body['voucher_code'] != null) {
          daVaoDung = true;
          return cho.future;
        }
        return Future.value(baoGia(body));
      },
    );

    await tester.enterText(find.byType(TextField), 'GIAM20K');
    await tester.tap(find.text('Áp dụng'));
    await tester.pump();
    expect(daVaoDung, isTrue);
    final nut = tester.widget<FilledButton>(find.byType(FilledButton).first);
    expect(nut.onPressed, isNull, reason: 'đang chờ máy chủ thì nút khóa');

    cho.complete(
      baoGia({
        'items': [
          {
            'product_id': 4,
            'size': 'L',
            'ice': 'Ít đá',
            'sugar': '50%',
            'quantity': 2,
          },
        ],
        'voucher_code': 'GIAM20K',
      }),
    );
    await tester.pumpAndSettle();
    expect(find.text('Mã GIAM20K: −12.345 đ'), findsOneWidget);
  });

  testWidgets('bỏ mã: hỏi lại giá không kèm mã, hết giảm, ô nhập hiện lại', (
    tester,
  ) async {
    await moMan(tester, cacDong: [_ca]);
    await tester.enterText(find.byType(TextField), 'GIAM20K');
    await tester.tap(find.text('Áp dụng'));
    await tester.pumpAndSettle();
    expect(find.text('Giảm giá (GIAM20K)'), findsOneWidget);

    await tester.tap(find.text('Bỏ mã'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Giảm giá ('), findsNothing);
    expect(find.text('Mã giảm giá'), findsOneWidget);
    expect(cacYeuCau.last.containsKey('voucher_code'), isFalse);
    expect(find.text('78.000 đ'), findsNWidgets(3));
  });

  testWidgets('đang áp mã mà đổi số lượng: giá tính lại kèm mã đó', (
    tester,
  ) async {
    await moMan(tester, cacDong: [_tra]);
    await tester.enterText(find.byType(TextField), 'GIAM20K');
    await tester.tap(find.text('Áp dụng'));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.add));
    await choTinhGia(tester);

    expect(cacYeuCau.last['voucher_code'], 'GIAM20K');
    expect(cacYeuCau.last['items'][0]['quantity'], 2);
    expect(find.text('Giảm giá (GIAM20K)'), findsOneWidget);
    expect(
      find.text('45.655 đ'),
      findsOneWidget,
    ); // 58.000 − 12.345 do máy chủ tính
  });

  testWidgets(
    'mã đang áp bỗng không dùng được (hết lượt...): bỏ mã, báo dưới ô, tính lại không mã',
    (tester) async {
      var maConDung = true;
      await moMan(
        tester,
        cacDong: [_tra],
        xuLy: (r) async => baoGia(
          jsonDecode(r.body) as Map<String, dynamic>,
          maConDung: maConDung,
        ),
      );
      await tester.enterText(find.byType(TextField), 'GIAM20K');
      await tester.tap(find.text('Áp dụng'));
      await tester.pumpAndSettle();
      expect(find.text('Giảm giá (GIAM20K)'), findsOneWidget);

      maConDung = false; // giữa chừng mã hết hạn
      await tester.tap(find.byIcon(Icons.add));
      await choTinhGia(tester);

      expect(find.textContaining('Giảm giá ('), findsNothing);
      expect(find.text('Mã giảm giá đã hết hạn.'), findsOneWidget);
      expect(find.text('Mã giảm giá'), findsOneWidget);
      expect(find.text('58.000 đ'), findsNWidgets(3));
    },
  );

  testWidgets(
    'có món hết: báo câu của máy chủ, đánh dấu "Món tạm hết" ở đúng dòng; xóa món đó thì hết lỗi',
    (tester) async {
      await moMan(
        tester,
        cacDong: const [_ca, _tra],
        xuLy: (r) async {
          final body = jsonDecode(r.body) as Map<String, dynamic>;
          final coMonHet = (body['items'] as List).any(
            (i) => i['product_id'] == 8,
          );
          if (coMonHet) {
            return _loi(
              409,
              'PRODUCT_UNAVAILABLE',
              'Món đã hết hoặc không còn bán: Trà đào cam sả.',
              {
                'products': [
                  {'product_id': 8, 'name': 'Trà đào cam sả'},
                ],
              },
            );
          }
          return baoGia(body);
        },
      );

      expect(
        find.textContaining('Món đã hết hoặc không còn bán: Trà đào cam sả.'),
        findsOneWidget,
      );
      expect(find.text('Món tạm hết'), findsOneWidget);
      expect(
        find.text('Tổng cộng'),
        findsNothing,
        reason: 'chưa tính được tiền',
      );

      await tester.tap(find.byTooltip('Xóa Trà đào cam sả khỏi giỏ'));
      await choTinhGia(tester);

      expect(find.text('Món tạm hết'), findsNothing);
      expect(find.textContaining('Món đã hết'), findsNothing);
      expect(find.text('Tổng cộng'), findsOneWidget);
      expect(find.text('78.000 đ'), findsNWidgets(3));
    },
  );

  testWidgets(
    'lỗi mạng: dòng món vẫn hiện (không có giá), báo tiếng Việt, "Thử lại" tính lại được',
    (tester) async {
      var hong = true;
      await moMan(
        tester,
        cacDong: [_ca],
        xuLy: (r) async {
          if (hong) throw Exception('mất mạng');
          return baoGia(jsonDecode(r.body) as Map<String, dynamic>);
        },
      );

      expect(find.text('Cà phê sữa đá'), findsOneWidget);
      expect(find.text('Chưa kết nối được máy chủ'), findsOneWidget);
      expect(find.text('Tổng cộng'), findsNothing);
      expect(find.text('78.000 đ'), findsNothing);

      hong = false;
      await tester.tap(find.text('Thử lại'));
      await tester.pumpAndSettle();

      expect(find.text('Chưa kết nối được máy chủ'), findsNothing);
      expect(find.text('Tổng cộng'), findsOneWidget);
      expect(find.text('78.000 đ'), findsNWidgets(3));
    },
  );

  testWidgets(
    'nút Thanh toán: khóa khi chưa có giá (lỗi mạng); có giá thì mở màn Thanh toán kèm mã và tổng của máy chủ',
    (tester) async {
      var hong = true;
      await moMan(
        tester,
        cacDong: [_ca],
        xuLy: (r) async {
          if (hong) throw Exception('mất mạng');
          return baoGia(jsonDecode(r.body) as Map<String, dynamic>);
        },
      );
      FilledButton nut() => tester.widget<FilledButton>(
        find.ancestor(
          of: find.text('Thanh toán'),
          matching: find.byType(FilledButton),
        ),
      );
      expect(
        nut().onPressed,
        isNull,
        reason: 'chưa có giá thì chưa cho thanh toán',
      );

      hong = false;
      await tester.tap(find.text('Thử lại'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'GIAM20K');
      await tester.tap(find.text('Áp dụng'));
      await tester.pumpAndSettle();
      expect(nut().onPressed, isNotNull);

      await tester.tap(find.text('Thanh toán'));
      await tester.pumpAndSettle();
      expect(find.text('Tóm tắt đơn'), findsOneWidget);
      expect(find.text('Giảm giá (GIAM20K): −12.345 đ'), findsOneWidget);
      expect(find.text('Tổng cộng: 65.655 đ'), findsOneWidget);
    },
  );
}
