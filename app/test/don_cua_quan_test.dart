// Kiểm tra màn "Đơn của quán" với máy chủ giả: đủ bốn trạng thái, nút sang trạng thái kế tiếp
// (Nhận đơn → Báo xong), bấm liên tục chỉ gửi một lần, người khác đã đổi đơn thì tải lại.
// Hai đơn mẫu là trả lời THẬT của máy chủ (việc 13b, lấy ngày 2026-12-15 từ dữ liệu mẫu).
// Và khung tab: nhân viên, chủ quán thấy màn này; khách không thấy. Khung màn 360 × 720.
import 'dart:async';
import 'dart:convert';

import 'package:ca_phe_go/api/kho_ve.dart';
import 'package:ca_phe_go/gio_hang.dart';
import 'package:ca_phe_go/khung_chinh.dart';
import 'package:ca_phe_go/phien.dart';
import 'package:ca_phe_go/screens/don_cua_quan.dart';
import 'package:ca_phe_go/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

/// Trả lời thật của `GET /staff/orders?status=awaiting_accept,preparing,ready` (2 đơn đầu).
const _haiDonThat =
    '{"data":[{"id":4,"order_code":"CG002","status":"awaiting_accept","payment_method":"cash","pickup_at":"2026-12-08T13:10:56.899Z","items":[{"product_id":10,"product_name":"Trà đào cam sả","size_name":"M","ice_name":"Bình thường","sugar_name":"100%","unit_price":35000,"quantity":1,"line_amount":35000}],"voucher_code":null,"note":null,"subtotal_amount":35000,"discount_amount":0,"total_amount":35000,"payment_deadline_at":null,"created_at":"2026-12-08T12:40:56.899Z","accepted_at":null,"cancelled_at":null,"cancel_reason":null},{"id":1,"order_code":"CG003","status":"preparing","payment_method":"vietqr","pickup_at":"2026-12-08T12:55:56.899Z","items":[{"product_id":3,"product_name":"Bạc xỉu","size_name":"L","ice_name":"Bình thường","sugar_name":"100%","unit_price":42000,"quantity":1,"line_amount":42000},{"product_id":15,"product_name":"Matcha đá xay","size_name":"M","ice_name":"Ít đá","sugar_name":"50%","unit_price":45000,"quantity":1,"line_amount":45000}],"voucher_code":"GIAM20K","note":null,"subtotal_amount":87000,"discount_amount":20000,"total_amount":67000,"payment_deadline_at":"2026-12-08T12:40:56.899Z","created_at":"2026-12-08T12:25:56.899Z","accepted_at":"2026-12-08T12:35:56.899Z","cancelled_at":null,"cancel_reason":null}]}';

http.Response _json(int status, Object body) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

http.Response _loi(int status, String code, String message) => _json(status, {
  'error': {'code': code, 'message': message},
});

/// Máy chủ giả của quầy: giữ danh sách đơn, đổi trạng thái như máy chủ thật.
class _MayChuQuay {
  _MayChuQuay() {
    cacDon = [
      for (final d in (jsonDecode(_haiDonThat)['data'] as List))
        Map<String, dynamic>.from(d as Map),
    ];
  }

  late List<Map<String, dynamic>> cacDon;
  final cacYeuCau = <http.Request>[];

  Future<http.Response> xuLy(http.Request r) async {
    cacYeuCau.add(r);
    if (r.method == 'GET') return _json(200, {'data': cacDon});
    final id = int.parse(r.url.pathSegments[r.url.pathSegments.length - 2]);
    final don = cacDon.firstWhere((d) => d['id'] == id);
    final viec = r.url.pathSegments.last;
    if (viec == 'accept' && don['status'] == 'awaiting_accept') {
      don['status'] = 'preparing';
    } else if (viec == 'ready' && don['status'] == 'preparing') {
      don['status'] = 'ready';
    } else {
      return _loi(409, 'ORDER_ALREADY_ACCEPTED', 'Đã có người nhận đơn này.');
    }
    return _json(200, {'data': don});
  }

