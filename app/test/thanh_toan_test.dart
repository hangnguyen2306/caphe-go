// Kiểm tra màn Thanh toán với máy chủ giả. Trọng tâm: bấm liên tục hay thử lại sau lỗi mạng
// vẫn chỉ một đơn (cùng Idempotency-Key), không gửi giá, lỗi thì giữ chữ và giỏ, đặt xong xóa giỏ.
// "Bây giờ" cố định 9:00 sáng 15/12/2026 giờ Việt Nam. Khung màn 360 × 720.
import 'dart:async';
import 'dart:convert';

import 'package:ca_phe_go/api/kho_ve.dart';
import 'package:ca_phe_go/gio_hang.dart';
import 'package:ca_phe_go/models/bao_gia.dart';
import 'package:ca_phe_go/models/gio_hang.dart';
import 'package:ca_phe_go/phien.dart';
import 'package:ca_phe_go/screens/thanh_toan.dart';
import 'package:ca_phe_go/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

DateTime _vn(int h, int m) => DateTime.utc(2026, 12, 15, h - 7, m);

const _ca = DongGio(
  monId: 5,
  tenMon: 'Cà phê đen đá',
  soLuong: 2,
  size: 'L',
  da: 'Bình thường',
  duong: '100%',
);
const _baoGia = BaoGia(
  cacDong: [DongGia(donGia: 35000, soLuong: 2, thanhTien: 70000)],
  tamTinh: 70000,
  giam: 20000,
  tong: 50000,
  maGiam: 'GIAM20K',
);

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

/// Máy chủ giả của việc 8: trả đơn mới; cùng Idempotency-Key thì trả lại ĐÚNG đơn cũ.
class _MayChuDatDon {
  final cacYeuCau = <http.Request>[];
  final _donTheoMa = <String, Map<String, dynamic>>{};
  var _soDon = 100;

  Future<http.Response> xuLy(http.Request r) async {
    cacYeuCau.add(r);
    if (r.method == 'GET') {
      // Việc 10: xem lại đơn đã tạo (màn Theo dõi đơn).
      final id = int.parse(r.url.pathSegments.last);
      final don = _donTheoMa.values.firstWhere((d) => d['id'] == id);
      return _json(200, {
        'data': {
          ...don,
          'items': [
            {'product_name': 'Cà phê đen đá', 'quantity': 2, 'size_name': 'L'},
          ],
        },
      });
    }
    final body = jsonDecode(r.body) as Map<String, dynamic>;
    final ma = r.headers['Idempotency-Key']!;
    final cu = _donTheoMa[ma];
    if (cu != null) return _json(200, {'data': cu});
    final vietqr = body['payment_method'] == 'vietqr';
    final don = {
      'id': ++_soDon,
      'order_code': 'CG7K2M$_soDon',
      'status': vietqr ? 'awaiting_payment' : 'awaiting_accept',
      'payment_method': body['payment_method'],
      'pickup_at': body['pickup_at'],
      'note': body['note'],
      'total_amount': 50000,
      'payment_deadline_at': vietqr ? '2026-12-15T02:15:00.000Z' : null,
    };
    _donTheoMa[ma] = don;
    return _json(201, {'data': don});
  }
}

