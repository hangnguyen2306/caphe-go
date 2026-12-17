// Kiểm tra màn Theo dõi đơn tự cập nhật qua kênh báo tin trực tiếp (WebSocket), với kênh giả:
// bài kiểm tra đóng vai máy chủ, gửi tin, cắt kết nối, đóng kênh với mã 4401/4403.
// Đồng hồ của bài kiểm tra là đồng hồ giả, nên "chờ 1 giây rồi nối lại" thử được ngay.
import 'dart:async';
import 'dart:convert';

import 'package:ca_phe_go/api/kenh_bao_tin.dart';
import 'package:ca_phe_go/api/kho_ve.dart';
import 'package:ca_phe_go/phien.dart';
import 'package:ca_phe_go/screens/theo_doi_don.dart';
import 'package:ca_phe_go/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

const _matKetNoi = 'Mất kết nối, đang nối lại…';

http.Response _json(int status, Object body) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

Map<String, dynamic> _don(String status) => {
  'data': {
    'id': 7,
    'order_code': 'CG7K2M9',
    'status': status,
    'payment_method': 'cash',
    'pickup_at': '2026-12-15T02:30:00.000Z',
    'items': [
      {'product_name': 'Cà phê đen đá', 'quantity': 2},
    ],
    'total_amount': 50000,
    'cancel_reason': null,
  },
};

Map<String, dynamic> _tin(
  String status, {
  int donId = 7,
  String event = 'changed',
  String? lyDo,
}) => {
  'type': 'order_status',
  'event': event,
  'data': {
    'order_id': donId,
    'order_code': 'CG7K2M9',
    'status': status,
    'cancel_reason': lyDo,
  },
};

/// Kết nối giả: ghi lại tin app gửi; bài kiểm tra gửi tin xuống hoặc đóng kênh thay máy chủ.
class _KetNoiGia implements KetNoiWs {
  _KetNoiGia(this.diaChi);

  final Uri diaChi;
  final _tin = StreamController<dynamic>();
  final daGui = <Map<String, dynamic>>[];
  int? _maDong;
  bool daDong = false;

  @override
  Future<void> get sanSang => Future.value();

  @override
  Stream<dynamic> get tin => _tin.stream;

  @override
  int? get maDong => _maDong;

  @override
  void gui(String tin) =>
      daGui.add(Map<String, dynamic>.from(jsonDecode(tin) as Map));

  @override
  Future<void> dong() async {
    daDong = true;
    if (!_tin.isClosed) unawaited(_tin.close());
  }

  void mayChuGui(Map<String, dynamic> m) => _tin.add(jsonEncode(m));

  void baoSanSang() => mayChuGui({
    'type': 'ready',
    'data': {
      'watch': [7],
    },
  });

  /// Máy chủ đóng kênh (1006: mất kết nối, 4401: vé hết hạn, 4403: không có quyền).
  void mayChuDong(int ma) {
    _maDong = ma;
    _tin.close();
  }
}

