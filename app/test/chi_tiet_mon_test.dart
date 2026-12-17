// Kiểm tra màn Chi tiết món với máy chủ giả: 4 trạng thái, chọn lựa chọn đổi giá,
// món tạm hết khóa nút, thông báo khi thêm vào giỏ. Khung màn 360 × 720.
import 'dart:async';
import 'dart:convert';

import 'package:ca_phe_go/api/kho_ve.dart';
import 'package:ca_phe_go/gio_hang.dart';
import 'package:ca_phe_go/models/thuc_don.dart';
import 'package:ca_phe_go/phien.dart';
import 'package:ca_phe_go/screens/chi_tiet_mon.dart';
import 'package:ca_phe_go/theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

http.Response _json(int status, Object body) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

Map<String, dynamic> _lc(int id, String ten, int phuThu) => {
  'id': id,
  'name': ten,
  'extra_price': phuThu,
};

Map<String, dynamic> _chiTiet({
  Map<String, dynamic>? tuyChon,
  int minQ = 1,
  int maxQ = 20,
}) => {
  'data': {
    'id': 4,
    'name': 'Cà phê sữa đá',
    'description': 'Cà phê phin pha sữa đặc.',
    'base_price': 29000,
    'image_url': null,
    'category': {'id': 1, 'name': 'Cà phê'},
    'options':
        tuyChon ??
        {
          'size': [_lc(1, 'M', 0), _lc(2, 'L', 10000)],
          'ice': [_lc(3, 'Bình thường', 0), _lc(4, 'Ít đá', 0)],
          'sugar': [_lc(5, '100%', 0), _lc(6, '50%', 0)],
        },
    'rules': {'min_quantity': minQ, 'max_quantity': maxQ},
  },
};

const _mon = Mon(id: 4, ten: 'Cà phê sữa đá', gia: 29000);
const _tamHet = {
  'error': {
    'code': 'PRODUCT_NOT_FOUND',
    'message': 'Món này tạm hết hoặc không còn bán.',
  },
};

