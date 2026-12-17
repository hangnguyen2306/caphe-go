import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../api/api_loi.dart';
import '../api/gio_hang_api.dart';
import '../dinh_dang.dart';
import '../gio_hang.dart';
import '../models/bao_gia.dart';
import '../models/gio_hang.dart';
import '../phien.dart';
import '../theme.dart';
import '../widgets/man_trong.dart';
import '../widgets/nut_chinh.dart';
import '../widgets/o_nhap.dart';
import 'thanh_toan.dart';

// Đổi số lượng liên tục thì chờ chừng này rồi mới hỏi giá một lần.
const Duration _doiTinhGia = Duration(milliseconds: 300);

/// Trạng thái phần giá của giỏ.
enum _TrangThaiGia { dangTinh, coGia, loi, coMonHet }

/// Màn 5. Giỏ hàng: các món kèm size, đá, đường; đổi số lượng 1 đến 20; xóa món;
/// nhập mã giảm giá. **Mọi số tiền (giá từng dòng, số tiền giảm, tổng) do máy chủ tính**
/// qua `POST /orders/preview`; app chỉ hiển thị.
class GioHang extends StatefulWidget {
  const GioHang({super.key});

  static const ten = 'Giỏ hàng';

  @override
  State<GioHang> createState() => _GioHangState();
}

class _GioHangState extends State<GioHang> {
  final _maController = TextEditingController();
  Timer? _doiGo;
  GioHangMay? _gio;

  _TrangThaiGia _trangThai = _TrangThaiGia.dangTinh;
  BaoGia? _baoGia;
  ApiLoi? _loi;

  /// Số của các món trong giỏ đã hết (máy chủ báo), để đánh dấu dòng.
  Set<int> _monHet = const {};

  /// Mã giảm giá đang áp dụng (null nếu chưa áp).
  String? _maDangDung;
  String? _loiMa;
  bool _dangApMa = false;

