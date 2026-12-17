import 'package:material_ui/material_ui.dart';

// Giờ của quán là giờ Việt Nam (UTC+7, không đổi giờ theo mùa), dù điện thoại đặt múi giờ nào.
// Luật giờ lấy giống máy chủ (api/src/logic/pickup.js): trong hôm nay, từ 6:30 đến 21:00,
// sau bây giờ ít nhất 10 phút. Máy chủ vẫn kiểm lại; app kiểm trước để báo ngay dưới ô.

const Duration _lechVietNam = Duration(hours: 7);
const int _phutMoCua = 6 * 60 + 30;
const int _phutDongCua = 21 * 60;
const Duration _toiThieuTruoc = Duration(minutes: 10);

/// Giờ Việt Nam bây giờ, dạng DateTime UTC mà các số (ngày, giờ, phút) là giờ Việt Nam.
DateTime gioVietNam(DateTime bayGio) => bayGio.toUtc().add(_lechVietNam);

/// Giờ lấy `gio` của HÔM NAY (giờ Việt Nam), dạng DateTime UTC mang số giờ Việt Nam.
DateTime _gioLayHomNay(TimeOfDay gio, DateTime bayGio) {
  final vn = gioVietNam(bayGio);
  return DateTime.utc(vn.year, vn.month, vn.day, gio.hour, gio.minute);
}

/// Kiểm giờ lấy. Trả câu báo lỗi tiếng Việt, hoặc null nếu dùng được.
String? kiemTraGioLay(TimeOfDay? gio, DateTime bayGio) {
  if (gio == null) return 'Bạn chọn giờ lấy nhé.';
  final phut = gio.hour * 60 + gio.minute;
  if (phut < _phutMoCua || phut > _phutDongCua) {
    return 'Quán mở cửa từ 6:30 đến 21:00, bạn chọn giờ trong khoảng này nhé.';
  }
  if (_gioLayHomNay(gio, bayGio).difference(gioVietNam(bayGio)) <
      _toiThieuTruoc) {
    return 'Giờ lấy phải sau bây giờ ít nhất 10 phút.';
  }
  return null;
}

/// Giờ lấy gợi ý: sau bây giờ khoảng 15 phút, làm tròn lên 5 phút, không sớm hơn 6:30.
/// Hôm nay không còn giờ hợp lệ (quá muộn) thì trả null.
TimeOfDay? goiYGioLay(DateTime bayGio) {
  final vn = gioVietNam(bayGio).add(const Duration(minutes: 15));
  var phut = vn.hour * 60 + vn.minute + (vn.second > 0 ? 1 : 0);
  phut = ((phut + 4) ~/ 5) * 5;
  if (gioVietNam(bayGio).day != vn.day) return null; // đã sang ngày mai
  if (phut < _phutMoCua) phut = _phutMoCua;
  final gio = TimeOfDay(hour: phut ~/ 60, minute: phut % 60);
  return kiemTraGioLay(gio, bayGio) == null ? gio : null;
}

/// Chuỗi giờ lấy gửi lên máy chủ: hôm nay, giờ Việt Nam, kèm múi giờ, ví dụ
/// "2026-12-15T09:30:00+07:00".
String isoGioLay(TimeOfDay gio, DateTime bayGio) {
  final vn = gioVietNam(bayGio);
  String hai(int n) => n.toString().padLeft(2, '0');
  return '${vn.year.toString().padLeft(4, '0')}-${hai(vn.month)}-${hai(vn.day)}'
      'T${hai(gio.hour)}:${hai(gio.minute)}:00+07:00';
}

/// "09:30" từ một giờ.
String chuGio(TimeOfDay gio) =>
    '${gio.hour.toString().padLeft(2, '0')}:${gio.minute.toString().padLeft(2, '0')}';

/// Thời điểm máy chủ trả (ISO) có rơi vào HÔM NAY theo giờ Việt Nam không.
bool laHomNayVietNam(String iso, DateTime bayGio) {
  final t = DateTime.tryParse(iso);
  if (t == null) return false;
  final a = gioVietNam(t);
  final b = gioVietNam(bayGio);
  return a.year == b.year && a.month == b.month && a.day == b.day;
}

/// Đổi thời điểm máy chủ trả (ISO, có múi giờ) thành "HH:mm" giờ Việt Nam.
String? chuGioVietNam(String? iso) {
  final t = iso == null ? null : DateTime.tryParse(iso);
  if (t == null) return null;
  final vn = gioVietNam(t);
  return chuGio(TimeOfDay(hour: vn.hour, minute: vn.minute));
}
