import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import 'api_client.dart';
import 'api_loi.dart';

/// Một tin trạng thái đơn từ kênh báo tin trực tiếp (docs/api.md, mục "Báo tin trực tiếp").
class TinTrangThai {
  const TinTrangThai({
    required this.donId,
    required this.maDon,
    required this.trangThai,
    this.lyDoHuy,
    this.laHienTai = false,
  });

  final int donId;
  final String maDon;
  final String trangThai;
  final String? lyDoHuy;

  /// true: trạng thái hiện tại (lúc mới nối hoặc nối lại). false: đơn vừa đổi.
  final bool laHienTai;

  static TinTrangThai? tuJson(Object? json) {
    if (json is! Map || json['type'] != 'order_status') return null;
    final d = json['data'];
    if (d is! Map ||
        d['order_id'] is! int ||
        d['order_code'] is! String ||
        d['status'] is! String) {
      return null;
    }
    return TinTrangThai(
      donId: d['order_id'] as int,
      maDon: d['order_code'] as String,
      trangThai: d['status'] as String,
      lyDoHuy: d['cancel_reason'] is String
          ? d['cancel_reason'] as String
          : null,
      laHienTai: json['event'] == 'current',
    );
  }
}

/// Tình trạng kênh, để màn biết khi nào hiện "Mất kết nối, đang nối lại…".
enum TinhTrangKenh {
  /// Đang nối lần đầu.
  dangNoi,

  /// Đã nối và máy chủ đã nhận vé.
  daNoi,

  /// Mất kết nối (hoặc nối không được), đang chờ để nối lại.
  matKetNoi,

  /// Thôi hẳn: đã ngắt, không có quyền, hết phiên. Không nối lại nữa.
  daDung,
}

/// Một kết nối WebSocket. Lớp vỏ này để bài kiểm tra thay bằng kết nối giả.
abstract class KetNoiWs {
  /// Xong khi đã nối được; lỗi nếu không nối được.
  Future<void> get sanSang;

  /// Tin máy chủ gửi xuống. Xong (done) khi kênh đóng.
  Stream<dynamic> get tin;

  /// Mã đóng kênh (có sau khi [tin] xong), ví dụ 4401.
  int? get maDong;

  void gui(String tin);

  Future<void> dong();
}

class _KetNoiThat implements KetNoiWs {
  _KetNoiThat(Uri diaChi) : _kenh = WebSocketChannel.connect(diaChi);

  final WebSocketChannel _kenh;

  @override
  Future<void> get sanSang => _kenh.ready;

  @override
  Stream<dynamic> get tin => _kenh.stream;

  @override
  int? get maDong => _kenh.closeCode;

  @override
  void gui(String tin) => _kenh.sink.add(tin);

  @override
  Future<void> dong() => _kenh.sink.close(1000);
}

KetNoiWs moKetNoiThat(Uri diaChi) => _KetNoiThat(diaChi);

/// Thời gian chờ trước lần nối lại thứ `lan` (1, 2, 3...): 1, 2, 4, 8, 15, 30, 30... giây.
Duration choNoiLai(int lan) {
  const cacMoc = [1, 2, 4, 8, 15, 30];
  return Duration(seconds: cacMoc[(lan - 1).clamp(0, cacMoc.length - 1)]);
}

/// Mã đóng kênh của máy chủ (docs/api.md).
const int _maVeHetHan = 4401;
const Set<int> _maKhongNoiLai = {4400, 4403};

/// Kênh báo tin trực tiếp của một hoặc vài đơn.
///
/// - Nối `ws(s)://<máy chủ>/api/v1/live`, tin đầu tiên gửi vé `{"type":"auth",...,"watch":[...]}`.
/// - WebSocket không tự nối lại: mất kết nối thì lớp này tự nối lại sau [choNoiLai], và mỗi lần
///   nối lại máy chủ gửi ngay trạng thái hiện tại của các đơn đang xem.
/// - Máy chủ đóng vì vé hết hạn (4401): đổi vé rồi nối lại. Không có quyền / tin sai (4403, 4400)
///   hoặc hết phiên: thôi hẳn.
/// - Gọi [dung] khi rời màn.
class KenhBaoTin {
  KenhBaoTin({
    required this.api,
    required this.cacDon,
    required this.khiCoTin,
    required this.khiDoiTinhTrang,
    KetNoiWs Function(Uri diaChi)? moKetNoi,
  }) : _moKetNoi = moKetNoi ?? moKetNoiThat;

