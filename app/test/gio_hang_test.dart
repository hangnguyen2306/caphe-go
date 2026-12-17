// Kiểm tra giỏ hàng giữ trong máy (không cần mạng).
import 'dart:convert';

import 'package:ca_phe_go/gio_hang.dart';
import 'package:ca_phe_go/models/gio_hang.dart';
import 'package:flutter_test/flutter_test.dart';

const _ca = DongGio(
  monId: 4,
  tenMon: 'Cà phê sữa đá',
  soLuong: 1,
  size: 'M',
  da: 'Ít đá',
  duong: '50%',
);

void main() {
  late KhoGioBoNho kho;
  late GioHangMay gio;

  setUp(() async {
    kho = KhoGioBoNho();
    gio = GioHangMay(kho: kho);
    await gio.khoiDong('lan@example.com');
  });

  test('giỏ mới trống; thêm món thì có một dòng với đủ món, size, đá, đường, số lượng', () async {
    expect(gio.trong, isTrue);
    expect(gio.tongSoLy, 0);

    expect(await gio.them(_ca.voiSoLuong(2)), KetQuaThem.them);

    final d = gio.cacDong.single;
    expect(
      (d.monId, d.size, d.da, d.duong, d.soLuong),
      (4, 'M', 'Ít đá', '50%', 2),
    );
    expect(d.moTaLuaChon, 'Size M · Đá: Ít đá · Đường: 50%');
    expect(gio.tongSoLy, 2);
  });

  test(
    'cùng món nhưng lựa chọn khác là dòng khác; cùng lựa chọn thì gộp số lượng',
    () async {
      await gio.them(_ca);
      await gio.them(
        const DongGio(
          monId: 4,
          tenMon: 'Cà phê sữa đá',
          soLuong: 1,
          size: 'L',
          da: 'Ít đá',
          duong: '50%',
        ),
      );
      expect(gio.cacDong, hasLength(2));

      expect(await gio.them(_ca.voiSoLuong(3)), KetQuaThem.gop);
      expect(gio.cacDong, hasLength(2));
      expect(gio.cacDong.first.soLuong, 4);
      expect(gio.tongSoLy, 5);
    },
  );

  test(
    'món không có size, đá, đường: các trường là null và không hiện lựa chọn',
    () async {
      await gio.them(const DongGio(monId: 9, tenMon: 'Bánh mì', soLuong: 1));
      expect(gio.cacDong.single.moTaLuaChon, isEmpty);
      expect(gio.cacDong.single.size, isNull);
    },
  );

  test('số lượng tối đa 20: cộng vượt thì giữ ở 20 và báo catToiDa; dòng mới quá 20 cũng bị cắt', () async {
    await gio.them(_ca.voiSoLuong(19));
    expect(await gio.them(_ca.voiSoLuong(5)), KetQuaThem.catToiDa);
    expect(gio.cacDong.single.soLuong, 20);

    expect(
      await gio.them(
        const DongGio(monId: 5, tenMon: 'Cà phê đen', soLuong: 30),
      ),
      KetQuaThem.them,
    );
    expect(gio.cacDong.last.soLuong, 20);
  });

  test('đổi số lượng chỉ nhận 1 đến 20; xóa món; xóa hết', () async {
    await gio.them(_ca);
    final khoa = gio.cacDong.single.khoa;

    await gio.doiSoLuong(khoa, 7);
    expect(gio.cacDong.single.soLuong, 7);
    await gio.doiSoLuong(khoa, 0);
    await gio.doiSoLuong(khoa, 21);
    await gio.doiSoLuong(khoa, -3);
    expect(gio.cacDong.single.soLuong, 7, reason: 'ngoài 1–20 thì bỏ qua');

    await gio.xoa(khoa);
    expect(gio.trong, isTrue);

    await gio.them(_ca);
    await gio.xoaHet();
    expect(gio.trong, isTrue);
  });

  test('giỏ tối đa 50 dòng: dòng thứ 51 bị từ chối', () async {
    for (var i = 1; i <= soDongToiDaGio; i++) {
      await gio.them(DongGio(monId: i, tenMon: 'Món $i', soLuong: 1));
    }
    expect(gio.cacDong, hasLength(50));
    expect(
      await gio.them(const DongGio(monId: 999, tenMon: 'Thừa', soLuong: 1)),
      KetQuaThem.gioDay,
    );
    expect(gio.cacDong, hasLength(50));
    // Gộp vào dòng đã có thì vẫn được dù giỏ đầy.
    expect(
      await gio.them(const DongGio(monId: 1, tenMon: 'Món 1', soLuong: 1)),
      KetQuaThem.gop,
    );
  });

  test(
    'giữ trong máy: mở lại app vẫn còn đủ món, size, đá, đường, số lượng',
    () async {
      await gio.them(_ca.voiSoLuong(2));
      await gio.them(const DongGio(monId: 9, tenMon: 'Bánh mì', soLuong: 3));

      // "Mở lại app": giỏ mới đọc từ cùng kho.
      final moLai = GioHangMay(kho: kho);
      await moLai.khoiDong('lan@example.com');

      expect(moLai.cacDong, hasLength(2));
      final d = moLai.cacDong.first;
      expect(
        (d.monId, d.tenMon, d.size, d.da, d.duong, d.soLuong),
        (4, 'Cà phê sữa đá', 'M', 'Ít đá', '50%', 2),
      );
      expect(moLai.cacDong.last.size, isNull);
      expect(moLai.tongSoLy, 5);
    },
  );

  test('kho không lưu giá nào', () async {
    await gio.them(_ca);
    final chu = kho.noiDung!;
    expect(chu.contains('gia'), isFalse);
    expect(chu.contains('price'), isFalse);
    expect(jsonDecode(chu)['gio']['lan@example.com'], hasLength(1));
  });

  test('giỏ gắn với email: đổi tài khoản thì thấy giỏ của tài khoản đó; đăng nhập lại thì giỏ cũ còn', () async {
    await gio.them(_ca.voiSoLuong(2));

    gio.doiNguoi('bao@example.com');
    expect(gio.trong, isTrue, reason: 'Bảo không thấy giỏ của Lan');
    await gio.them(const DongGio(monId: 9, tenMon: 'Bánh mì', soLuong: 1));
    expect(gio.tongSoLy, 1);

    gio.doiNguoi(null); // đăng xuất
    expect(gio.trong, isTrue);

    gio.doiNguoi('lan@example.com');
    expect(gio.tongSoLy, 2, reason: 'giỏ của Lan vẫn còn');

    // Và vẫn còn sau khi mở lại app.
    final moLai = GioHangMay(kho: kho);
    await moLai.khoiDong('bao@example.com');
    expect(moLai.cacDong.single.tenMon, 'Bánh mì');
  });

  test(
    'giỏ đã cất bị hỏng hoặc sai dạng: bỏ phần hỏng, không làm app lỗi',
    () async {
      for (final hong in [
        'không phải json',
        '[]',
        '{"gio": 5}',
        '{"gio": {"lan@example.com": "x"}}',
      ]) {
        final g = GioHangMay(kho: KhoGioBoNho(hong));
        await g.khoiDong('lan@example.com');
        expect(g.trong, isTrue, reason: hong);
      }
      // Một dòng sai thì bỏ dòng đó, giữ dòng đúng.
      final lan = {
        'gio': {
          'lan@example.com': [
            {'mon_id': 'x', 'ten_mon': 'sai', 'so_luong': 1},
            {'mon_id': 4, 'ten_mon': 'Cà phê', 'so_luong': 0},
            {'mon_id': 5, 'ten_mon': 'Đúng', 'so_luong': 2, 'size': 'L'},
          ],
        },
      };
      final g = GioHangMay(kho: KhoGioBoNho(jsonEncode(lan)));
      await g.khoiDong('lan@example.com');
      expect(g.cacDong.map((d) => d.tenMon), ['Đúng']);
    },
  );

  test('báo cho giao diện mỗi khi giỏ đổi', () async {
    var soLan = 0;
    gio.addListener(() => soLan++);
    await gio.them(_ca);
    await gio.doiSoLuong(gio.cacDong.single.khoa, 3);
    await gio.xoa(gio.cacDong.single.khoa);
    expect(soLan, 3);
  });
}
