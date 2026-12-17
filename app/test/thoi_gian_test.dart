// Luật giờ lấy (giống máy chủ) và mã yêu cầu. Không cần mạng.
import 'package:ca_phe_go/ma_yeu_cau.dart';
import 'package:ca_phe_go/thoi_gian.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Thời điểm theo giờ Việt Nam (UTC+7), dù máy chạy bài kiểm tra đặt múi giờ nào.
DateTime vn(int h, int m, [int s = 0]) =>
    DateTime.utc(2026, 12, 15, h - 7, m, s);

void main() {
  const gio = TimeOfDay.new;

  test('giờ lấy hợp lệ: trong 6:30–21:00 và sau bây giờ ít nhất 10 phút', () {
    expect(kiemTraGioLay(gio(hour: 9, minute: 30), vn(9, 0)), isNull);
    expect(
      kiemTraGioLay(gio(hour: 9, minute: 10), vn(9, 0)),
      isNull,
      reason: 'đúng 10 phút',
    );
    expect(
      kiemTraGioLay(gio(hour: 6, minute: 30), vn(6, 0)),
      isNull,
      reason: 'mở cửa',
    );
    expect(
      kiemTraGioLay(gio(hour: 21, minute: 0), vn(20, 0)),
      isNull,
      reason: 'đóng cửa vẫn tính',
    );
  });

  test('giờ lấy sai: chưa chọn, ngoài giờ mở cửa, quá sớm (tính cả giây)', () {
    expect(kiemTraGioLay(null, vn(9, 0)), 'Bạn chọn giờ lấy nhé.');
    const ngoaiGio =
        'Quán mở cửa từ 6:30 đến 21:00, bạn chọn giờ trong khoảng này nhé.';
    expect(kiemTraGioLay(gio(hour: 6, minute: 29), vn(5, 0)), ngoaiGio);
    expect(kiemTraGioLay(gio(hour: 21, minute: 1), vn(9, 0)), ngoaiGio);
    expect(kiemTraGioLay(gio(hour: 23, minute: 0), vn(9, 0)), ngoaiGio);
    const somQua = 'Giờ lấy phải sau bây giờ ít nhất 10 phút.';
    expect(kiemTraGioLay(gio(hour: 9, minute: 9), vn(9, 0)), somQua);
    expect(
      kiemTraGioLay(gio(hour: 9, minute: 10), vn(9, 0, 30)),
      somQua,
      reason: 'còn 9 phút 30 giây',
    );
    expect(
      kiemTraGioLay(gio(hour: 8, minute: 0), vn(9, 0)),
      somQua,
      reason: 'giờ đã qua',
    );
  });

  test('giờ gợi ý: khoảng 15 phút nữa, làm tròn lên 5 phút; trước giờ mở thì 6:30; quá muộn thì không có', () {
    expect(goiYGioLay(vn(9, 0)), gio(hour: 9, minute: 15));
    expect(goiYGioLay(vn(9, 1)), gio(hour: 9, minute: 20));
    expect(
      goiYGioLay(vn(9, 0, 1)),
      gio(hour: 9, minute: 20),
      reason: 'có giây thì làm tròn lên',
    );
    expect(goiYGioLay(vn(5, 0)), gio(hour: 6, minute: 30));
    expect(goiYGioLay(vn(20, 45)), gio(hour: 21, minute: 0));
    expect(goiYGioLay(vn(20, 51)), isNull);
    expect(goiYGioLay(vn(23, 55)), isNull, reason: 'đã sang ngày mai');
  });

  test('chuỗi giờ lấy gửi máy chủ: hôm nay theo giờ Việt Nam, kèm +07:00', () {
    expect(
      isoGioLay(gio(hour: 9, minute: 5), vn(8, 0)),
      '2026-12-15T09:05:00+07:00',
    );
    // 0:30 sáng 16/12 giờ Việt Nam = 17:30 ngày 15/12 giờ UTC: ngày phải là 16.
    expect(
      isoGioLay(gio(hour: 9, minute: 0), DateTime.utc(2026, 12, 15, 17, 30)),
      '2026-12-16T09:00:00+07:00',
    );
  });

  test('đổi giờ máy chủ trả (ISO) thành giờ Việt Nam', () {
    expect(chuGioVietNam('2026-12-15T02:15:00.000Z'), '09:15');
    expect(chuGioVietNam('2026-12-15T09:15:00+07:00'), '09:15');
    expect(chuGioVietNam(null), isNull);
    expect(chuGioVietNam('sai'), isNull);
  });

  test('mã yêu cầu: đúng dạng uuid phiên bản 4, mỗi lần một mã khác', () {
    final uuid = RegExp(
      r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
    );
    final cacMa = {for (var i = 0; i < 500; i++) taoMaYeuCau()};
    expect(cacMa, hasLength(500));
    expect(cacMa.every(uuid.hasMatch), isTrue);
  });
}
