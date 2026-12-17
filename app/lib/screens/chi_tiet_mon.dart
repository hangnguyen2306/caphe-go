import 'package:material_ui/material_ui.dart';

import '../api/api_loi.dart';
import '../api/thuc_don_api.dart';
import '../dinh_dang.dart';
import '../gio_hang.dart';
import '../models/chi_tiet_mon.dart';
import '../models/gio_hang.dart';
import '../models/thuc_don.dart';
import '../phien.dart';
import '../theme.dart';
import '../widgets/man_dang_tai.dart';
import '../widgets/man_loi.dart';
import '../widgets/nut_chinh.dart';
import 'gio_hang.dart' as man;

/// Bốn trạng thái của màn: đang tải, có món, không tìm thấy (món tạm hết), lỗi mạng.
enum _TrangThai { dangTai, coMon, tamHet, loi }

/// Màn 4. Chi tiết món: chọn size, đá, đường, số lượng; giá trên nút đổi theo
/// (chỉ để xem, tiền thật do máy chủ tính khi đặt đơn).
///
/// `mon` là món đã có từ danh sách ở Trang chủ: tên, giá và ảnh hiện ngay trong lúc tải,
/// và vẫn hiện khi món vừa bị ẩn (tạm hết).
class ChiTietMon extends StatefulWidget {
  const ChiTietMon({super.key, required this.mon});

  final Mon mon;

  static const ten = 'Chi tiết món';

  @override
  State<ChiTietMon> createState() => _ChiTietMonState();
}

class _ChiTietMonState extends State<ChiTietMon> {
  _TrangThai _trangThai = _TrangThai.dangTai;
  MonChiTiet? _chiTiet;
  ApiLoi? _loi;

  // Lựa chọn hiện tại; null nghĩa là món không có nhóm lựa chọn đó.
  LuaChon? _size;
  LuaChon? _da;
  LuaChon? _duong;
  int _soLuong = 1;

  int _lanGoi = 0;
  bool _daTaiLanDau = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Chưa dùng được context trong initState, nên tải lần đầu ở đây.
    if (_daTaiLanDau) return;
    _daTaiLanDau = true;
    _tai();
  }

  Future<void> _tai() async {
    final lan = ++_lanGoi;
    final api = PhienScope.cua(context).api;
    setState(() {
      _trangThai = _TrangThai.dangTai;
      _loi = null;
    });
    try {
      final chiTiet = await layChiTietMon(api, widget.mon.id);
      if (!mounted || lan != _lanGoi) return;
      setState(() {
        _chiTiet = chiTiet;
        // Mặc định chọn lựa chọn đầu của mỗi nhóm (thứ tự của quán).
        _size = chiTiet.size.isEmpty ? null : chiTiet.size.first;
        _da = chiTiet.da.isEmpty ? null : chiTiet.da.first;
        _duong = chiTiet.duong.isEmpty ? null : chiTiet.duong.first;
        _soLuong = chiTiet.soLuongToiThieu;
        _trangThai = _TrangThai.coMon;
      });
    } on ApiLoi catch (loi) {
      if (!mounted || lan != _lanGoi) return;
      setState(() {
        _loi = loi;
        _trangThai = loi.code == ApiLoi.maMonKhongCo
            ? _TrangThai.tamHet
            : _TrangThai.loi;
      });
    }
  }

  /// Món để hiển thị: bản mới nhất từ máy chủ nếu đã tải được, chưa thì bản từ danh sách.
  Mon get _mon => _chiTiet?.mon ?? widget.mon;

  /// Giá một ly theo lựa chọn hiện tại. Chỉ để xem.
  int get _giaMotLy =>
      _mon.gia +
      (_size?.phuThu ?? 0) +
      (_da?.phuThu ?? 0) +
      (_duong?.phuThu ?? 0);

  Future<void> _themVaoGio() async {
    final gio = GioScope.cua(context);
    final messenger = ScaffoldMessenger.of(context);
    final mon = _mon;
    final size = _size == null ? '' : ', size ${_size!.ten}';
    final soLuong = _soLuong > 1 ? ', $_soLuong ly' : '';
    final ketQua = await gio.them(
      DongGio(
        monId: mon.id,
        tenMon: mon.ten,
        soLuong: _soLuong,
        size: _size?.ten,
        da: _da?.ten,
        duong: _duong?.ten,
      ),
      toiDa: _chiTiet?.soLuongToiDa ?? soLuongToiDaGio,
    );
    if (!mounted) return;
    final noiDung = switch (ketQua) {
      KetQuaThem.them ||
      KetQuaThem.gop => 'Đã thêm ${mon.ten}$size$soLuong vào giỏ',
      KetQuaThem.catToiDa =>
        'Mỗi món tối đa $soLuongToiDaGio ly, giỏ đã về mức tối đa.',
      KetQuaThem.gioDay =>
        'Giỏ đã đầy ($soDongToiDaGio dòng), bạn bớt món rồi thêm nhé.',
    };
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(noiDung),
          duration: const Duration(seconds: 3),
          action: SnackBarAction(
            label: 'Xem giỏ',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => const man.GioHang()),
            ),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text(ChiTietMon.ten)),
      body: switch (_trangThai) {
        _TrangThai.dangTai => const ManDangTai(thongBao: 'Đang tải món…'),
        _TrangThai.loi => ManLoi(
          thongBao: _loi?.message ?? 'Chưa kết nối được máy chủ',
          onThuLai: _tai,
        ),
        _TrangThai.tamHet => _noiDung(context, tamHet: true),
        _TrangThai.coMon => _noiDung(context, tamHet: false),
      },
      bottomNavigationBar: switch (_trangThai) {
        _TrangThai.coMon => _thanhDuoi(context, tamHet: false),
        _TrangThai.tamHet => _thanhDuoi(context, tamHet: true),
        _ => null,
      },
    );
  }

  Widget _noiDung(BuildContext context, {required bool tamHet}) {
    final theme = Theme.of(context);
    final mon = _mon;
    final chiTiet = _chiTiet;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        SizedBox(height: 120, child: _Anh(mon: mon)),
        const SizedBox(height: 16),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: Text(mon.ten, style: theme.textTheme.titleLarge)),
            const SizedBox(width: 12),
            Text(
              dinhDangGia(mon.gia),
              style: theme.textTheme.titleMedium?.copyWith(
                color: context.mauQuan.gia,
              ),
            ),
          ],
        ),
        if (mon.moTa != null && mon.moTa!.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            mon.moTa!,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
        if (tamHet) ...[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.colorScheme.errorContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(Icons.block, color: theme.colorScheme.onErrorContainer),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Món tạm hết',
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: theme.colorScheme.onErrorContainer,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => Navigator.maybePop(context),
              child: const Text('Xem món khác'),
            ),
          ),
        ],
        if (!tamHet && chiTiet != null) ...[
          if (chiTiet.size.isNotEmpty)
            _NhomChon(
              tieuDe: 'Size',
              cacChon: chiTiet.size,
              dangChon: _size,
              khiChon: (c) => setState(() => _size = c),
            ),
          if (chiTiet.da.isNotEmpty)
            _NhomChon(
              tieuDe: 'Đá',
              cacChon: chiTiet.da,
              dangChon: _da,
              khiChon: (c) => setState(() => _da = c),
            ),
          if (chiTiet.duong.isNotEmpty)
            _NhomChon(
              tieuDe: 'Đường',
              cacChon: chiTiet.duong,
              dangChon: _duong,
              khiChon: (c) => setState(() => _duong = c),
            ),
          const SizedBox(height: 16),
          _SoLuong(
            soLuong: _soLuong,
            toiThieu: chiTiet.soLuongToiThieu,
            toiDa: chiTiet.soLuongToiDa,
            khiDoi: (n) => setState(() => _soLuong = n),
          ),
          const SizedBox(height: 12),
          Text(
            'Giá tạm tính. Tiền thật do quán tính khi đặt đơn.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }

  Widget _thanhDuoi(BuildContext context, {required bool tamHet}) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            NutChinh(
              nhan: tamHet
                  ? 'Thêm vào giỏ'
                  : 'Thêm vào giỏ · ${dinhDangGia(_giaMotLy * _soLuong)}',
              // Món tạm hết thì khóa nút.
              onPressed: tamHet ? null : _themVaoGio,
            ),
          ],
        ),
      ),
    );
  }
}

