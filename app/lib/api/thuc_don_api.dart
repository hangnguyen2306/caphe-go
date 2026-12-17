import '../models/chi_tiet_mon.dart';
import '../models/thuc_don.dart';
import 'api_client.dart';

/// Việc 6: xem thực đơn (`GET /api/v1/menu`).
/// `nhomId` chỉ lấy món của một nhóm; `tuKhoa` tìm theo tên món (máy chủ lo việc lọc,
/// không phân biệt chữ hoa thường). Lỗi thì ném [ApiLoi] kèm câu tiếng Việt.
Future<ThucDon> layThucDon(ApiClient api, {int? nhomId, String? tuKhoa}) async {
  final tim = tuKhoa?.trim() ?? '';
  final query = <String, String>{
    if (nhomId != null) 'category_id': '$nhomId',
    if (tim.isNotEmpty) 'q': tim,
  };
  final data = await api.get('/menu', query: query.isEmpty ? null : query);
  return ThucDon.tuJson(data);
}

/// Việc 6a: xem một món (`GET /api/v1/menu/{id}`).
/// Món không có, đang ẩn (tạm hết) hoặc nhóm đã tắt thì ném [ApiLoi] mã
/// [ApiLoi.maMonKhongCo]; lỗi khác cũng là [ApiLoi] kèm câu tiếng Việt.
Future<MonChiTiet> layChiTietMon(ApiClient api, int monId) async {
  final data = await api.get('/menu/$monId');
  return MonChiTiet.tuJson(data);
}
