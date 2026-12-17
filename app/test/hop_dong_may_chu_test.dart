// "Hợp đồng" với máy chủ thật: các trả lời dưới đây được lấy NGUYÊN VĂN từ máy chủ thật
// (việc 8a xem trước tiền, ngày 2026-12-15, bằng thẻ khách Lan). Nếu máy chủ đổi dạng trả lời
// mà app không đọc được nữa thì bài này hỏng, báo ngay.
import 'dart:convert';

import 'package:ca_phe_go/api/api_loi.dart';
import 'package:ca_phe_go/api/kho_ve.dart';
import 'package:ca_phe_go/gio_hang.dart';
import 'package:ca_phe_go/models/bao_gia.dart';
import 'package:ca_phe_go/models/gio_hang.dart';
import 'package:ca_phe_go/phien.dart';
import 'package:ca_phe_go/screens/gio_hang.dart';
import 'package:ca_phe_go/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

const _khongMa =
    '{"data":{"items":[{"product_id":5,"product_name":"Cà phê đen đá","size_name":"L","ice_name":"Bình thường","sugar_name":"100%","unit_price":35000,"quantity":2,"line_amount":70000}],"voucher_code":null,"subtotal_amount":70000,"discount_amount":0,"total_amount":70000}}';
const _giam20k =
    '{"data":{"items":[{"product_id":5,"product_name":"Cà phê đen đá","size_name":"L","ice_name":"Bình thường","sugar_name":"100%","unit_price":35000,"quantity":2,"line_amount":70000}],"voucher_code":"GIAM20K","subtotal_amount":70000,"discount_amount":20000,"total_amount":50000}}';
const _maSai =
    '{"error":{"code":"VOUCHER_INVALID","message":"Mã giảm giá không đúng."}}';
const _monHet =
    '{"error":{"code":"PRODUCT_UNAVAILABLE","message":"Món đã hết hoặc không còn bán: món số 2000000000.","products":[{"product_id":2000000000,"name":null}]}}';
const _soLuongSai =
    '{"error":{"code":"QUANTITY_INVALID","message":"Số lượng mỗi món phải từ 1 đến 20.","fields":{"items[0].quantity":"Số lượng mỗi món từ 1 đến 20."}}}';

http.Response _utf8(int status, String body) => http.Response.bytes(
  utf8.encode(body),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

void main() {
  test('đọc được trả lời thật: không mã và có mã GIAM20K (số giảm do máy chủ tính)', () {
    final a = BaoGia.tuJson(jsonDecode(_khongMa)['data'], soDongGui: 1);
    expect((a.tamTinh, a.giam, a.tong, a.maGiam), (70000, 0, 70000, null));
    expect(
      (
        a.cacDong.single.donGia,
        a.cacDong.single.soLuong,
        a.cacDong.single.thanhTien,
      ),
      (35000, 2, 70000),
    );

    final b = BaoGia.tuJson(jsonDecode(_giam20k)['data'], soDongGui: 1);
    expect(
      (b.tamTinh, b.giam, b.tong, b.maGiam),
      (70000, 20000, 50000, 'GIAM20K'),
    );
  });

  test('đọc được lỗi thật: mã sai, có món hết (kèm danh sách món), số lượng sai (kèm lỗi từng ô)', () {
    final sai = ApiLoi.tuMayChu(409, jsonDecode(_maSai)['error']);
    expect(
      (sai.code, sai.message),
      (ApiLoi.maMaGiamSai, 'Mã giảm giá không đúng.'),
    );

    final het = ApiLoi.tuMayChu(409, jsonDecode(_monHet)['error']);
    expect(het.code, ApiLoi.maMonHet);
    expect((het.chiTiet['products'] as List).single['product_id'], 2000000000);

    final qty = ApiLoi.tuMayChu(400, jsonDecode(_soLuongSai)['error']);
    expect(qty.fields['items[0].quantity'], 'Số lượng mỗi món từ 1 đến 20.');
  });

  test('số dòng trả về không khớp số dòng đã gửi: coi là trả lời lạ, không hiện giá sai', () {
    expect(
      () => BaoGia.tuJson(jsonDecode(_khongMa)['data'], soDongGui: 2),
      throwsA(isA<ApiLoi>().having((e) => e.code, 'code', ApiLoi.maTraLoiLa)),
    );
  });

  testWidgets(
    'màn Giỏ hàng với trả lời thật: hiện giảm 20.000 đ và tổng 50.000 đ đúng như máy chủ báo',
    (tester) async {
      tester.view.physicalSize = const Size(360 * 3, 720 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final phien = Phien(
        kho: KhoVeBoNho(),
        httpClient: MockClient((r) async {
          final ma = (jsonDecode(r.body) as Map)['voucher_code'];
          if (ma == null) return _utf8(200, _khongMa);
          return ma.toString().toUpperCase() == 'GIAM20K'
              ? _utf8(200, _giam20k)
              : _utf8(409, _maSai);
        }),
      );
      final gio = GioHangMay(kho: KhoGioBoNho());
      await gio.khoiDong('lan@example.com');
      await gio.them(
        const DongGio(
          monId: 5,
          tenMon: 'Cà phê đen đá',
          soLuong: 2,
          size: 'L',
          da: 'Bình thường',
          duong: '100%',
        ),
      );
      await tester.pumpWidget(
        PhienScope(
          phien: phien,
          child: GioScope(
            gio: gio,
            child: MaterialApp(theme: giaoDienSang(), home: const GioHang()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('70.000 đ'), findsNWidgets(3));

      await tester.enterText(find.byType(TextField), 'SAI-MA');
      await tester.tap(find.text('Áp dụng'));
      await tester.pumpAndSettle();
      expect(find.text('Mã giảm giá không đúng.'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'giam20k');
      await tester.tap(find.text('Áp dụng'));
      await tester.pumpAndSettle();
      expect(find.text('Mã GIAM20K: −20.000 đ'), findsOneWidget);
      expect(find.text('−20.000 đ'), findsOneWidget);
      expect(find.text('50.000 đ'), findsOneWidget); // tổng
    },
  );
}
