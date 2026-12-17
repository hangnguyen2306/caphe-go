import 'package:material_ui/material_ui.dart';

import '../api/api_loi.dart';
import '../api/don_hang_api.dart';
import '../api/kenh_bao_tin.dart';
import '../dinh_dang.dart';
import '../models/don_hang.dart';
import '../phien.dart';
import '../thoi_gian.dart';
import '../widgets/man_dang_tai.dart';
import '../widgets/man_loi.dart';
import '../widgets/man_trong.dart';
import '../widgets/nut_chinh.dart';
import '../widgets/thanh_chua_cap_nhat.dart';

/// Bốn trạng thái của màn.
enum _TrangThai { dangTai, coDon, khongThay, loi }

/// Màn 7. Theo dõi đơn: mã đơn, trạng thái, các món, giờ lấy... lấy từ
/// `GET /api/v1/orders/{id}` (việc 10). Kéo xuống để làm mới.
///
/// Tự cập nhật: mở màn thì nối kênh báo tin trực tiếp (WebSocket) của đơn này; có tin thì
/// trạng thái đổi ngay. Mất kết nối thì hiện "Mất kết nối, đang nối lại…" và tự nối lại; nối
/// lại xong máy chủ gửi trạng thái hiện tại. Rời màn thì ngắt kênh. Chỉ khách mới nối kênh.
///
/// Làm mới mà mất mạng: giữ thông tin lần trước kèm dòng "Chưa cập nhật" (use case 7),
/// không báo sai trạng thái. Chưa có: nút Hủy đơn, mã QR chuyển khoản.
class TheoDoiDon extends StatefulWidget {
  const TheoDoiDon({super.key, required this.donId, this.maDon, this.moKetNoi});

  static const ten = 'Theo dõi đơn';

  final int donId;

  /// Mã đơn đã biết (nếu có), để hiện ngay trên thanh trên lúc đang tải.
  final String? maDon;

  /// Chỉ bài kiểm tra mới thay: cách mở kết nối WebSocket.
  final KetNoiWs Function(Uri diaChi)? moKetNoi;

  @override
  State<TheoDoiDon> createState() => _TheoDoiDonState();
}

class _TheoDoiDonState extends State<TheoDoiDon> {
  ChiTietDon? _don;
  ApiLoi? _loi;
  _TrangThai _trangThai = _TrangThai.dangTai;

  /// Đã có thông tin nhưng lần làm mới gần nhất không tới được máy chủ.
  bool _chuaCapNhat = false;
  bool _daTaiLanDau = false;
  int _lanGoi = 0;

