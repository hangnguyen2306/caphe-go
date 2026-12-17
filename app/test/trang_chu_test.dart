// Kiểm tra màn Trang chủ với máy chủ giả: đủ bốn trạng thái, lọc nhóm, tìm tên.
// Khung màn 360 × 720 để bắt lỗi tràn giao diện.
import 'dart:async';
import 'dart:convert';

import 'package:ca_phe_go/api/kho_ve.dart';
import 'package:ca_phe_go/gio_hang.dart';
import 'package:ca_phe_go/models/gio_hang.dart';
import 'package:ca_phe_go/phien.dart';
import 'package:ca_phe_go/screens/trang_chu.dart';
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

Map<String, dynamic> _mon(int id, String ten, int gia) => {
  'id': id,
  'name': ten,
  'description': null,
  'base_price': gia,
  'image_url': null,
  'options': {'size': [], 'ice': [], 'sugar': []},
};

const _rules = {'open_time': '06:30', 'close_time': '21:00'};

Map<String, dynamic> _thucDon(List<Map<String, dynamic>> nhom) => {
  'data': {'categories': nhom, 'rules': _rules},
};

final _caPhe = {
  'id': 1,
  'name': 'Cà phê',
  'products': [
    _mon(4, 'Cà phê sữa đá', 29000),
    _mon(5, 'Cà phê đen đá', 25000),
  ],
};
final _tra = {
  'id': 2,
  'name': 'Trà',
  'products': [_mon(8, 'Trà đào cam sả', 35000)],
};

/// "Bây giờ" của các bài: 9:00 sáng 15/12/2026 giờ Việt Nam.
final _bayGio = DateTime.utc(2026, 12, 15, 2, 0);

/// Một dòng của danh sách đơn (việc 9), giờ lấy theo giờ quốc tế (UTC).
Map<String, dynamic> _dong(int id, String ma, String status, String gioLay) => {
  'id': id,
  'order_code': ma,
  'status': status,
  'total_amount': 50000,
  'pickup_at': gioLay,
  'created_at': gioLay,
};