  int _lanGoi = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Chưa dùng được context trong initState, nên gắn theo dõi giỏ và tính giá lần đầu ở đây.
    if (_gio != null) return;
    _gio = GioScope.cua(context)..addListener(_khiGioDoi);
    if (!_gio!.trong) _tinhGia();
  }

  @override
  void dispose() {
    _doiGo?.cancel();
    _gio?.removeListener(_khiGioDoi);
    _maController.dispose();
    super.dispose();
  }

  /// Giỏ đổi (thêm, bớt, đổi số lượng): hỏi lại giá sau khi ngừng bấm một lúc.
  void _khiGioDoi() {
    _doiGo?.cancel();
    if (_gio!.trong) {
      _lanGoi++; // bỏ trả lời giá đang chờ
      _baoGia = null;
      _maDangDung = null;
      _loiMa = null;
      return;
    }
    setState(() {
      _trangThai = _TrangThaiGia.dangTinh;
      _baoGia = null;
    });
    _doiGo = Timer(_doiTinhGia, _tinhGia);
  }

  _LoaiLoi _phanLoai(ApiLoi loi) => switch (loi.code) {
    ApiLoi.maMaGiamSai || ApiLoi.maMaGiamQuaNhieu => _LoaiLoi.maGiam,
    ApiLoi.maMonHet => _LoaiLoi.monHet,
    _ => _LoaiLoi.khac,
  };

  /// Hỏi máy chủ giá của cả giỏ (kèm mã đang áp dụng, nếu có).
  Future<void> _tinhGia() async {
    final lan = ++_lanGoi;
    final api = PhienScope.cua(context).api;
    final cacDong = _gio!.cacDong;
    if (cacDong.isEmpty) return;
    setState(() {
      _trangThai = _TrangThaiGia.dangTinh;
      _loi = null;
    });
    try {
      BaoGia baoGia;
      try {
        baoGia = await xemTruocTien(api, cacDong, maGiam: _maDangDung);
      } on ApiLoi catch (loi) {
        // Mã đang áp dụng mà nay không dùng được (hết hạn, hết lượt...): bỏ mã, báo dưới ô, tính lại không mã.
        if (_maDangDung == null || _phanLoai(loi) != _LoaiLoi.maGiam) {
          rethrow;
        }
        if (!mounted || lan != _lanGoi) return;
        setState(() {
          _loiMa = loi.message;
          _maDangDung = null;
        });
        baoGia = await xemTruocTien(api, cacDong);
      }
      if (!mounted || lan != _lanGoi) return;
      setState(() {
        _baoGia = baoGia;
        _monHet = const {};
        _trangThai = _TrangThaiGia.coGia;
      });
    } on ApiLoi catch (loi) {
      if (!mounted || lan != _lanGoi) return;
      setState(() {
        _baoGia = null;
        _loi = loi;
        if (_phanLoai(loi) == _LoaiLoi.monHet) {
          _monHet = _soCacMonHet(loi);
          _trangThai = _TrangThaiGia.coMonHet;
        } else {
          _trangThai = _TrangThaiGia.loi;
        }
      });
    }
  }

  /// Lấy số các món hết từ phần `products` của lỗi.
  Set<int> _soCacMonHet(ApiLoi loi) {
    final ds = loi.chiTiet['products'];
    return {
      if (ds is List)
        for (final m in ds)
          if (m is Map && m['product_id'] is int) m['product_id'] as int,
    };
  }

  /// Khách bấm "Áp dụng": hỏi máy chủ giá khi có mã. Sai thì báo câu của máy chủ dưới ô.
  Future<void> _apDungMa() async {
    final ma = _maController.text.trim();
    if (ma.isEmpty) {
      setState(() => _loiMa = 'Bạn nhập mã giảm giá trước nhé.');
      return;
    }
    final lan = ++_lanGoi;
    final api = PhienScope.cua(context).api;
    setState(() {
      _dangApMa = true;
      _loiMa = null;
    });
    try {
      final baoGia = await xemTruocTien(api, _gio!.cacDong, maGiam: ma);
      if (!mounted || lan != _lanGoi) return;
      setState(() {
        _baoGia = baoGia;
        _maDangDung = baoGia.maGiam ?? ma;
        _maController.clear();
        _monHet = const {};
        _trangThai = _TrangThaiGia.coGia;
      });
    } on ApiLoi catch (loi) {
      if (!mounted || lan != _lanGoi) return;
      // Giữ nguyên chữ đã nhập; câu báo lấy từ máy chủ.
      setState(() => _loiMa = loi.message);
    } finally {
      if (mounted) setState(() => _dangApMa = false);
    }
  }

  void _boMa() {
    _maDangDung = null;
    _loiMa = null;
    _tinhGia();
  }

  @override
  Widget build(BuildContext context) {
    final gio = GioScope.cua(context);

    return Scaffold(
      appBar: AppBar(title: const Text(GioHang.ten)),
      body: gio.trong
          ? ManTrong(
              tieuDe: 'Giỏ hàng trống',
              moTa: 'Chọn món ở Trang chủ để bỏ vào giỏ.',
              bieuTuong: Icons.shopping_cart_outlined,
              hanhDong: NutChinh(
                nhan: 'Xem thực đơn',
                onPressed: () => Navigator.maybePop(context),
              ),
            )
          : _noiDungGio(context, gio),
      bottomNavigationBar: gio.trong
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                // Chỉ cho sang Thanh toán khi máy chủ đã báo giá (không có món hết, không lỗi).
                child: NutChinh(
                  nhan: 'Thanh toán',
                  onPressed:
                      _trangThai == _TrangThaiGia.coGia && _baoGia != null
                      ? () => Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                ThanhToan(maGiam: _maDangDung, baoGia: _baoGia),
                          ),
                        )
                      : null,
                ),
              ),
            ),
    );
  }

  Widget _noiDungGio(BuildContext context, GioHangMay gio) {
    final theme = Theme.of(context);
    final cacDong = gio.cacDong;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (_trangThai == _TrangThaiGia.coMonHet && _loi != null)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.colorScheme.errorContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              '${_loi!.message}\nBạn xóa món đó khỏi giỏ để tiếp tục nhé.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onErrorContainer,
              ),
            ),
          ),
        for (var i = 0; i < cacDong.length; i++)
          _TheDong(
            dong: cacDong[i],
            gia: _trangThai == _TrangThaiGia.coGia && _baoGia != null
                ? _baoGia!.cacDong[i]
                : null,
            hetHang: _monHet.contains(cacDong[i].monId),
            khiDoiSoLuong: (n) => gio.doiSoLuong(cacDong[i].khoa, n),
            khiXoa: () => gio.xoa(cacDong[i].khoa),
          ),
        const SizedBox(height: 8),
        _oMaGiamGia(theme),
        const SizedBox(height: 16),
        _phanTien(theme),
      ],
    );
  }

  Widget _oMaGiamGia(ThemeData theme) {
    if (_maDangDung != null) {
      // Đã áp mã: hiện mã và số tiền giảm (từ máy chủ), có nút bỏ mã.
      return Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
          child: Row(
            children: [
              Icon(Icons.sell_outlined, color: context.mauQuan.thanhCong),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _baoGia == null
                      ? 'Mã $_maDangDung'
                      : 'Mã $_maDangDung: −${dinhDangGia(_baoGia!.giam)}',
                  style: theme.textTheme.titleSmall,
                ),
              ),
              TextButton(onPressed: _boMa, child: const Text('Bỏ mã')),
            ],
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: ONhap(
                nhan: 'Mã giảm giá',
                controller: _maController,
                loi: _loiMa,
                maxLength: 50,
                textInputAction: TextInputAction.done,
                textCapitalization: TextCapitalization.characters,
                onChanged: (_) {
                  if (_loiMa != null) setState(() => _loiMa = null);
                },
                onSubmitted: (_) {
                  if (!_dangApMa) _apDungMa();
                },
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              height: 56,
              child: FilledButton.tonal(
                onPressed: _dangApMa ? null : _apDungMa,
                child: _dangApMa
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Áp dụng'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _phanTien(ThemeData theme) {
    switch (_trangThai) {
      case _TrangThaiGia.dangTinh:
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: 12),
            Text('Đang tính tiền…', style: theme.textTheme.bodyMedium),
          ],
        );
      case _TrangThaiGia.loi:
        return Column(
          children: [
            Text(
              _loi?.message ?? 'Chưa kết nối được máy chủ',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
            TextButton(onPressed: _tinhGia, child: const Text('Thử lại')),
          ],
        );
      case _TrangThaiGia.coMonHet:
        return const SizedBox.shrink();
      case _TrangThaiGia.coGia:
        final bg = _baoGia;
        if (bg == null) return const SizedBox.shrink();
        return Column(
          children: [
            _DongTien(nhan: 'Tạm tính', soTien: bg.tamTinh),
            if (bg.giam > 0)
              _DongTien(
                nhan: 'Giảm giá${bg.maGiam == null ? '' : ' (${bg.maGiam})'}',
                soTien: -bg.giam,
                mau: context.mauQuan.thanhCong,
              ),
            const Divider(),
            _DongTien(nhan: 'Tổng cộng', soTien: bg.tong, dam: true),
          ],
        );
    }
  }
}

