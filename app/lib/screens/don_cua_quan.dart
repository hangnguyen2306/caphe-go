import 'package:material_ui/material_ui.dart';

import '../api/api_loi.dart';
import '../api/quay_api.dart';
import '../models/don_hang.dart';
import '../phien.dart';
import '../thoi_gian.dart';
import '../widgets/man_dang_tai.dart';
import '../widgets/man_loi.dart';
import '../widgets/man_trong.dart';
import '../widgets/nut_chinh.dart';
import '../widgets/thanh_chua_cap_nhat.dart';

/// Bốn trạng thái của màn.
enum _TrangThai { dangTai, coDon, trong, loi }

/// Màn "Đơn của quán" (tab của nhân viên và chủ quán): các đơn chưa giao, lấy từ
/// `GET /api/v1/staff/orders?status=awaiting_accept,preparing,ready` (việc 13b).
///
/// Mỗi đơn có nút sang trạng thái kế tiếp: Chờ nhận → "Nhận đơn" (việc 14) → Đang pha →
/// "Báo xong" (việc 14b) → Đã xong. Chưa có trạng thái "Đã giao" nên đơn Đã xong không có nút.
/// App chỉ ẩn màn với khách cho gọn; máy chủ mới là nơi kiểm quyền (khách gọi sẽ bị 403).
class DonCuaQuan extends StatefulWidget {
  const DonCuaQuan({super.key});

  static const ten = 'Đơn của quán';

  @override
  State<DonCuaQuan> createState() => _DonCuaQuanState();
}

class _DonCuaQuanState extends State<DonCuaQuan> {
  List<ChiTietDon> _cacDon = const [];
  ApiLoi? _loi;
  _TrangThai _trangThai = _TrangThai.dangTai;

  /// Đã có danh sách nhưng lần tải lại gần nhất không tới được máy chủ.
  bool _chuaCapNhat = false;
  bool _daTaiLanDau = false;
  int _lanGoi = 0;

