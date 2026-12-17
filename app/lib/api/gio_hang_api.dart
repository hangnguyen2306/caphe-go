import '../models/bao_gia.dart';
import '../models/gio_hang.dart';
import 'api_client.dart';

/// Việc 8a: xem trước tiền của giỏ (`POST /api/v1/orders/preview`).
/// App không gửi giá; máy chủ trả giá từng dòng, tạm tính, số tiền giảm và tổng.
/// Không tạo đơn và không giữ lượt của mã giảm giá.
///
/// Lỗi thì ném [ApiLoi] kèm câu tiếng Việt: mã giảm giá sai là [ApiLoi.maMaGiamSai],
/// nhập sai quá nhiều là [ApiLoi.maMaGiamQuaNhieu], có món hết là [ApiLoi.maMonHet].
Future<BaoGia> xemTruocTien(
  ApiClient api,
  List<DongGio> cacDong, {
  String? maGiam,
}) async {
  final ma = maGiam?.trim() ?? '';
  final data = await api.post(
    '/orders/preview',
    body: {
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
      if (ma.isNotEmpty) 'voucher_code': ma,
    },
  );
  return BaoGia.tuJson(data, soDongGui: cacDong.length);
}