/// Phân loại lỗi để màn biết xử lý: lỗi của mã giảm giá, có món hết, hay lỗi khác.
enum _LoaiLoi { maGiam, monHet, khac }

class _DongTien extends StatelessWidget {
  const _DongTien({
    required this.nhan,
    required this.soTien,
    this.dam = false,
    this.mau,
  });

  final String nhan;
  final int soTien;
  final bool dam;
  final Color? mau;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final kieu = (dam ? theme.textTheme.titleMedium : theme.textTheme.bodyLarge)
        ?.copyWith(color: mau);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(child: Text(nhan, style: kieu)),
          Text(
            soTien < 0 ? '−${dinhDangGia(-soTien)}' : dinhDangGia(soTien),
            style: kieu,
          ),
        ],
      ),
    );
  }
}

class _TheDong extends StatelessWidget {
  const _TheDong({
    required this.dong,
    required this.gia,
    required this.hetHang,
    required this.khiDoiSoLuong,
    required this.khiXoa,
  });

  final DongGio dong;

  /// Giá do máy chủ báo; null khi chưa có (đang tính, hoặc lỗi).
  final DongGia? gia;
  final bool hetHang;
  final ValueChanged<int> khiDoiSoLuong;
  final VoidCallback khiXoa;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final moTa = dong.moTaLuaChon;

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(dong.tenMon, style: theme.textTheme.titleMedium),
                ),
                if (gia != null) ...[
                  const SizedBox(width: 8),
                  Text(
                    dinhDangGia(gia!.thanhTien),
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: context.mauQuan.gia,
                    ),
                  ),
                ],
              ],
            ),
            if (moTa.isNotEmpty)
              Text(
                moTa,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            if (hetHang)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'Món tạm hết',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
              ),
            const SizedBox(height: 4),
            Row(
              children: [
                IconButton.filledTonal(
                  tooltip: 'Giảm số lượng',
                  onPressed: dong.soLuong > soLuongToiThieuGio
                      ? () => khiDoiSoLuong(dong.soLuong - 1)
                      : null,
                  icon: const Icon(Icons.remove),
                ),
                SizedBox(
                  width: 44,
                  child: Text(
                    '${dong.soLuong}',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                IconButton.filledTonal(
                  tooltip: 'Tăng số lượng',
                  onPressed: dong.soLuong < soLuongToiDaGio
                      ? () => khiDoiSoLuong(dong.soLuong + 1)
                      : null,
                  icon: const Icon(Icons.add),
                ),
                const Spacer(),
                IconButton(
                  tooltip: 'Xóa ${dong.tenMon} khỏi giỏ',
                  onPressed: khiXoa,
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