  /// Các đơn đang chờ máy chủ trả lời sau khi bấm nút (khóa nút của riêng dòng đó).
  final Set<int> _dangDoi = {};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_daTaiLanDau) return;
    _daTaiLanDau = true;
    _tai();
  }

  bool get _daCoDanhSach =>
      _trangThai == _TrangThai.coDon || _trangThai == _TrangThai.trong;

  Future<void> _tai() async {
    final lan = ++_lanGoi;
    final api = PhienScope.cua(context).api;
    if (!_daCoDanhSach) {
      setState(() {
        _trangThai = _TrangThai.dangTai;
        _loi = null;
      });
    }
    try {
      final cacDon = await layDonCuaQuan(api);
      if (!mounted || lan != _lanGoi) return;
      setState(() {
        _cacDon = cacDon;
        _chuaCapNhat = false;
        _trangThai = cacDon.isEmpty ? _TrangThai.trong : _TrangThai.coDon;
      });
    } on ApiLoi catch (loi) {
      if (!mounted || lan != _lanGoi) return;
      setState(() {
        _loi = loi;
        if (_daCoDanhSach && loi.laMatMang) {
          _chuaCapNhat = true; // giữ danh sách cũ
        } else {
          _trangThai = _TrangThai.loi;
        }
      });
    }
  }

  Future<void> _chuyen(ChiTietDon don) async {
    if (_dangDoi.contains(don.id)) return; // bấm liên tục: chỉ một lần gửi
    final buoc = buocKeTiep(don);
    if (buoc == null) return;
    final api = PhienScope.cua(context).api;
    final thongBao = ScaffoldMessenger.of(context);
    setState(() => _dangDoi.add(don.id));
    try {
      final moi = await chuyenTrangThai(api, don);
      if (!mounted) return;
      setState(() {
        _cacDon = [for (final d in _cacDon) d.id == moi.id ? moi : d];
      });
      thongBao.showSnackBar(
        SnackBar(content: Text('${moi.maDon}: ${tenTrangThai(moi.trangThai)}')),
      );
    } on ApiLoi catch (loi) {
      if (!mounted) return;
      final daDoiNoiKhac = {
        ApiLoi.maDaCoNguoiNhan,
        ApiLoi.maDaBaoXong,
        ApiLoi.maDonDaHuy,
        ApiLoi.maDonKhongCo,
      }.contains(loi.code);
      thongBao.showSnackBar(
        SnackBar(
          content: Text(
            loi.laMatMang
                ? 'Chưa kết nối được máy chủ, đơn ${don.maDon} chưa đổi. Bạn bấm lại nhé.'
                : '${don.maDon}: ${loi.message}',
          ),
        ),
      );
      // Đơn đã đổi ở nơi khác (người khác nhận, khách hủy...): tải lại cho đúng.
      if (daDoiNoiKhac) _tai();
    } finally {
      if (mounted) setState(() => _dangDoi.remove(don.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(DonCuaQuan.ten),
        actions: [
          IconButton(
            tooltip: 'Tải lại',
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
        _TrangThai.trong => RefreshIndicator(
          onRefresh: _tai,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              if (_chuaCapNhat) ThanhChuaCapNhat(onThuLai: _tai),
              const SizedBox(height: 48),
              ManTrong(
                tieuDe: 'Chưa có đơn nào cần làm',
                moTa: 'Đơn mới sẽ hiện ở đây. Kéo xuống hoặc bấm Tải lại để xem đơn mới.',
                bieuTuong: Icons.coffee_outlined,
                hanhDong: NutChinh(nhan: 'Tải lại', onPressed: _tai),
              ),
            ],
          ),
        ),
        _TrangThai.coDon => RefreshIndicator(
          onRefresh: _tai,
          child: ListView.separated(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            itemCount: _cacDon.length + (_chuaCapNhat ? 1 : 0),
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, i) {
              if (_chuaCapNhat && i == 0) {
                return ThanhChuaCapNhat(onThuLai: _tai);
              }
              final don = _cacDon[i - (_chuaCapNhat ? 1 : 0)];
              return _TheDon(
                don: don,
                dangDoi: _dangDoi.contains(don.id),
                onChuyen: () => _chuyen(don),
              );
            },
          ),
        ),
      },
    );
  }
}

/// Một đơn: mã, trạng thái, các món, giờ lấy, ghi chú và nút sang bước kế tiếp.
class _TheDon extends StatelessWidget {
  const _TheDon({
    required this.don,
    required this.dangDoi,
    required this.onChuyen,
  });

  final ChiTietDon don;
  final bool dangDoi;
  final VoidCallback onChuyen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final phu = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final buoc = buocKeTiep(don);
    final gio = chuGioVietNam(don.gioLay);

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    don.maDon,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                _NhanTrangThai(trangThai: don.trangThai),
              ],
            ),
            const SizedBox(height: 8),
            for (final m in don.cacMon)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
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
            if (don.ghiChu != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'Ghi chú: ${don.ghiChu}',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    [
                      if (gio != null) 'Giờ lấy $gio',
                      tenCachTra(don.cachTra),
                    ].join(' · '),
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
                const SizedBox(width: 8),
                if (buoc != null)
                  FilledButton(
                    onPressed: dangDoi ? null : onChuyen,
                    child: dangDoi
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(buoc.nhan),
                  )
                else
                  Text('Chờ khách lấy', style: phu),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Nhãn trạng thái nhỏ ở góc thẻ.
class _NhanTrangThai extends StatelessWidget {
  const _NhanTrangThai({required this.trangThai});

  final String trangThai;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final xong = trangThai == daXong;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: xong
            ? theme.colorScheme.tertiaryContainer
            : theme.colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        tenTrangThai(trangThai),
        style: theme.textTheme.labelLarge?.copyWith(
          color: xong
              ? theme.colorScheme.onTertiaryContainer
              : theme.colorScheme.onSecondaryContainer,
        ),
      ),
    );
  }
}