void main() {
  late List<_KetNoiGia> cacKetNoi;
  late List<http.Request> cacYeuCau;
  late String trangThaiDon;

  Future<void> moMan(
    WidgetTester tester, {
    String role = 'customer',
    bool taiLoiLanDau = false,
  }) async {
    tester.view.physicalSize = const Size(360 * 3, 720 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    cacKetNoi = [];
    cacYeuCau = [];
    trangThaiDon = 'awaiting_accept';
    var hong = taiLoiLanDau;
    final phien = Phien(
      kho: KhoVeBoNho(
        DuLieuVe(
          accessToken: 've-ngan-1',
          refreshToken: 've-dai-1',
          email: 'lan@example.com',
          role: role,
        ),
      ),
      httpClient: MockClient((r) async {
        cacYeuCau.add(r);
        if (r.url.path.endsWith('/auth/refresh')) {
          return _json(200, {
            'data': {
              'access_token': 've-ngan-2',
              'refresh_token': 've-dai-2',
              'user': {'email': 'lan@example.com', 'role': role},
            },
          });
        }
        if (hong) {
          hong = false;
          throw Exception('mất mạng');
        }
        return _json(200, _don(trangThaiDon));
      }),
    );
    await phien.khoiDong();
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
                    builder: (_) => TheoDoiDon(
                      donId: 7,
                      moKetNoi: (diaChi) {
                        final k = _KetNoiGia(diaChi);
                        cacKetNoi.add(k);
                        return k;
                      },
                    ),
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
    await tester.pumpAndSettle();
  }

  /// Tin của kênh tới sau khung hình đang vẽ: vẽ thêm một khung để thấy thay đổi.
  /// (Không dùng pumpAndSettle được khi đang có vòng quay "đang nối lại".)
  Future<void> choTin(WidgetTester tester) async {
    await tester.pump();
    await tester.pump();
  }

  int soLanTaiDon() =>
      cacYeuCau.where((r) => r.url.path.endsWith('/orders/7')).length;

  testWidgets(
    'mở màn: nối ws://<máy chủ>/api/v1/live, tin đầu là vé kèm watch [7]; nối xong thì báo tự cập nhật',
    (tester) async {
      await moMan(tester);

      final kenh = cacKetNoi.single;
      expect(kenh.diaChi.toString(), 'ws://10.0.2.2:3000/api/v1/live');
      expect(kenh.daGui, [
        {
          'type': 'auth',
          'access_token': 've-ngan-1',
          'watch': [7],
        },
      ]);
      expect(find.text('Chờ nhận'), findsNWidgets(2));

      kenh.baoSanSang();
      await choTin(tester);
      expect(find.text('Tự cập nhật khi quán đổi trạng thái'), findsOneWidget);
      expect(find.text(_matKetNoi), findsNothing);
    },
  );

  testWidgets(
    'có tin mới: trạng thái đổi ngay, không cần kéo tải lại; tin của đơn khác bị bỏ qua',
    (tester) async {
      await moMan(tester);
      final kenh = cacKetNoi.single..baoSanSang();
      await choTin(tester);

      kenh.mayChuGui(_tin('ready', donId: 99)); // đơn khác
      await choTin(tester);
      expect(find.text('Chờ nhận'), findsNWidgets(2));

      kenh.mayChuGui(_tin('preparing'));
      await choTin(tester);
      expect(find.text('Quán đang pha món của bạn.'), findsOneWidget);
      expect(
        soLanTaiDon(),
        1,
        reason: 'đổi ngay theo tin, không gọi lại máy chủ',
      );

      kenh.mayChuGui(_tin('ready'));
      await choTin(tester);
      expect(
        find.text('Đã xong, chờ lấy'),
        findsNWidgets(2),
        reason: 'tên + bước',
      );
    },
  );

  testWidgets('đơn bị hủy: hiện đúng lý do từ tin', (tester) async {
    await moMan(tester);
    final kenh = cacKetNoi.single..baoSanSang();
    await choTin(tester);
    kenh.mayChuGui(_tin('cancelled', lyDo: 'payment_timeout'));
    await choTin(tester);
    expect(find.text('Đã hủy'), findsOneWidget);
    expect(
      find.text('Đơn tự hủy vì quá 15 phút chưa chuyển khoản.'),
      findsOneWidget,
    );
  });

  testWidgets(
    'mất kết nối: hiện "Mất kết nối, đang nối lại…", tự nối lại sau 1 giây (rồi 2 giây), nối lại thì có đúng trạng thái hiện tại',
    (tester) async {
      await moMan(tester);
      cacKetNoi.single
        ..baoSanSang()
        ..mayChuDong(1006); // mất sóng
      await choTin(tester);
      expect(find.text(_matKetNoi), findsOneWidget);
      expect(cacKetNoi, hasLength(1));

      await tester.pump(const Duration(seconds: 1));
      expect(cacKetNoi, hasLength(2), reason: 'tự nối lại sau 1 giây');
      // Lần này cũng hỏng ngay: lần sau phải chờ lâu hơn (2 giây).
      cacKetNoi[1].mayChuDong(1006);
      await choTin(tester);
      await tester.pump(const Duration(seconds: 1));
      expect(cacKetNoi, hasLength(2));
      await tester.pump(const Duration(seconds: 1));
      expect(cacKetNoi, hasLength(3));
      expect(find.text(_matKetNoi), findsOneWidget);

      // Trong lúc mất kết nối, quán đã nhận đơn. Nối lại: máy chủ gửi trạng thái hiện tại.
      final moi = cacKetNoi[2];
      expect(moi.daGui.single['watch'], [
        7,
      ], reason: 'gửi lại vé và đơn đang xem');
      moi
        ..baoSanSang()
        ..mayChuGui(_tin('preparing', event: 'current'));
      await choTin(tester);
      expect(find.text(_matKetNoi), findsNothing);
      expect(find.text('Quán đang pha món của bạn.'), findsOneWidget);
    },
  );

  testWidgets('vé hết hạn (4401): đổi vé rồi nối lại ngay bằng vé mới', (
    tester,
  ) async {
    await moMan(tester);
    cacKetNoi.single
      ..baoSanSang()
      ..mayChuDong(4401);
    await tester.pumpAndSettle();

    final doiVe = cacYeuCau.where((r) => r.url.path.endsWith('/auth/refresh'));
    expect(doiVe, hasLength(1));
    expect(jsonDecode(doiVe.single.body), {'refresh_token': 've-dai-1'});
    expect(cacKetNoi, hasLength(2));
    expect(cacKetNoi[1].daGui.single['access_token'], 've-ngan-2');
  });

  testWidgets(
    'máy chủ từ chối hẳn (4403): không nối lại, không hiện dòng mất kết nối',
    (tester) async {
      await moMan(tester);
      cacKetNoi.single.mayChuDong(4403);
      await choTin(tester);
      await tester.pump(const Duration(seconds: 60));
      expect(cacKetNoi, hasLength(1));
      expect(find.text(_matKetNoi), findsNothing);
      expect(find.text('Kéo xuống để làm mới'), findsOneWidget);
    },
  );

  testWidgets('rời màn: ngắt kênh, không nối lại nữa', (tester) async {
    await moMan(tester);
    cacKetNoi.single.baoSanSang();
    await choTin(tester);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(cacKetNoi.single.daDong, isTrue);
    await tester.pump(const Duration(seconds: 60));
    expect(cacKetNoi, hasLength(1));
  });

  testWidgets('rời màn trong lúc đang chờ nối lại: hủy lần nối lại', (
    tester,
  ) async {
    await moMan(tester);
    cacKetNoi.single.mayChuDong(1006);
    await choTin(tester);
    expect(find.text(_matKetNoi), findsOneWidget);

    // Rời màn trước giờ hẹn nối lại (1 giây): chờ màn đóng hẳn rồi mới cho thời gian trôi.
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('trang-dau'), findsOneWidget);
    await tester.pump(const Duration(seconds: 60));
    expect(cacKetNoi, hasLength(1), reason: 'đã hủy lần nối lại đang hẹn');
  });

  testWidgets('nhân viên mở màn: không nối kênh (kênh chỉ dành cho khách)', (
    tester,
  ) async {
    await moMan(tester, role: 'staff');
    expect(cacKetNoi, isEmpty);
    expect(find.text('CG7K2M9'), findsOneWidget);
  });

  testWidgets(
    'tải đơn lần đầu lỗi mạng: vẫn đủ trạng thái lỗi; kênh có tin thì tự tải lại đơn',
    (tester) async {
      await moMan(tester, taiLoiLanDau: true);
      expect(find.text('Chưa kết nối được máy chủ'), findsOneWidget);

      trangThaiDon = 'preparing';
      cacKetNoi.single
        ..baoSanSang()
        ..mayChuGui(_tin('preparing', event: 'current'));
      await tester.pumpAndSettle(); // không có vòng quay ở đây nên chờ được tới khi xong
      expect(find.text('CG7K2M9'), findsOneWidget);
      expect(find.text('Quán đang pha món của bạn.'), findsOneWidget);
    },
  );
}