  final ApiClient api;
  final List<int> cacDon;
  final void Function(TinTrangThai tin) khiCoTin;
  final void Function(TinhTrangKenh tinhTrang) khiDoiTinhTrang;
  final KetNoiWs Function(Uri diaChi) _moKetNoi;

  KetNoiWs? _ketNoi;
  StreamSubscription<dynamic>? _nghe;
  Timer? _hen;
  bool _dung = false;
  int _lanLoi = 0; // số lần hỏng liên tiếp, để chờ lâu dần
  bool _vuaDoiVe = false; // đã đổi vé mà vẫn bị 4401 thì thôi, tránh vòng lặp
  TinhTrangKenh _tinhTrang = TinhTrangKenh.dangNoi;

  TinhTrangKenh get tinhTrang => _tinhTrang;

  /// Địa chỉ kênh từ địa chỉ máy chủ: http → ws, https → wss, thêm /live.
  /// Bản phát hành chỉ dùng wss (giống luật chỉ bản debug được gọi http).
  Uri? get diaChi {
    final goc = Uri.parse('${api.baseUrl}/live');
    final scheme = switch (goc.scheme) {
      'https' => 'wss',
      'http' when kDebugMode => 'ws',
      _ => null,
    };
    return scheme == null ? null : goc.replace(scheme: scheme);
  }

  void batDau() => _noi();

  /// Ngắt kênh, không nối lại nữa.
  void dung() {
    if (_dung) return;
    _dung = true;
    _hen?.cancel();
    _nghe?.cancel();
    _ketNoi?.dong();
    _ketNoi = null;
    _datTinhTrang(TinhTrangKenh.daDung);
  }

  void _datTinhTrang(TinhTrangKenh moi) {
    if (moi == _tinhTrang) return;
    _tinhTrang = moi;
    khiDoiTinhTrang(moi);
  }

  Future<void> _noi() async {
    if (_dung) return;
    final ve = api.ve?.accessToken;
    final dc = diaChi;
    if (ve == null || dc == null) return dung();

    final ketNoi = _moKetNoi(dc);
    _ketNoi = ketNoi;
    try {
      await ketNoi.sanSang;
    } catch (loi) {
      if (kDebugMode) debugPrint('KenhBaoTin: chưa nối được $dc: $loi');
      if (identical(_ketNoi, ketNoi)) _henNoiLai();
      return;
    }
    if (_dung || !identical(_ketNoi, ketNoi)) {
      ketNoi.dong();
      return;
    }
    _nghe = ketNoi.tin.listen(
      _docTin,
      onError: (_) {}, // lỗi đường truyền: onDone sẽ xử lý
      onDone: () => _khiDong(ketNoi),
      cancelOnError: false,
    );
    ketNoi.gui(
      jsonEncode({'type': 'auth', 'access_token': ve, 'watch': cacDon}),
    );
  }

  void _docTin(dynamic tho) {
    Object? json;
    try {
      json = tho is String ? jsonDecode(tho) : null;
    } catch (_) {
      return;
    }
    if (json is Map && json['type'] == 'ready') {
      _lanLoi = 0;
      _vuaDoiVe = false;
      _datTinhTrang(TinhTrangKenh.daNoi);
      return;
    }
    final tin = TinTrangThai.tuJson(json);
    if (tin != null && cacDon.contains(tin.donId)) khiCoTin(tin);
  }

  Future<void> _khiDong(KetNoiWs ketNoi) async {
    if (_dung || !identical(_ketNoi, ketNoi)) return;
    _nghe = null;
    _ketNoi = null;
    final ma = ketNoi.maDong;
    if (ma != null && _maKhongNoiLai.contains(ma)) return dung();
    if (ma == _maVeHetHan) {
      if (_vuaDoiVe) return dung(); // đổi vé rồi mà vẫn bị từ chối
      var daDoi = false;
      try {
        await api.doiVe();
        daDoi = true;
      } on ApiLoi catch (loi) {
        if (loi.code == ApiLoi.maChuaDangNhap) return dung(); // hết phiên
        // Mất mạng lúc đổi vé: chờ rồi thử lại.
      }
      if (_dung) return;
      if (daDoi) {
        _vuaDoiVe = true;
        return _noi(); // vé mới: nối lại ngay
      }
    }
    _henNoiLai();
  }

  void _henNoiLai() {
    if (_dung) return;
    _ketNoi = null;
    _datTinhTrang(TinhTrangKenh.matKetNoi);
    _lanLoi++;
    _hen?.cancel();
    _hen = Timer(choNoiLai(_lanLoi), _noi);
  }
}