/// Ảnh món, hoặc khối màu khi chưa có ảnh hay ảnh lỗi.
class _Anh extends StatelessWidget {
  const _Anh({required this.mon});

  final Mon mon;

  @override
  Widget build(BuildContext context) {
    final khoiMau = Container(color: mauAnhCuaMon(mon.id));
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: SizedBox(
        width: double.infinity,
        child: mon.anh == null
            ? khoiMau
            : Image.network(
                mon.anh!,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => khoiMau,
              ),
      ),
    );
  }
}

/// Một nhóm lựa chọn (Size, Đá hoặc Đường), chọn một trong nhiều.
class _NhomChon extends StatelessWidget {
  const _NhomChon({
    required this.tieuDe,
    required this.cacChon,
    required this.dangChon,
    required this.khiChon,
  });

  final String tieuDe;
  final List<LuaChon> cacChon;
  final LuaChon? dangChon;
  final ValueChanged<LuaChon> khiChon;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(tieuDe, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          // Wrap để nhiều lựa chọn tự xuống dòng, không tràn ngang ở màn hẹp.
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final chon in cacChon)
                ChoiceChip(
                  label: Text(
                    chon.phuThu > 0
                        ? '${chon.ten} (+${dinhDangGia(chon.phuThu)})'
                        : chon.ten,
                  ),
                  selected: chon.id == dangChon?.id,
                  onSelected: (_) => khiChon(chon),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Số lượng: nút − mờ ở mức tối thiểu, nút + mờ ở mức tối đa (giới hạn do máy chủ báo).
class _SoLuong extends StatelessWidget {
  const _SoLuong({
    required this.soLuong,
    required this.toiThieu,
    required this.toiDa,
    required this.khiDoi,
  });

  final int soLuong;
  final int toiThieu;
  final int toiDa;
  final ValueChanged<int> khiDoi;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      children: [
        Expanded(child: Text('Số lượng', style: theme.textTheme.titleMedium)),
        IconButton.filledTonal(
          tooltip: 'Giảm số lượng',
          onPressed: soLuong > toiThieu ? () => khiDoi(soLuong - 1) : null,
          icon: const Icon(Icons.remove),
        ),
        SizedBox(
          width: 48,
          child: Text(
            '$soLuong',
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium,
          ),
        ),
        IconButton.filledTonal(
          tooltip: 'Tăng số lượng',
          onPressed: soLuong < toiDa ? () => khiDoi(soLuong + 1) : null,
          icon: const Icon(Icons.add),
        ),
      ],
    );
  }
}
