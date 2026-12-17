import '../models/don_hang.dart';
import 'api_client.dart';
import 'api_loi.dart';

/// Các trạng thái màn "Đơn của quán" hỏi: chưa giao (Chờ nhận, Đang pha, Đã xong trong hôm nay).
const List<String> cacTrangThaiCuaQuay = [choNhan, dangPha, daXong];

/// Việc 13b: đơn của quán, đủ món, xếp theo giờ lấy (`GET /api/v1/staff/orders?status=...`).
/// Chỉ nhân viên và chủ quán gọi được; người khác bị máy chủ từ chối (403).
Future<List<ChiTietDon>> layDonCuaQuan(ApiClient api) async {
  final data = await api.get(
    '/staff/orders',
    query: {'status': cacTrangThaiCuaQuay.join(',')},
  );
  if (data is! List) throw ApiLoi.traLoiLa;
  return [for (final d in data) ChiTietDon.tuJson(d)];
}

/// Việc đổi trạng thái kế tiếp của một đơn ở quầy. Null nếu đơn không còn bước nào ở quầy.
/// - Chờ nhận → "Nhận đơn" (việc 14, `POST /orders/{id}/accept`) → Đang pha
/// - Đang pha → "Báo xong" (việc 14b, `POST /orders/{id}/ready`) → Đã xong
({String nhan, String duongDan})? buocKeTiep(ChiTietDon don) =>
    switch (don.trangThai) {
      choNhan => (nhan: 'Nhận đơn', duongDan: '/orders/${don.id}/accept'),
      dangPha => (nhan: 'Báo xong', duongDan: '/orders/${don.id}/ready'),
      _ => null,
    };

/// Chuyển đơn sang trạng thái kế tiếp. Trả đơn mới do máy chủ gửi về.
Future<ChiTietDon> chuyenTrangThai(ApiClient api, ChiTietDon don) async {
  final buoc = buocKeTiep(don);
  if (buoc == null) {
    throw StateError('Đơn ${don.maDon} không còn bước nào ở quầy.');
  }
  return ChiTietDon.tuJson(await api.post(buoc.duongDan));
}