void main() {
  late List<Uri> cacLanGoi;
  late GioHangMay gio;

  Future<void> moMan(
    WidgetTester tester,
    Future<http.Response> Function(http.Request) xuLy,
  ) async {
    tester.view.physicalSize = const Size(360 * 3, 720 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    cacLanGoi = [];
    final phien = Phien(
      kho: KhoVeBoNho(),
      httpClient: MockClient((r) {
        cacLanGoi.add(r.url);
        return xuLy(r);
      }),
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
            home: const ChiTietMon(mon: _mon),
          ),
        ),
      ),
    );
  }

  FilledButton nutThemVaoGio(WidgetTester tester) =>
      tester.widget<FilledButton>(
        find.ancestor(
          of: find.textContaining('Thêm vào giỏ'),
          matching: find.byType(FilledButton),
        ),
      );

  testWidgets('đang tải: hiện vòng quay, chưa có nút đặt', (tester) async {
    final cho = Completer<http.Response>();
    await moMan(tester, (r) => cho.future);

    expect(find.text('Đang tải món…'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.textContaining('Thêm vào giỏ'), findsNothing);

    cho.complete(_json(200, _chiTiet()));
    await tester.pumpAndSettle();
    expect(find.text('Đang tải món…'), findsNothing);
  });

  testWidgets(
    'có món: gọi đúng địa chỉ, hiện tên, giá, mô tả và các nhóm lựa chọn',
    (tester) async {
      await moMan(tester, (r) async => _json(200, _chiTiet()));
      await tester.pumpAndSettle();

      expect(cacLanGoi.single.path, endsWith('/menu/4'));
      expect(find.text('Cà phê sữa đá'), findsOneWidget);
      expect(find.text('29.000 đ'), findsOneWidget);
      expect(find.text('Cà phê phin pha sữa đặc.'), findsOneWidget);
      for (final nhom in ['Size', 'Đá', 'Đường']) {
        expect(find.text(nhom), findsOneWidget);
      }
      // L có phụ thu 10.000 đ hiện ngay trên nút chọn.
      expect(find.widgetWithText(ChoiceChip, 'L (+10.000 đ)'), findsOneWidget);
      // Mặc định chọn lựa chọn đầu: giá trên nút = giá gốc.
      expect(find.text('Thêm vào giỏ · 29.000 đ'), findsOneWidget);
      expect(nutThemVaoGio(tester).onPressed, isNotNull);
    },
  );

  testWidgets(
    'chọn size L: giá trên nút tăng 10.000 đ; chọn lại M: về như cũ',
    (tester) async {
      await moMan(tester, (r) async => _json(200, _chiTiet()));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(ChoiceChip, 'L (+10.000 đ)'));
      await tester.pump();
      expect(find.text('Thêm vào giỏ · 39.000 đ'), findsOneWidget);

      await tester.tap(find.widgetWithText(ChoiceChip, 'M'));
      await tester.pump();
      expect(find.text('Thêm vào giỏ · 29.000 đ'), findsOneWidget);
    },
  );

  testWidgets(
    'đá và đường không phụ thu thì giá không đổi; số lượng nhân giá, có giới hạn',
    (tester) async {
      await moMan(tester, (r) async => _json(200, _chiTiet(minQ: 1, maxQ: 3)));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(ChoiceChip, 'Ít đá'));
      await tester.tap(find.widgetWithText(ChoiceChip, '50%'));
      await tester.pump();
      expect(find.text('Thêm vào giỏ · 29.000 đ'), findsOneWidget);

      await tester.tap(find.widgetWithText(ChoiceChip, 'L (+10.000 đ)'));
      // Nút − mờ ở mức tối thiểu.
      IconButton tru() => tester.widget<IconButton>(
        find.widgetWithIcon(IconButton, Icons.remove),
      );
      IconButton cong() =>
          tester.widget<IconButton>(find.widgetWithIcon(IconButton, Icons.add));
      expect(tru().onPressed, isNull);

      // Ở khung 360 × 720 hàng Số lượng nằm dưới nếp gập: cuộn tới đó rồi mới bấm.
      await tester.ensureVisible(find.byIcon(Icons.add));
      await tester.pump();
      await tester.tap(find.byIcon(Icons.add));
      await tester.pump();
      expect(
        find.text('Thêm vào giỏ · 78.000 đ'),
        findsOneWidget,
      ); // 2 × 39.000
      expect(tru().onPressed, isNotNull);

      await tester.tap(find.byIcon(Icons.add));
      await tester.pump();
      // Nút + mờ ở mức tối đa do máy chủ báo (3).
      expect(cong().onPressed, isNull);
      expect(find.text('Thêm vào giỏ · 117.000 đ'), findsOneWidget);
    },
  );

  testWidgets('món không có size: không hiện nhóm Size, tên vẫn đúng', (
    tester,
  ) async {
    await moMan(
      tester,
      (r) async => _json(
        200,
        _chiTiet(
          tuyChon: {
            'size': [],
            'ice': [_lc(3, 'Bình thường', 0)],
            'sugar': [],
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Size'), findsNothing);
    expect(find.text('Đường'), findsNothing);
    expect(find.text('Đá'), findsOneWidget);
    expect(find.text('Thêm vào giỏ · 29.000 đ'), findsOneWidget);
  });

  testWidgets(
    'bấm Thêm vào giỏ: lưu vào giỏ, báo ngắn, ở lại màn, không gửi gì lên máy chủ',
    (tester) async {
      await moMan(tester, (r) async => _json(200, _chiTiet()));
      await tester.pumpAndSettle();
      final soLanGoi = cacLanGoi.length;

      await tester.tap(find.widgetWithText(ChoiceChip, 'L (+10.000 đ)'));
      await tester.tap(find.widgetWithText(ChoiceChip, 'Ít đá'));
      await tester.tap(find.widgetWithText(ChoiceChip, '50%'));
      await tester.pump();
      await tester.tap(find.textContaining('Thêm vào giỏ'));
      await tester.pump();

      expect(
        find.text('Đã thêm Cà phê sữa đá, size L vào giỏ'),
        findsOneWidget,
      );
      expect(find.text('Chi tiết món'), findsOneWidget); // vẫn ở màn
      expect(
        cacLanGoi.length,
        soLanGoi,
        reason: 'thêm vào giỏ không gọi máy chủ',
      );
      // Giỏ lưu đúng món, size, đá, đường, số lượng (và không có giá).
      final d = gio.cacDong.single;
      expect(
        (d.monId, d.tenMon, d.size, d.da, d.duong, d.soLuong),
        (4, 'Cà phê sữa đá', 'L', 'Ít đá', '50%', 1),
      );
      expect(d.toJson().keys.any((k) => k.contains('gia')), isFalse);
    },
  );

  testWidgets(
    'thêm cùng món cùng lựa chọn hai lần: gộp số lượng; quá 20: giữ ở 20 và báo',
    (tester) async {
      await moMan(tester, (r) async => _json(200, _chiTiet()));
      await tester.pumpAndSettle();

      await tester.tap(find.textContaining('Thêm vào giỏ'));
      await tester.pump();
      await tester.tap(find.textContaining('Thêm vào giỏ'));
      await tester.pump();
      expect(gio.cacDong, hasLength(1));
      expect(gio.cacDong.single.soLuong, 2);
      expect(gio.tongSoLy, 2);

      // Còn thêm được: đưa lên 19 rồi thêm 3 ly thì vượt 20.
      await gio.doiSoLuong(gio.cacDong.single.khoa, 19);
      await tester.ensureVisible(find.byIcon(Icons.add));
      await tester.pump();
      for (var i = 0; i < 2; i++) {
        await tester.tap(find.byIcon(Icons.add));
        await tester.pump();
      }
      await tester.tap(find.textContaining('Thêm vào giỏ'));
      await tester.pump();
      expect(gio.cacDong.single.soLuong, 20);
      expect(find.textContaining('Mỗi món tối đa 20 ly'), findsOneWidget);
    },
  );

  testWidgets(
    'món tạm hết (404): hiện "Món tạm hết", khóa nút, vẫn thấy tên và giá',
    (tester) async {
      await moMan(tester, (r) async => _json(404, _tamHet));
      await tester.pumpAndSettle();

      expect(find.text('Món tạm hết'), findsOneWidget);
      expect(find.text('Cà phê sữa đá'), findsOneWidget);
      expect(find.text('29.000 đ'), findsOneWidget);
      expect(find.byType(ChoiceChip), findsNothing);
      expect(nutThemVaoGio(tester).onPressed, isNull, reason: 'nút bị khóa');
      expect(find.text('Xem món khác'), findsOneWidget);
      // Bấm vào nút bị khóa cũng không hiện thông báo.
      await tester.tap(
        find.textContaining('Thêm vào giỏ'),
        warnIfMissed: false,
      );
      await tester.pump();
      expect(find.textContaining('Đã thêm'), findsNothing);
      expect(gio.trong, isTrue);
    },
  );

  testWidgets('lỗi mạng: báo bằng tiếng Việt, "Thử lại" tải lại được', (
    tester,
  ) async {
    var hong = true;
    await moMan(tester, (r) async {
      if (hong) throw Exception('mất mạng');
      return _json(200, _chiTiet());
    });
    await tester.pumpAndSettle();

    expect(find.text('Chưa kết nối được máy chủ'), findsOneWidget);
    expect(find.text('Thử lại'), findsOneWidget);
    expect(find.textContaining('Thêm vào giỏ'), findsNothing);

    hong = false;
    await tester.tap(find.text('Thử lại'));
    await tester.pumpAndSettle();

    expect(find.text('Chưa kết nối được máy chủ'), findsNothing);
    expect(find.text('Thêm vào giỏ · 29.000 đ'), findsOneWidget);
  });

  testWidgets('máy chủ trả lỗi khác: hiện đúng câu của máy chủ kèm Thử lại', (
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
    expect(find.text('Món tạm hết'), findsNothing);
  });

  testWidgets(
    'máy chủ có giá mới hơn danh sách: màn hiện và tính theo giá mới',
    (tester) async {
      final moi = _chiTiet();
      // Danh sách ở Trang chủ còn ghi 29.000 đ.
      (moi['data'] as Map<String, dynamic>)['base_price'] = 31000;
      await moMan(tester, (r) async => _json(200, moi));
      await tester.pumpAndSettle();

      expect(find.text('31.000 đ'), findsOneWidget);
      expect(find.text('29.000 đ'), findsNothing);
      expect(find.text('Thêm vào giỏ · 31.000 đ'), findsOneWidget);
    },
  );
}