void main() {
  late GioHangMay gio;
  late _MayChuDatDon mayChu;

  Future<void> moMan(
    WidgetTester tester, {
    Future<http.Response> Function(http.Request)? xuLy,
    DateTime Function()? dongHo,
    String? maGiam = 'GIAM20K',
    List<DongGio> cacDong = const [_ca],
  }) async {
    tester.view.physicalSize = const Size(360 * 3, 720 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    mayChu = _MayChuDatDon();
    final phien = Phien(
      kho: KhoVeBoNho(),
      httpClient: MockClient((r) => (xuLy ?? mayChu.xuLy)(r)),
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
                    MaterialPageRoute<void>(
                      builder: (_) => ThanhToan(
                        maGiam: maGiam,
                        baoGia: maGiam == null ? null : _baoGia,
                        bayGio: dongHo ?? () => _vn(9, 0),
                      ),
                    ),
                  ),
                  child: const Text('trang-dau'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('trang-dau'));
    await tester.pumpAndSettle();
  }

  Finder oGhiChu() =>
      find.widgetWithText(TextField, 'Ghi chú cho quán (không bắt buộc)');
  FilledButton nutXacNhan(WidgetTester t) =>
      t.widget<FilledButton>(find.byType(FilledButton));

  Future<void> bamXacNhan(WidgetTester tester) async {
    await tester.tap(find.text('Xác nhận đặt đơn'));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'mở màn: tóm tắt món, tổng do máy chủ báo, giờ lấy gợi ý sẵn 09:15, mặc định tiền mặt',
    (tester) async {
      await moMan(tester);

      expect(find.text('2 × Cà phê đen đá'), findsOneWidget);
      expect(
        find.text('Size L · Đá: Bình thường · Đường: 100%'),
        findsOneWidget,
      );
      expect(find.text('Giảm giá (GIAM20K): −20.000 đ'), findsOneWidget);
      expect(find.text('Tổng cộng: 50.000 đ'), findsOneWidget);
      expect(find.text('09:15'), findsOneWidget);
      expect(find.byIcon(Icons.radio_button_checked), findsOneWidget);
      expect(find.text('Tiền mặt tại quầy'), findsOneWidget);
      expect(find.text('Chuyển khoản VietQR'), findsOneWidget);
    },
  );

  testWidgets('bấm vào ô giờ lấy: mở hộp chọn giờ', (tester) async {
    await moMan(tester);
    await tester.tap(find.text('09:15'));
    await tester.pumpAndSettle();
    expect(find.text('Chọn giờ lấy'), findsOneWidget);
  });

  testWidgets(
    'xác nhận: gửi đúng giờ lấy, cách trả, mã, ghi chú, món; KHÔNG gửi giá hay tổng; đặt xong xóa giỏ, hiện mã đơn',
    (tester) async {
      await moMan(tester);
      await tester.enterText(oGhiChu(), '  ít ngọt giúp em  ');
      await bamXacNhan(tester);

      final r = mayChu.cacYeuCau.single;
      expect(r.method, 'POST');
      expect(r.url.path, endsWith('/orders'));
      expect(
        RegExp(
          r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
        ).hasMatch(r.headers['Idempotency-Key']!),
        isTrue,
      );
      final body = jsonDecode(r.body) as Map<String, dynamic>;
      expect(body, {
        'pickup_at': '2026-12-15T09:15:00+07:00',
        'payment_method': 'cash',
        'voucher_code': 'GIAM20K',
        'note': 'ít ngọt giúp em',
        'items': [
          {
            'product_id': 5,
            'size': 'L',
            'ice': 'Bình thường',
            'sugar': '100%',
            'quantity': 2,
          },
        ],
      });
      expect(
        r.body.contains('price') ||
            r.body.contains('amount') ||
            r.body.contains('total'),
        isFalse,
      );

      expect(gio.trong, isTrue, reason: 'đặt xong thì xóa giỏ');
      expect(find.text('Đặt đơn thành công'), findsOneWidget);
      expect(find.text('CG7K2M101'), findsOneWidget);
      expect(find.text('Tổng cộng: 50.000 đ'), findsOneWidget);
      expect(find.text('Giờ lấy: 09:15'), findsOneWidget);
      expect(find.textContaining('trả tiền mặt khi lấy món'), findsOneWidget);

      await tester.tap(find.text('Về Trang chủ'));
      await tester.pumpAndSettle();
      expect(find.text('trang-dau'), findsOneWidget);
    },
  );

  testWidgets(
    'đặt xong bấm "Theo dõi đơn": mở đúng đơn vừa đặt; quay lại là về trang đầu (bỏ các màn đặt hàng)',
    (tester) async {
      await moMan(tester);
      await bamXacNhan(tester);
      await tester.tap(find.text('Theo dõi đơn'));
      await tester.pumpAndSettle();

      expect(mayChu.cacYeuCau.last.method, 'GET');
      expect(mayChu.cacYeuCau.last.url.path, endsWith('/orders/101'));
      expect(find.text('CG7K2M101'), findsOneWidget);
      expect(find.text('2 × Cà phê đen đá'), findsOneWidget);
      expect(find.text('Chờ nhận'), findsNWidgets(2));

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('trang-dau'), findsOneWidget);
    },
  );

  testWidgets(
    'bấm liên tục: nút khóa trong lúc chờ, chỉ gửi MỘT lần, ra một đơn',
    (tester) async {
      final cho = Completer<void>();
      await moMan(
        tester,
        xuLy: (r) async {
          await cho.future;
          return mayChu.xuLy(r);
        },
      );

      await tester.tap(find.text('Xác nhận đặt đơn'));
      await tester.pump();
      expect(
        nutXacNhan(tester).onPressed,
        isNull,
        reason: 'đang chờ thì khóa nút',
      );
      for (var i = 0; i < 5; i++) {
        await tester.tap(find.byType(FilledButton), warnIfMissed: false);
        await tester.pump();
      }
      cho.complete();
      await tester.pumpAndSettle();

      expect(mayChu.cacYeuCau, hasLength(1));
      expect(find.text('CG7K2M101'), findsOneWidget);
    },
  );

  testWidgets(
    'mất mạng: báo, giữ chữ đã nhập và giỏ; bấm lại dùng CÙNG mã yêu cầu nên không đặt trùng',
    (tester) async {
      var lan = 0;
      final cacMa = <String>[];
      await moMan(
        tester,
        xuLy: (r) async {
          lan++;
          cacMa.add(r.headers['Idempotency-Key']!);
          // Lần 1: máy chủ ĐÃ tạo đơn nhưng trả lời bị mất trên đường về.
          final traLoi = await mayChu.xuLy(r);
          if (lan == 1) throw Exception('mất mạng');
          return traLoi;
        },
      );
      await tester.enterText(oGhiChu(), 'ít đá');
      await bamXacNhan(tester);

      expect(find.textContaining('Chưa gửi được đơn'), findsOneWidget);
      expect(tester.widget<TextField>(oGhiChu()).controller!.text, 'ít đá');
      expect(gio.cacDong, hasLength(1), reason: 'giỏ còn nguyên');
      expect(find.text('Đặt đơn thành công'), findsNothing);

      await bamXacNhan(tester);

      expect(cacMa, hasLength(2));
      expect(
        cacMa[1],
        cacMa[0],
        reason: 'gửi lại cùng mã: máy chủ trả lại đơn cũ',
      );
      expect(
        find.text('CG7K2M101'),
        findsOneWidget,
        reason: 'đúng đơn đã tạo ở lần 1, không có đơn thứ hai',
      );
      expect(gio.trong, isTrue);
    },
  );

  testWidgets(
    'sau lỗi mà khách sửa ghi chú: dùng mã yêu cầu MỚI (nội dung đã khác)',
    (tester) async {
      var lan = 0;
      final cacMa = <String>[];
      await moMan(
        tester,
        xuLy: (r) async {
          lan++;
          cacMa.add(r.headers['Idempotency-Key']!);
          if (lan == 1) throw Exception('mất mạng');
          return mayChu.xuLy(r);
        },
      );
      await bamXacNhan(tester);
      await tester.enterText(oGhiChu(), 'thêm ống hút');
      await bamXacNhan(tester);

      expect(cacMa, hasLength(2));
      expect(cacMa[1], isNot(cacMa[0]));
      expect(find.text('Đặt đơn thành công'), findsOneWidget);
    },
  );

  testWidgets(
    'chuyển khoản: gửi vietqr; đặt xong báo hạn chuyển khoản theo giờ máy chủ trả',
    (tester) async {
      await moMan(tester);
      await tester.tap(find.text('Chuyển khoản VietQR'));
      await tester.pump();
      await bamXacNhan(tester);

      expect(
        jsonDecode(mayChu.cacYeuCau.single.body)['payment_method'],
        'vietqr',
      );
      expect(find.textContaining('trước 09:15'), findsOneWidget);
    },
  );

  testWidgets('không mã giảm giá và không ghi chú: không gửi hai trường đó', (
    tester,
  ) async {
    await moMan(tester, maGiam: null);
    await bamXacNhan(tester);
    final body =
        jsonDecode(mayChu.cacYeuCau.single.body) as Map<String, dynamic>;
    expect(body.containsKey('voucher_code'), isFalse);
    expect(body.containsKey('note'), isFalse);
  });

  testWidgets(
    'quá muộn (20:55): không có giờ gợi ý; bấm Xác nhận thì báo dưới ô giờ lấy, không gửi gì',
    (tester) async {
      await moMan(tester, dongHo: () => _vn(20, 55));
      expect(find.text('09:15'), findsNothing);

      await bamXacNhan(tester);
      expect(find.text('Bạn chọn giờ lấy nhé.'), findsOneWidget);
      expect(mayChu.cacYeuCau, isEmpty);
    },
  );

  testWidgets('giờ lấy đã quá sát lúc bấm: app báo ngay dưới ô, không gửi', (
    tester,
  ) async {
    // Mở màn lúc 9:00 (gợi ý 9:15), nhưng tới lúc bấm đã là 9:10.
    var bayGio = _vn(9, 0);
    await moMan(tester, dongHo: () => bayGio);
    expect(find.text('09:15'), findsOneWidget);

    bayGio = _vn(9, 10);
    await bamXacNhan(tester);

    expect(
      find.text('Giờ lấy phải sau bây giờ ít nhất 10 phút.'),
      findsOneWidget,
    );
    expect(mayChu.cacYeuCau, isEmpty);
  });

  testWidgets('máy chủ báo lỗi giờ lấy: câu của máy chủ hiện dưới ô giờ lấy', (
    tester,
  ) async {
    await moMan(
      tester,
      xuLy: (r) async => _loi(
        400,
        'PICKUP_TOO_SOON',
        'Giờ lấy phải sau giờ đặt ít nhất 10 phút.',
      ),
    );
    await bamXacNhan(tester);

    final oGio = tester.widget<TextField>(
      find.widgetWithText(TextField, '09:15'),
    );
    expect(
      oGio.decoration!.errorText,
      'Giờ lấy phải sau giờ đặt ít nhất 10 phút.',
    );
    expect(gio.cacDong, hasLength(1));
  });

  testWidgets(
    'máy chủ báo lỗi ghi chú: câu hiện dưới ô ghi chú, chữ còn nguyên',
    (tester) async {
      await moMan(
        tester,
        xuLy: (r) async => _loi(
          400,
          'VALIDATION_FAILED',
          'Dữ liệu gửi lên chưa đúng, bạn kiểm tra lại nhé.',
          {
            'fields': {'note': 'Ghi chú tối đa 200 ký tự.'},
          },
        ),
      );
      await tester.enterText(oGhiChu(), 'ghi chú của tôi');
      await bamXacNhan(tester);

      expect(
        tester.widget<TextField>(oGhiChu()).decoration!.errorText,
        'Ghi chú tối đa 200 ký tự.',
      );
      expect(
        tester.widget<TextField>(oGhiChu()).controller!.text,
        'ghi chú của tôi',
      );
    },
  );

  testWidgets(
    'mã giảm giá hết lượt hoặc món hết lúc đặt: báo câu của máy chủ, giỏ giữ nguyên',
    (tester) async {
      var traLoi = _loi(
        409,
        'VOUCHER_INVALID',
        'Mã giảm giá đã hết lượt dùng.',
      );
      await moMan(tester, xuLy: (r) async => traLoi);
      await bamXacNhan(tester);
      expect(
        find.text(
          'Mã giảm giá đã hết lượt dùng. Bạn quay lại giỏ để bỏ hoặc đổi mã nhé.',
        ),
        findsOneWidget,
      );
      expect(gio.cacDong, hasLength(1));

      traLoi = _loi(
        409,
        'PRODUCT_UNAVAILABLE',
        'Món đã hết hoặc không còn bán: Cà phê đen đá.',
        {
          'products': [
            {'product_id': 5, 'name': 'Cà phê đen đá'},
          ],
        },
      );
      await bamXacNhan(tester);
      expect(
        find.text(
          'Món đã hết hoặc không còn bán: Cà phê đen đá. Bạn quay lại giỏ để xóa món đó nhé.',
        ),
        findsOneWidget,
      );
      expect(gio.cacDong, hasLength(1));
    },
  );

  testWidgets('ô ghi chú tối đa 200 ký tự, có bộ đếm', (tester) async {
    await moMan(tester);
    await tester.enterText(oGhiChu(), 'a' * 250);
    await tester.pump();
    expect(tester.widget<TextField>(oGhiChu()).controller!.text.length, 200);
    expect(find.text('200/200'), findsOneWidget);
  });

  testWidgets(
    'trả lời THẬT của máy chủ khi đặt ngoài giờ (lấy ngày 2026-12-15): câu hiện dưới ô giờ lấy',
    (tester) async {
      const that =
          '{"error":{"code":"PICKUP_OUTSIDE_HOURS","message":"Chỉ nhận lấy hàng trong hôm nay, từ 6:30 đến 21:00."}}';
      await moMan(
        tester,
        xuLy: (r) async => http.Response.bytes(
          utf8.encode(that),
          400,
          headers: {'content-type': 'application/json; charset=utf-8'},
        ),
      );
      await bamXacNhan(tester);

      final oGio = tester.widget<TextField>(
        find.widgetWithText(TextField, '09:15'),
      );
      expect(
        oGio.decoration!.errorText,
        'Chỉ nhận lấy hàng trong hôm nay, từ 6:30 đến 21:00.',
      );
      expect(gio.cacDong, hasLength(1));
      expect(find.text('Đặt đơn thành công'), findsNothing);
    },
  );
}
