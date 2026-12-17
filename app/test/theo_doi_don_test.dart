// Kiểm tra màn Theo dõi đơn với máy chủ giả: đủ bốn trạng thái (đang tải, có đơn, không tìm thấy,
// lỗi mạng), làm mới, và "Chưa cập nhật" khi làm mới mà mất mạng. Khung màn 360 × 720.
// Hai đơn mẫu là trả lời THẬT của máy chủ (việc 10, lấy ngày 2026-12-15 từ dữ liệu mẫu).
import 'dart:async';
import 'dart:convert';

import 'package:ca_phe_go/api/kho_ve.dart';
import 'package:ca_phe_go/phien.dart';
import 'package:ca_phe_go/screens/theo_doi_don.dart';
import 'package:ca_phe_go/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

/// Đơn 10 của khách mẫu: tiền mặt, đang pha, có mã GIAM20K.
const _donDangPhaThat =
    '{"data":{"id":10,"order_code":"CGRT7WF","status":"preparing","payment_method":"cash","pickup_at":"2026-12-10T13:22:40.523Z","items":[{"product_id":4,"product_name":"Cà phê sữa đá","size_name":"L","ice_name":"Bình thường","sugar_name":"100%","unit_price":39000,"quantity":1,"line_amount":39000},{"product_id":10,"product_name":"Trà đào cam sả","size_name":"M","ice_name":"Bình thường","sugar_name":"100%","unit_price":35000,"quantity":2,"line_amount":70000}],"voucher_code":"GIAM20K","note":null,"subtotal_amount":109000,"discount_amount":20000,"total_amount":89000,"payment_deadline_at":null,"created_at":"2026-12-10T12:52:40.563Z","accepted_at":"2026-12-10T12:55:47.562Z","cancelled_at":null,"cancel_reason":null}}';

/// Đơn 11 của khách mẫu: VietQR, khách đã hủy.
const _donDaHuyThat =
    '{"data":{"id":11,"order_code":"CGBBSUA","status":"cancelled","payment_method":"vietqr","pickup_at":"2026-12-10T13:22:40.523Z","items":[{"product_id":10,"product_name":"Trà đào cam sả","size_name":"M","ice_name":"Bình thường","sugar_name":"100%","unit_price":35000,"quantity":1,"line_amount":35000}],"voucher_code":null,"note":null,"subtotal_amount":35000,"discount_amount":0,"total_amount":35000,"payment_deadline_at":"2026-12-10T13:07:40.791Z","created_at":"2026-12-10T12:52:40.793Z","accepted_at":null,"cancelled_at":"2026-12-10T12:55:47.575Z","cancel_reason":"customer"}}';