  Iterable<http.Request> get cacLanBam =>
      cacYeuCau.where((r) => r.method == 'POST');
  int get soLanTai => cacYeuCau.where((r) => r.method == 'GET').length;
}

void main() {
  late _MayChuQuay mayChu;

  Future<void> moMan(
    WidgetTester tester, {
    Future<http.Response> Function(http.Request)? xuLy,
  }) async {
    tester.view.physicalSize = const Size(360 * 3, 720 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    mayChu = _MayChuQuay();
    final phien = Phien(
      kho: KhoVeBoNho(),
      httpClient: MockClient((r) => (xuLy ?? mayChu.xuLy)(r)),
    );
    await tester.pumpWidget(
      PhienScope(
        phien: phien,
        child: MaterialApp(theme: giaoDienSang(), home: const DonCuaQuan()),
      ),
    );
  }

  Finder theCua(String maDon) =>
      find.ancestor(of: find.text(maDon), matching: find.byType(Card));
  Finder trongThe(String maDon, Finder f) =>
      find.descendant(of: theCua(maDon), matching: f);

  testWidgets(
    'đang tải rồi có đơn (trả lời thật): hỏi đúng 3 trạng thái; mỗi đơn có mã, món, trạng thái, nút kế tiếp',
    (tester) async {
      final cho = Completer<http.Response>();
      final cacYeuCau = <http.Request>[];
      await moMan(
        tester,
        xuLy: (r) {
          cacYeuCau.add(r);
          return cho.future;
        },
      );
      await tester.pump();
      expect(find.text('Đang tải đơn…'), findsOneWidget);
      expect(cacYeuCau.single.url.path, endsWith('/staff/orders'));
      expect(cacYeuCau.single.url.queryParameters, {
        'status': 'awaiting_accept,preparing,ready',
      });

      cho.complete(
        http.Response.bytes(
          utf8.encode(_haiDonThat),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        ),
      );
      await tester.pumpAndSettle();

      expect(trongThe('CG002', find.text('Chờ nhận')), findsOneWidget);
      expect(
        trongThe('CG002', find.text('1 × Trà đào cam sả')),
        findsOneWidget,
      );
      expect(
        trongThe('CG002', find.text('Size M · Đá: Bình thường · Đường: 100%')),
        findsOneWidget,
      );
      // 13:10 giờ quốc tế là 20:10 giờ Việt Nam.
      expect(
        trongThe('CG002', find.text('Giờ lấy 20:10 · Tiền mặt tại quầy')),
        findsOneWidget,
      );
      expect(trongThe('CG002', find.text('Nhận đơn')), findsOneWidget);

      expect(trongThe('CG003', find.text('Đang pha')), findsOneWidget);
      expect(trongThe('CG003', find.text('1 × Matcha đá xay')), findsOneWidget);
      expect(trongThe('CG003', find.text('Báo xong')), findsOneWidget);
      // Màn quầy không hiện tiền.
      expect(find.textContaining('67.000'), findsNothing);
    },
  );

  testWidgets(
    'bấm Nhận đơn rồi Báo xong: gọi đúng việc, cập nhật đúng dòng đó; Đã xong thì hết nút',
    (tester) async {
      await moMan(tester);
      await tester.pumpAndSettle();

      await tester.tap(trongThe('CG002', find.text('Nhận đơn')));
      await tester.pumpAndSettle();
      final nhan = mayChu.cacLanBam.single;
      expect(nhan.url.path, endsWith('/orders/4/accept'));
      expect(nhan.body, isEmpty, reason: 'không gửi gì');
      expect(trongThe('CG002', find.text('Đang pha')), findsOneWidget);
      expect(trongThe('CG002', find.text('Báo xong')), findsOneWidget);
      expect(find.text('CG002: Đang pha'), findsOneWidget);
      // Dòng kia không đổi.
      expect(trongThe('CG003', find.text('Đang pha')), findsOneWidget);
      expect(
        mayChu.soLanTai,
        1,
        reason: 'cập nhật dòng, không tải lại cả danh sách',
      );

      await tester.tap(trongThe('CG002', find.text('Báo xong')));
      await tester.pumpAndSettle();
      expect(mayChu.cacLanBam.last.url.path, endsWith('/orders/4/ready'));
      expect(trongThe('CG002', find.text('Đã xong, chờ lấy')), findsOneWidget);
      expect(trongThe('CG002', find.byType(FilledButton)), findsNothing);
      expect(trongThe('CG002', find.text('Chờ khách lấy')), findsOneWidget);
    },
  );

  testWidgets('bấm liên tục: nút của dòng đó khóa, chỉ gửi MỘT lần', (
    tester,
  ) async {
    final cho = Completer<void>();
    await moMan(
      tester,
      xuLy: (r) async {
        if (r.method == 'POST') await cho.future;
        return mayChu.xuLy(r);
      },
    );
    await tester.pumpAndSettle();

    await tester.tap(trongThe('CG002', find.text('Nhận đơn')));
    await tester.pump();
    final nut = tester.widget<FilledButton>(
      trongThe('CG002', find.byType(FilledButton)),
    );
    expect(nut.onPressed, isNull, reason: 'đang chờ thì khóa nút');
    for (var i = 0; i < 5; i++) {
      await tester.tap(
        trongThe('CG002', find.byType(FilledButton)),
        warnIfMissed: false,
      );
      await tester.pump();
    }
    // Dòng khác vẫn bấm được.
    expect(
      tester
          .widget<FilledButton>(trongThe('CG003', find.byType(FilledButton)))
          .onPressed,
      isNotNull,
    );
    cho.complete();
    await tester.pumpAndSettle();

    expect(mayChu.cacLanBam, hasLength(1));
    expect(trongThe('CG002', find.text('Đang pha')), findsOneWidget);
  });

  testWidgets(
    'người khác đã nhận đơn (409): báo câu của máy chủ rồi tải lại danh sách',
    (tester) async {
      await moMan(tester);
      await tester.pumpAndSettle();
      // Một nhân viên khác vừa nhận CG002 trên máy của họ.
      mayChu.cacDon.first['status'] = 'preparing';

      await tester.tap(trongThe('CG002', find.text('Nhận đơn')));
      await tester.pumpAndSettle();

      expect(find.text('CG002: Đã có người nhận đơn này.'), findsOneWidget);
      expect(mayChu.soLanTai, 2, reason: 'tải lại');
      expect(trongThe('CG002', find.text('Đang pha')), findsOneWidget);
    },
  );

  testWidgets(
    'bấm khi mất mạng: báo, dòng giữ nguyên, không tải lại; bấm lại được',
    (tester) async {
      var hong = false;
      await moMan(
        tester,
        xuLy: (r) async {
          if (hong) throw Exception('mất mạng');
          return mayChu.xuLy(r);
        },
      );
      await tester.pumpAndSettle();

      hong = true;
      await tester.tap(trongThe('CG002', find.text('Nhận đơn')));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Chưa kết nối được máy chủ, đơn CG002 chưa đổi. Bạn bấm lại nhé.',
        ),
        findsOneWidget,
      );
      expect(trongThe('CG002', find.text('Chờ nhận')), findsOneWidget);

      hong = false;
      await tester.tap(trongThe('CG002', find.text('Nhận đơn')));
      await tester.pumpAndSettle();
      expect(trongThe('CG002', find.text('Đang pha')), findsOneWidget);
    },
  );

  testWidgets('không có đơn nào: báo rõ, có nút Tải lại', (tester) async {
    await moMan(tester, xuLy: (r) async => _json(200, {'data': []}));
    await tester.pumpAndSettle();
    expect(find.text('Chưa có đơn nào cần làm'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Tải lại'), findsOneWidget);
  });

  testWidgets('lỗi mạng lần đầu: báo tiếng Việt, "Thử lại" tải được', (
    tester,
  ) async {
    var hong = true;
    await moMan(
      tester,
      xuLy: (r) async {
        if (hong) throw Exception('mất mạng');
        return mayChu.xuLy(r);
      },
    );
    await tester.pumpAndSettle();
    expect(find.text('Chưa kết nối được máy chủ'), findsOneWidget);

    hong = false;
    await tester.tap(find.text('Thử lại'));
    await tester.pumpAndSettle();
    expect(find.text('CG002'), findsOneWidget);
  });

  testWidgets(
    'máy chủ từ chối (403, ví dụ tài khoản không còn là nhân viên): hiện câu của máy chủ',
    (tester) async {
      await moMan(
        tester,
        xuLy: (r) async =>
            _loi(403, 'FORBIDDEN', 'Bạn không có quyền làm việc này.'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Bạn không có quyền làm việc này.'), findsOneWidget);
    },
  );

  testWidgets('tải lại mà mất mạng: giữ danh sách cũ kèm "Chưa cập nhật"', (
    tester,
  ) async {
    var hong = false;
    await moMan(
      tester,
      xuLy: (r) async {
        if (hong) throw Exception('mất mạng');
        return mayChu.xuLy(r);
      },
    );
    await tester.pumpAndSettle();

    hong = true;
    await tester.tap(find.byTooltip('Tải lại'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Chưa cập nhật'), findsOneWidget);
    expect(find.text('CG002'), findsOneWidget);
  });

  group('khung tab theo vai trò', () {
    Future<void> moKhung(WidgetTester tester, String role) async {
      tester.view.physicalSize = const Size(360 * 3, 720 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final phien = Phien(
        kho: KhoVeBoNho(
          DuLieuVe(
            accessToken: 'a',
            refreshToken: 'r',
            email: 'thu@example.com',
            role: role,
          ),
        ),
        // Máy chủ giả không có món, không có đơn.
        httpClient: MockClient(
          (r) async => r.url.path.endsWith('/menu')
              ? _json(200, {
                  'data': {'categories': [], 'rules': {}},
                })
              : _json(200, {'data': []}),
        ),
      );
      await phien.khoiDong();
      final gio = GioHangMay(kho: KhoGioBoNho());
      await gio.khoiDong('thu@example.com');
      await tester.pumpWidget(
        PhienScope(
          phien: phien,
          child: GioScope(
            gio: gio,
            child: MaterialApp(theme: giaoDienSang(), home: const KhungChinh()),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    Finder tab(String ten) => find.descendant(
      of: find.byType(NavigationBar),
      matching: find.text(ten),
    );

    for (final role in ['staff', 'owner']) {
      testWidgets('$role: tab Đơn của quán và Hồ sơ; không có tab của khách', (
        tester,
      ) async {
        await moKhung(tester, role);
        expect(tab('Đơn của quán'), findsOneWidget);
        expect(tab('Hồ sơ'), findsOneWidget);
        expect(tab('Trang chủ'), findsNothing);
        expect(tab('Điểm'), findsNothing);
        expect(find.text('Chưa có đơn nào cần làm'), findsOneWidget);
      });
    }

    testWidgets('khách: 4 tab của khách, KHÔNG thấy Đơn của quán', (
      tester,
    ) async {
      await moKhung(tester, 'customer');
      expect(tab('Trang chủ'), findsOneWidget);
      expect(tab('Lịch sử'), findsOneWidget);
      expect(tab('Điểm'), findsOneWidget);
      expect(tab('Hồ sơ'), findsOneWidget);
      expect(find.text('Đơn của quán'), findsNothing);
    });
  });
}
