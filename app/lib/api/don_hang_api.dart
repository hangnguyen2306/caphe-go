import '../models/don_hang.dart';
import '../models/gio_hang.dart';
import '../thoi_gian.dart';
import 'api_client.dart';
import 'api_loi.dart';

/// Việc 10: xem một đơn (`GET /api/v1/orders/{id}`). Đơn không có hoặc của người khác:
/// ném [ApiLoi] mã `ORDER_NOT_FOUND`.
Future<ChiTietDon> layChiTietDon(ApiClient api, int donId) async =>
    ChiTietDon.tuJson(await api.get('/orders/$donId'));

/// Các đơn khách còn đang chờ (cho thanh "Đơn đang làm" ở Trang chủ), giờ lấy sớm nhất trước.
///
/// Dùng việc 9 lọc theo trạng thái (`GET /api/v1/orders?status=...`), mỗi trạng thái chưa xong
/// một lần gọi. Máy chủ **chưa có trạng thái "đã lấy"** (mục "Để sau" của use case), nên đơn
/// đang pha từ hôm trước sẽ không bao giờ đổi trạng thái nữa. Vì quán chỉ nhận lấy trong ngày,
/// app chỉ giữ đơn có **giờ lấy là hôm nay** (giờ Việt Nam). Khi máy chủ có "đã lấy" thì bỏ luật này.
Future<List<DonTomTat>> layDonDangLam(ApiClient api, DateTime bayGio) async {
  final cacTrang = await Future.wait([
    for (final trangThai in cacTrangThaiDangLam)
      api.get(
        '/orders',
        query: {'status': trangThai, 'sort': 'newest', 'limit': '20'},
      ),
  ]);
  final cacDon = <DonTomTat>[];
  for (final trang in cacTrang) {
    if (trang is! List) throw ApiLoi.traLoiLa;
    for (final dong in trang) {
      final don = DonTomTat.tuJson(dong);
      if (don != null && laHomNayVietNam(don.gioLay, bayGio)) cacDon.add(don);
    }
  }
  cacDon.sort(
    (a, b) => DateTime.parse(a.gioLay).compareTo(DateTime.parse(b.gioLay)),
  );
  return cacDon;
}

/// Việc 8: đặt đơn (`POST /api/v1/orders`).
///
/// - `maYeuCau` đi ở header `Idempotency-Key`: gửi lại cùng mã (bấm liên tục, mất mạng rồi thử lại)
///   thì máy chủ trả lại đơn cũ, không tạo đơn thứ hai.
/// - **Không gửi giá hay tổng tiền**: chỉ gửi món, lựa chọn, số lượng, mã giảm giá, giờ lấy,
///   cách trả, ghi chú. Tiền do máy chủ tính.
/// - Lỗi thì ném [ApiLoi] kèm câu tiếng Việt (lỗi theo ô ở `fields`).
Future<DonDaDat> datDon(
  ApiClient api, {
  required String maYeuCau,
  required List<DongGio> cacDong,
  required String gioLay,
  required String cachTra,
  String? maGiam,
  String? ghiChu,
}) async {
  final ma = maGiam?.trim() ?? '';
  final chu = ghiChu?.trim() ?? '';
  final data = await api.post(
    '/orders',
    headers: {'Idempotency-Key': maYeuCau},
    body: {
      'pickup_at': gioLay,
      'payment_method': cachTra,
      if (ma.isNotEmpty) 'voucher_code': ma,
      if (chu.isNotEmpty) 'note': chu,
      'items': [
        for (final d in cacDong)
          {
            'product_id': d.monId,
            'size': d.size,
            'ice': d.da,
            'sugar': d.duong,
            'quantity': d.soLuong,
          },
      ],
    },
  );
  return DonDaDat.tuJson(data);
}