  KenhBaoTin? _kenh;
  TinhTrangKenh _tinhTrangKenh = TinhTrangKenh.dangNoi;
  bool _daRoiMan = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_daTaiLanDau) return;
    _daTaiLanDau = true;
    _tai();
    _batDauKenh();
  }

  @override
  void dispose() {
    _daRoiMan = true;
    _kenh?.dung(); // rời màn: ngắt kênh, không nối lại nữa
    super.dispose();
  }

  void _batDauKenh() {
    final phien = PhienScope.cua(context);
    // Kênh chỉ dành cho khách (máy chủ từ chối nhân viên, chủ quán).
    if (phien.role != 'customer') return;
    _kenh = KenhBaoTin(
      api: phien.api,
      cacDon: [widget.donId],
      moKetNoi: widget.moKetNoi,
      khiCoTin: _khiCoTin,
      khiDoiTinhTrang: (tinhTrang) {
        if (_daRoiMan || !mounted) return;
        setState(() => _tinhTrangKenh = tinhTrang);
      },
    )..batDau();
  }

  void _khiCoTin(TinTrangThai tin) {
    if (_daRoiMan || !mounted) return;
    final don = _don;
    if (don == null) {
      // Chưa tải được đơn (lỗi mạng): có kênh rồi thì thử tải lại cho đủ món.
      if (_trangThai == _TrangThai.loi) _tai();
      return;
    }
    if (don.trangThai == tin.trangThai && don.lyDoHuy == tin.lyDoHuy) return;
    setState(() => _don = don.voiTrangThai(tin.trangThai, tin.lyDoHuy));
  }

  Future<void> _tai() async {
    final lan = ++_lanGoi;
    final api = PhienScope.cua(context).api;
    if (_don == null) {
      setState(() {
        _trangThai = _TrangThai.dangTai;
        _loi = null;
      });
    }
    try {
      final don = await layChiTietDon(api, widget.donId);
      if (!mounted || lan != _lanGoi) return;
      setState(() {
        _don = don;
        _chuaCapNhat = false;
        _trangThai = _TrangThai.coDon;
      });
    } on ApiLoi catch (loi) {
      if (!mounted || lan != _lanGoi) return;
      setState(() {
        _loi = loi;
        if (loi.code == ApiLoi.maDonKhongCo) {
          _don = null;
          _trangThai = _TrangThai.khongThay;
        } else if (_don != null) {
          _chuaCapNhat = true; // giữ thông tin cũ
        } else {
          _trangThai = _TrangThai.loi;
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(TheoDoiDon.ten),
        actions: [
          if (_trangThai == _TrangThai.coDon)
            IconButton(
              tooltip: 'Làm mới',
              icon: const Icon(Icons.refresh),
              onPressed: _tai,
            ),
        ],
      ),
      body: switch (_trangThai) {
        _TrangThai.dangTai => const ManDangTai(thongBao: 'Đang tải đơn…'),
        _TrangThai.loi => ManLoi(
          thongBao: _loi?.message ?? 'Chưa kết nối được máy chủ',
          onThuLai: _tai,
        ),
        _TrangThai.khongThay => ManTrong(
          tieuDe: 'Không tìm thấy đơn này',
          moTa:
              'Đơn không có, hoặc không phải đơn của tài khoản đang đăng nhập.',
          bieuTuong: Icons.receipt_long_outlined,
          hanhDong: NutChinh(
            nhan: 'Về Trang chủ',
            onPressed: () =>
                Navigator.of(context).popUntil((route) => route.isFirst),
          ),
        ),
        _TrangThai.coDon => RefreshIndicator(
          onRefresh: _tai,
          child: _noiDung(context, _don!),
        ),
      },
    );
  }

  Widget _noiDung(BuildContext context, ChiTietDon don) {
    final theme = Theme.of(context);
    final phu = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );

    return ListView(
      // Luôn kéo được, kể cả khi nội dung ngắn, để kéo xuống làm mới.
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: [
        if (_tinhTrangKenh == TinhTrangKenh.matKetNoi) ...[
          const _ThanhMatKetNoi(),
          const SizedBox(height: 12),
        ],
        if (_chuaCapNhat) ...[
          ThanhChuaCapNhat(onThuLai: _tai),
          const SizedBox(height: 12),
        ],
        Text('Mã đơn', style: theme.textTheme.bodyMedium),
        SelectableText(
          don.maDon,
          style: theme.textTheme.headlineSmall?.copyWith(
            color: theme.colorScheme.primary,
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          _tinhTrangKenh == TinhTrangKenh.daNoi
              ? 'Tự cập nhật khi quán đổi trạng thái'
              : 'Kéo xuống để làm mới',
          style: phu,
        ),
        const SizedBox(height: 16),
        _TheTrangThai(don: don),
        const SizedBox(height: 16),
        Text('Các món', style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final m in don.cacMon)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${m.soLuong} × ${m.tenMon}',
                          style: theme.textTheme.bodyLarge,
                        ),
                        if (m.moTaLuaChon.isNotEmpty)
                          Text(m.moTaLuaChon, style: phu),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                _DongThongTin(
                  nhan: 'Giờ lấy',
                  giaTri: chuGioVietNam(don.gioLay) ?? '—',
                ),
                _DongThongTin(
                  nhan: 'Cách trả',
                  giaTri: tenCachTra(don.cachTra),
                ),
                if (don.giam > 0)
                  _DongThongTin(
                    nhan: 'Giảm giá',
                    giaTri: '−${dinhDangGia(don.giam)}',
                  ),
                _DongThongTin(nhan: 'Tổng tiền', giaTri: dinhDangGia(don.tong)),
                if (don.ghiChu != null)
                  _DongThongTin(nhan: 'Ghi chú', giaTri: don.ghiChu!),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Dòng báo kênh báo tin đang mất kết nối và app đang tự nối lại.
class _ThanhMatKetNoi extends StatelessWidget {
  const _ThanhMatKetNoi();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final mauChu = theme.colorScheme.onSecondaryContainer;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: theme.colorScheme.secondaryContainer,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2, color: mauChu),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Mất kết nối, đang nối lại…',
                style: theme.textTheme.bodyMedium?.copyWith(color: mauChu),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Khối trạng thái: tên trạng thái, một câu giải thích, và các bước của đơn.
class _TheTrangThai extends StatelessWidget {
  const _TheTrangThai({required this.don});

  final ChiTietDon don;

  String get _giaiThich {
    final han = chuGioVietNam(don.hanThanhToan);
    return switch (don.trangThai) {
      choThanhToan =>
        'Bạn chuyển khoản VietQR${han == null ? '' : ' trước $han'}, '
            'quá hạn đơn sẽ tự hủy.',
      choNhan => 'Đơn đã tới quán, đang chờ nhân viên nhận.',
      dangPha => 'Quán đang pha món của bạn.',
      daXong => 'Món đã xong, bạn tới quầy đọc mã đơn để lấy nhé.',
      daHuy => switch (don.lyDoHuy) {
        'customer' => 'Bạn đã hủy đơn này.',
        'payment_timeout' => 'Đơn tự hủy vì quá 15 phút chưa chuyển khoản.',
        _ => 'Đơn đã bị hủy.',
      },
      _ => 'Bạn kéo xuống để làm mới nhé.',
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final huy = don.trangThai == daHuy;
    final nen = huy
        ? theme.colorScheme.errorContainer
        : theme.colorScheme.secondaryContainer;
    final chu = huy
        ? theme.colorScheme.onErrorContainer
        : theme.colorScheme.onSecondaryContainer;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: nen,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Trạng thái',
            style: theme.textTheme.bodyMedium?.copyWith(color: chu),
          ),
          Text(
            tenTrangThai(don.trangThai),
            style: theme.textTheme.titleLarge?.copyWith(
              color: chu,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _giaiThich,
            style: theme.textTheme.bodyMedium?.copyWith(color: chu),
          ),
          if (!huy) ...[
            const SizedBox(height: 12),
            _CacBuoc(don: don, mauChu: chu),
          ],
        ],
      ),
    );
  }
}

/// Các bước của đơn: bước đã qua có dấu tích, bước hiện tại tô đậm.
class _CacBuoc extends StatelessWidget {
  const _CacBuoc({required this.don, required this.mauChu});

  final ChiTietDon don;
  final Color mauChu;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cacBuoc = [
      if (don.cachTra == 'vietqr') choThanhToan,
      choNhan,
      dangPha,
      if (don.trangThai == daXong) daXong,
    ];
    final hienTai = cacBuoc.indexOf(don.trangThai);

    return Wrap(
      spacing: 12,
      runSpacing: 4,
      children: [
        for (var i = 0; i < cacBuoc.length; i++)
          Semantics(
            selected: i == hienTai,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  i < hienTai
                      ? Icons.check_circle
                      : i == hienTai
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  size: 18,
                  color: mauChu,
                ),
                const SizedBox(width: 4),
                Text(
                  tenTrangThai(cacBuoc[i]),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: mauChu,
                    fontWeight: i == hienTai ? FontWeight.bold : null,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Một dòng "tên: giá trị" (giờ lấy, cách trả, tổng tiền...).
class _DongThongTin extends StatelessWidget {
  const _DongThongTin({required this.nhan, required this.giaTri});

  final String nhan;
  final String giaTri;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(nhan, style: theme.textTheme.bodyLarge),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              giaTri,
              textAlign: TextAlign.end,
              style: theme.textTheme.bodyLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