http.Response _tho(int status, String body) => http.Response.bytes(
  utf8.encode(body),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

http.Response _json(int status, Object body) => _tho(status, jsonEncode(body));

/// Một đơn tối giản, đổi được trạng thái, cách trả, lý do hủy.
Map<String, dynamic> _don({
  String status = 'awaiting_accept',
  String cachTra = 'cash',
  String? han,
  String? lyDoHuy,
  String? ghiChu,
}) => {
  'data': {
    'id': 7,
    'order_code': 'CG7K2M9',
    'status': status,
    'payment_method': cachTra,
    'pickup_at': '2026-12-15T02:30:00.000Z',
    'items': [
      {
        'product_id': 5,
        'product_name': 'Cà phê đen đá',
        'size_name': null,
        'ice_name': 'Ít đá',
        'sugar_name': null,
        'unit_price': 25000,
        'quantity': 2,
        'line_amount': 50000,
      },
    ],
    'voucher_code': null,
    'note': ghiChu,
    'subtotal_amount': 50000,
    'discount_amount': 0,
    'total_amount': 50000,
    'payment_deadline_at': han,
    'cancel_reason': lyDoHuy,
  },
};

void main() {
  late List<http.Request> cacYeuCau;

  Future<void> moMan(
    WidgetTester tester,
    Future<http.Response> Function(http.Request) xuLy, {
    int donId = 10,
  }) async {
    tester.view.physicalSize = const Size(360 * 3, 720 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    cacYeuCau = [];
    final phien = Phien(
      kho: KhoVeBoNho(),
      httpClient: MockClient((r) {
        cacYeuCau.add(r);
        return xuLy(r);
      }),
    );
    await tester.pumpWidget(
      PhienScope(
        phien: phien,
        child: MaterialApp(
          theme: giaoDienSang(),
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => TheoDoiDon(donId: donId),
                  ),
                ),
                child: const Text('trang-dau'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('trang-dau'));
    await tester.pump();
  }

  testWidgets(
    'đang tải rồi có đơn (trả lời thật): mã đơn, trạng thái, các món, giờ lấy, tiền của máy chủ',
    (tester) async {
      final cho = Completer<http.Response>();
      await moMan(tester, (r) => cho.future);
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('Đang tải đơn…'), findsOneWidget);
      expect(cacYeuCau.single.method, 'GET');
      expect(cacYeuCau.single.url.path, endsWith('/orders/10'));

      cho.complete(_tho(200, _donDangPhaThat));
      await tester.pumpAndSettle();

      expect(find.text('CGRT7WF'), findsOneWidget);
      expect(find.text('Đang pha'), findsNWidgets(2), reason: 'tên + bước');
      expect(find.text('Quán đang pha món của bạn.'), findsOneWidget);
      expect(find.text('1 × Cà phê sữa đá'), findsOneWidget);
      expect(
        find.text('Size L · Đá: Bình thường · Đường: 100%'),
        findsOneWidget,
      );
      expect(find.text('2 × Trà đào cam sả'), findsOneWidget);
      // 13:22 giờ quốc tế là 20:22 giờ Việt Nam.
      expect(find.text('20:22'), findsOneWidget);
      expect(find.text('Tiền mặt tại quầy'), findsOneWidget);
      expect(find.text('−20.000 đ'), findsOneWidget);
      expect(find.text('89.000 đ'), findsOneWidget);
      // Tiền mặt thì không có bước Chờ thanh toán.
      expect(find.text('Chờ thanh toán'), findsNothing);
    },
  );

  testWidgets('đơn đã hủy (trả lời thật): ghi lý do, không có các bước', (
    tester,
  ) async {
    await moMan(tester, (r) async => _tho(200, _donDaHuyThat), donId: 11);
    await tester.pumpAndSettle();

    expect(find.text('CGBBSUA'), findsOneWidget);
    expect(find.text('Đã hủy'), findsOneWidget);
    expect(find.text('Bạn đã hủy đơn này.'), findsOneWidget);
    expect(find.text('Chờ nhận'), findsNothing);
    expect(find.text('Chuyển khoản VietQR'), findsOneWidget);
  });

  testWidgets('đơn tự hủy vì quá 15 phút chưa chuyển khoản: ghi đúng lý do', (
    tester,
  ) async {
    await moMan(
      tester,
      (r) async => _json(
        200,
        _don(
          status: 'cancelled',
          cachTra: 'vietqr',
          lyDoHuy: 'payment_timeout',
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('Đơn tự hủy vì quá 15 phút chưa chuyển khoản.'),
      findsOneWidget,
    );
  });

  testWidgets(
    'VietQR chờ thanh toán: báo hạn chuyển khoản giờ Việt Nam, có bước Chờ thanh toán; món không có size thì không ghi size',
    (tester) async {
      await moMan(
        tester,
        (r) async => _json(
          200,
          _don(
            status: 'awaiting_payment',
            cachTra: 'vietqr',
            han: '2026-12-15T02:15:00.000Z',
            ghiChu: 'ít ngọt',
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Chờ thanh toán'), findsNWidgets(2));
      expect(find.textContaining('trước 09:15'), findsOneWidget);
      expect(find.text('Chờ nhận'), findsOneWidget, reason: 'bước sau');
      expect(find.text('Đá: Ít đá'), findsOneWidget);
      expect(find.text('09:30'), findsOneWidget);
      expect(find.text('ít ngọt'), findsOneWidget);
    },
  );

  testWidgets(
    'không tìm thấy (đơn không có hoặc của người khác): báo rõ, có nút về Trang chủ',
    (tester) async {
      await moMan(
        tester,
        (r) async => _json(404, {
          'error': {
            'code': 'ORDER_NOT_FOUND',
            'message': 'Không tìm thấy đơn này.',
          },
        }),
      );
      await tester.pumpAndSettle();

      expect(find.text('Không tìm thấy đơn này'), findsOneWidget);
      await tester.tap(find.text('Về Trang chủ'));
      await tester.pumpAndSettle();
      expect(find.text('trang-dau'), findsOneWidget);
    },
  );

  testWidgets('lỗi mạng lần đầu: báo tiếng Việt, "Thử lại" tải được', (
    tester,
  ) async {
    var hong = true;
    await moMan(tester, (r) async {
      if (hong) throw Exception('mất mạng');
      return _tho(200, _donDangPhaThat);
    });
    await tester.pumpAndSettle();

    expect(find.text('Chưa kết nối được máy chủ'), findsOneWidget);
    expect(find.text('CGRT7WF'), findsNothing);

    hong = false;
    await tester.tap(find.text('Thử lại'));
    await tester.pumpAndSettle();
    expect(find.text('CGRT7WF'), findsOneWidget);
  });

  testWidgets(
    'kéo xuống làm mới: nhân viên vừa nhận đơn thì thấy Đang pha (use case 7)',
    (tester) async {
      var trangThai = 'awaiting_accept';
      await moMan(tester, (r) async => _json(200, _don(status: trangThai)));
      await tester.pumpAndSettle();
      expect(
        find.text('Đơn đã tới quán, đang chờ nhân viên nhận.'),
        findsOneWidget,
      );

      trangThai = 'preparing';
      await tester.fling(find.text('CG7K2M9'), const Offset(0, 400), 1000);
      await tester.pumpAndSettle();

      expect(cacYeuCau, hasLength(2));
      expect(find.text('Quán đang pha món của bạn.'), findsOneWidget);
    },
  );

  testWidgets(
    'làm mới mà mất mạng: giữ thông tin cũ kèm "Chưa cập nhật", không báo sai trạng thái; thử lại được',
    (tester) async {
      var hong = false;
      await moMan(tester, (r) async {
        if (hong) throw Exception('mất mạng');
        return _json(200, _don());
      });
      await tester.pumpAndSettle();

      hong = true;
      await tester.tap(find.byTooltip('Làm mới'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Chưa cập nhật'), findsOneWidget);
      expect(find.text('CG7K2M9'), findsOneWidget, reason: 'vẫn còn đơn cũ');
      expect(find.text('Chờ nhận'), findsNWidgets(2));

      hong = false;
      await tester.tap(find.text('Thử lại'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Chưa cập nhật'), findsNothing);
    },
  );
}