void main() {
  late List<Uri> cacLanGoi;
  late List<Uri> cacLanGoiDon;
  late GioHangMay gio;

  /// Đơn của khách theo trạng thái, để máy chủ giả trả cho `GET /orders?status=...`.
  late Map<String, List<Map<String, dynamic>>> donTheoTrangThai;

  /// Máy chủ giả của việc 9 và việc 10.
  http.Response mayChuDon(http.Request r) {
    cacLanGoiDon.add(r.url);
    final id = int.tryParse(r.url.pathSegments.last);
    if (id != null) {
      final dong = donTheoTrangThai.values
          .expand((d) => d)
          .firstWhere((d) => d['id'] == id);
      return _json(200, {
        'data': {
          ...dong,
          'payment_method': 'cash',
          'items': [
            {'product_name': 'Cà phê sữa đá', 'quantity': 1},
          ],
        },
      });
    }
    final status = r.url.queryParameters['status'];
    return _json(200, {'data': donTheoTrangThai[status] ?? []});
  }

  /// Máy chủ giả: trả theo category_id và q như máy chủ thật.
  Future<http.Response> mayChuGia(http.Request r) async {
    if (r.url.path.contains('/orders')) return mayChuDon(r);
    cacLanGoi.add(r.url);
    final nhomId = int.tryParse(r.url.queryParameters['category_id'] ?? '');
    final q = (r.url.queryParameters['q'] ?? '').toLowerCase();
    final nhom = <Map<String, dynamic>>[];
    for (final n in [_caPhe, _tra]) {
      if (nhomId != null && n['id'] != nhomId) continue;
      final mon = (n['products'] as List)
          .cast<Map<String, dynamic>>()
          .where((m) => (m['name'] as String).toLowerCase().contains(q))
          .toList();
      if (mon.isNotEmpty) nhom.add({...n, 'products': mon});
    }
    return _json(200, _thucDon(nhom));
  }

  Future<void> moMan(
    WidgetTester tester,
    Future<http.Response> Function(http.Request) xuLy, {
    Map<String, List<Map<String, dynamic>>> don = const {},
  }) async {
    tester.view.physicalSize = const Size(360 * 3, 720 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    cacLanGoi = [];
    cacLanGoiDon = [];
    donTheoTrangThai = {...don};
    final phien = Phien(
      kho: KhoVeBoNho(),
      httpClient: MockClient((r) => xuLy(r)),
    );
    gio = GioHangMay(kho: KhoGioBoNho());
    await gio.khoiDong('lan@example.com');
    await tester.pumpWidget(
      PhienScope(
        phien: phien,
        child: GioScope(
          gio: gio,
          child: MaterialApp(
            theme: giaoDienSang(),
            home: TrangChu(bayGio: () => _bayGio),
          ),
        ),
      ),
    );
  }

  testWidgets('đang tải: hiện vòng quay và chữ "Đang tải thực đơn…"', (
    tester,
  ) async {
    final cho = Completer<http.Response>();
    await moMan(tester, (r) => cho.future);

    expect(find.text('Đang tải thực đơn…'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    cho.complete(_json(200, _thucDon([_caPhe])));
    await tester.pumpAndSettle();
    expect(find.text('Đang tải thực đơn…'), findsNothing);
  });

  testWidgets('có món: hiện hết món, giá dạng 29.000 đ, nhóm và nút lọc', (
    tester,
  ) async {
    await moMan(tester, mayChuGia);
    await tester.pumpAndSettle();

    expect(find.text('Cà phê sữa đá'), findsOneWidget);
    expect(find.text('29.000 đ'), findsOneWidget);
    expect(find.text('Trà đào cam sả'), findsOneWidget);
    // Nút lọc: Tất cả rồi các nhóm.
    expect(find.widgetWithText(ChoiceChip, 'Tất cả'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'Cà phê'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'Trà'), findsOneWidget);
    // Giờ mở cửa lấy từ luật của máy chủ.
    expect(find.text('Mở cửa 6:30 – 21:00'), findsOneWidget);
    // Một lần gọi, không có phân trang.
    expect(cacLanGoi, hasLength(1));
    expect(cacLanGoi.single.queryParameters, isEmpty);
  });

  testWidgets('bấm nhóm: gọi lại với category_id; bấm Tất cả: bỏ lọc', (
    tester,
  ) async {
    await moMan(tester, mayChuGia);
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(ChoiceChip, 'Trà'));
    await tester.pumpAndSettle();
    expect(cacLanGoi.last.queryParameters, {'category_id': '2'});
    expect(find.text('Trà đào cam sả'), findsOneWidget);
    expect(find.text('Cà phê sữa đá'), findsNothing);
    // Các nút lọc vẫn đủ dù máy chủ chỉ trả nhóm đang lọc.
    expect(find.widgetWithText(ChoiceChip, 'Cà phê'), findsOneWidget);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Tất cả'));
    await tester.pumpAndSettle();
    expect(cacLanGoi.last.queryParameters, isEmpty);
    expect(find.text('Cà phê sữa đá'), findsOneWidget);
  });

  testWidgets('gõ tìm: chờ gõ xong rồi mới gọi một lần với q', (tester) async {
    await moMan(tester, mayChuGia);
    await tester.pumpAndSettle();
    final truoc = cacLanGoi.length;

    await tester.enterText(find.byType(TextField), 'tra');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.enterText(find.byType(TextField), 'trà');
    await tester.pump(const Duration(milliseconds: 100));
    expect(cacLanGoi.length, truoc, reason: 'chưa gõ xong thì chưa gọi');

    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(cacLanGoi.length, truoc + 1);
    expect(cacLanGoi.last.queryParameters, {'q': 'trà'});
    expect(find.text('Trà đào cam sả'), findsOneWidget);
    expect(find.text('Cà phê sữa đá'), findsNothing);
  });

  testWidgets('không tìm thấy: báo rõ, nút "Xem tất cả" xóa lọc và tải lại', (
    tester,
  ) async {
    await moMan(tester, mayChuGia);
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'khongco');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();

    expect(find.text('Không tìm thấy món nào'), findsOneWidget);
    expect(find.text('Xem tất cả'), findsOneWidget);

    await tester.tap(find.text('Xem tất cả'));
    await tester.pumpAndSettle();

    expect(find.text('Không tìm thấy món nào'), findsNothing);
    expect(find.text('Cà phê sữa đá'), findsOneWidget);
    expect(cacLanGoi.last.queryParameters, isEmpty);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      isEmpty,
    );
  });

  testWidgets('lỗi mạng: báo bằng tiếng Việt, "Thử lại" tải lại được', (
    tester,
  ) async {
    var hong = true;
    await moMan(tester, (r) async {
      if (hong) throw Exception('mất mạng');
      return mayChuGia(r);
    });
    await tester.pumpAndSettle();

    expect(find.text('Chưa kết nối được máy chủ'), findsOneWidget);
    expect(find.text('Thử lại'), findsOneWidget);
    expect(find.text('Cà phê sữa đá'), findsNothing);

    hong = false;
    await tester.tap(find.text('Thử lại'));
    await tester.pumpAndSettle();

    expect(find.text('Chưa kết nối được máy chủ'), findsNothing);
    expect(find.text('Cà phê sữa đá'), findsOneWidget);
  });

  testWidgets('máy chủ trả lỗi: hiện đúng câu tiếng Việt của máy chủ', (
    tester,
  ) async {
    await moMan(
      tester,
      (r) async => _json(500, {
        'error': {
          'code': 'SERVER_ERROR',
          'message': 'Máy chủ đang gặp sự cố, thử lại sau.',
        },
      }),
    );
    await tester.pumpAndSettle();

    expect(find.text('Máy chủ đang gặp sự cố, thử lại sau.'), findsOneWidget);
    expect(find.text('Thử lại'), findsOneWidget);
  });

  testWidgets(
    'trả lời về muộn của lần gọi cũ bị bỏ, không ghi đè kết quả mới',
    (tester) async {
      final cho = Completer<http.Response>();
      await moMan(tester, (r) {
        if (r.url.queryParameters['category_id'] == '1') {
          return cho.future; // chậm
        }
        return mayChuGia(r);
      });
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(ChoiceChip, 'Cà phê')); // gọi chậm
      await tester.pump();
      await tester.tap(
        find.widgetWithText(ChoiceChip, 'Trà'),
      ); // gọi mới, nhanh
      await tester.pumpAndSettle();
      expect(find.text('Trà đào cam sả'), findsOneWidget);

      // Trả lời chậm về sau cùng: không được thay màn đang đúng.
      cho.complete(_json(200, _thucDon([_caPhe])));
      await tester.pumpAndSettle();
      expect(find.text('Trà đào cam sả'), findsOneWidget);
      expect(find.text('Cà phê sữa đá'), findsNothing);
    },
  );

  testWidgets(
    'nút giỏ ở góc trên: trống thì không có số; có món thì hiện số ly; bấm mở Giỏ hàng',
    (tester) async {
      await moMan(tester, mayChuGia);
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.shopping_cart_outlined), findsOneWidget);
      expect(find.byType(Badge), findsOneWidget);
      expect(tester.widget<Badge>(find.byType(Badge)).isLabelVisible, isFalse);

      await gio.them(
        const DongGio(monId: 4, tenMon: 'Cà phê sữa đá', soLuong: 2, size: 'M'),
      );
      await gio.them(
        const DongGio(monId: 8, tenMon: 'Trà đào cam sả', soLuong: 1),
      );
      await tester.pump();
      expect(tester.widget<Badge>(find.byType(Badge)).isLabelVisible, isTrue);
      expect(find.text('3'), findsOneWidget, reason: 'tổng số ly trong giỏ');

      await tester.tap(find.byIcon(Icons.shopping_cart_outlined));
      await tester.pumpAndSettle();
      expect(find.text('Giỏ hàng'), findsWidgets);
      // Giỏ có món nhưng máy chủ giả này không trả giá: màn vẫn hiện món, không vỡ.
      expect(find.text('Cà phê sữa đá'), findsOneWidget);
    },
  );

  group('thanh "Đơn đang làm"', () {
    testWidgets('không có đơn đang làm: không có thanh', (tester) async {
      await moMan(tester, mayChuGia);
      await tester.pumpAndSettle();
      expect(find.textContaining('Đơn đang làm'), findsNothing);
      expect(find.text('Cà phê sữa đá'), findsOneWidget);
    });

    testWidgets(
      'lọc đúng 4 trạng thái chưa xong (không hỏi đơn đã hủy); hiện đơn lấy sớm nhất hôm nay; bỏ đơn kẹt từ hôm trước',
      (tester) async {
        await moMan(
          tester,
          mayChuGia,
          don: {
            'preparing': [
              // Kẹt ở Đang pha từ hôm trước (máy chủ chưa có "đã lấy"): không hiện.
              _dong(1, 'CGCU', 'preparing', '2026-12-14T03:00:00.000Z'),
              _dong(3, 'CGSAU', 'preparing', '2026-12-15T04:00:00.000Z'),
            ],
            'awaiting_accept': [
              _dong(2, 'CGSOM', 'awaiting_accept', '2026-12-15T02:30:00.000Z'),
            ],
          },
        );
        await tester.pumpAndSettle();

        final cacTrangThai = cacLanGoiDon
            .map((u) => u.queryParameters['status'])
            .toSet();
        expect(cacTrangThai, {
          'awaiting_payment',
          'awaiting_accept',
          'preparing',
          'ready',
        });
        expect(find.text('Đơn đang làm · CGSOM'), findsOneWidget);
        expect(
          find.text('Chờ nhận · lấy lúc 09:30 · và 1 đơn khác'),
          findsOneWidget,
        );
        expect(find.textContaining('CGCU'), findsNothing);
      },
    );

    testWidgets(
      'bấm thanh: mở Theo dõi đơn của đơn đó; đơn đã xong/hủy rồi quay lại thì thanh biến mất',
      (tester) async {
        await moMan(
          tester,
          mayChuGia,
          don: {
            'preparing': [
              _dong(3, 'CGSAU', 'preparing', '2026-12-15T04:00:00.000Z'),
            ],
          },
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Đơn đang làm · CGSAU'));
        await tester.pumpAndSettle();
        expect(cacLanGoiDon.last.path, endsWith('/orders/3'));
        expect(find.text('Theo dõi đơn'), findsOneWidget);
        expect(find.text('CGSAU'), findsOneWidget);

        // Trong lúc đó đơn bị hủy: không còn ở các trạng thái chưa xong.
        donTheoTrangThai = {
          'cancelled': [
            _dong(3, 'CGSAU', 'cancelled', '2026-12-15T04:00:00.000Z'),
          ],
        };
        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(find.textContaining('Đơn đang làm'), findsNothing);
      },
    );

    testWidgets(
      'hỏi đơn bị lỗi (mất mạng, tài khoản nhân viên bị 403): không có thanh, thực đơn vẫn hiện',
      (tester) async {
        await moMan(tester, (r) async {
          if (r.url.path.contains('/orders')) {
            return _json(403, {
              'error': {
                'code': 'FORBIDDEN',
                'message': 'Bạn không có quyền làm việc này.',
              },
            });
          }
          return mayChuGia(r);
        });
        await tester.pumpAndSettle();
        expect(find.textContaining('Đơn đang làm'), findsNothing);
        expect(find.text('Bạn không có quyền làm việc này.'), findsNothing);
        expect(find.text('Cà phê sữa đá'), findsOneWidget);
      },
    );
  });
}
