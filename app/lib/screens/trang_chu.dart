import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../api/api_loi.dart';
import '../api/don_hang_api.dart';
import '../api/thuc_don_api.dart';
import '../gio_hang.dart';
import '../models/don_hang.dart';
import '../models/thuc_don.dart';
import '../phien.dart';
import '../thoi_gian.dart';
import '../widgets/man_dang_tai.dart';
import '../widgets/man_loi.dart';
import '../widgets/man_trong.dart';
import '../widgets/nut_chinh.dart';
import '../widgets/o_nhap.dart';
import '../widgets/the_mon.dart';
import 'chi_tiet_mon.dart';
import 'gio_hang.dart';
import 'theo_doi_don.dart';

// Dùng khi chưa tải được giờ mở cửa từ máy chủ.
const String _gioMoCuaMacDinh = '6:30 – 21:00';
// TODO: thay bằng địa chỉ thật của quán.
const String _diaChi = '123 Đường Mẫu, Phường Mẫu, TP. Hồ Chí Minh';

// Gõ xong chừng này thì mới hỏi máy chủ, để không hỏi sau từng chữ.
const Duration _doiGoXong = Duration(milliseconds: 400);

/// Bốn trạng thái của danh sách món.
enum _TrangThai { dangTai, coMon, khongTimThay, loi }

/// Màn 3. Trang chủ (tab đầu): thông tin quán, lọc theo nhóm, tìm theo tên và
/// danh sách món lấy từ `GET /api/v1/menu`. Hiện hết món một lần, không chia trang.
class TrangChu extends StatefulWidget {
  const TrangChu({super.key, this.bayGio});

  static const ten = 'Trang chủ';

  /// Chỉ bài kiểm tra mới thay: cách lấy giờ hiện tại (để biết đơn nào lấy trong hôm nay).
  final DateTime Function()? bayGio;

  @override
  State<TrangChu> createState() => _TrangChuState();
}

class _TrangChuState extends State<TrangChu> {
  final _timController = TextEditingController();
  Timer? _doiGo;

  /// null nghĩa là "Tất cả".
  int? _nhomDangChon;
  String _tuKhoa = '';

  /// Các nhóm để làm nút lọc. Chỉ lấy từ lần tải đầy đủ (không lọc), vì khi
  /// đang lọc máy chủ chỉ trả nhóm khớp.
  List<Nhom> _cacNhomLoc = const [];
  ThucDon? _thucDon;
  ApiLoi? _loi;
  _TrangThai _trangThai = _TrangThai.dangTai;

  /// Số thứ tự lần gọi mới nhất, để bỏ trả lời cũ về muộn (gõ hay bấm nhanh).
  int _lanGoi = 0;
  bool _daTaiLanDau = false;

  /// Đơn còn đang làm của khách, cho thanh "Đơn đang làm" (rỗng thì không hiện thanh).
  List<DonTomTat> _donDangLam = const [];
  int _lanGoiDon = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Chưa dùng được context trong initState, nên tải lần đầu ở đây.
    if (_daTaiLanDau) return;
    _daTaiLanDau = true;
    _tai();
    _taiDonDangLam();
  }

  /// Tải lại thanh "Đơn đang làm". Lỗi (mất mạng, tài khoản không phải khách...) thì giữ
  /// nguyên thanh như cũ, không che thực đơn.
  Future<void> _taiDonDangLam() async {
    final lan = ++_lanGoiDon;
    try {
      final cacDon = await layDonDangLam(
        PhienScope.cua(context).api,
        (widget.bayGio ?? DateTime.now)(),
      );
      if (!mounted || lan != _lanGoiDon) return;
      setState(() => _donDangLam = cacDon);
    } on ApiLoi {
      // Bỏ qua: lần quay lại Trang chủ sau sẽ thử lại.
    }
  }

  /// Mở một màn; quay về thì tải lại thanh "Đơn đang làm" (có thể vừa đặt hoặc hủy đơn).
  Future<void> _mo(Widget man) async {
    await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => man));
    if (mounted) _taiDonDangLam();
  }

  @override
  void dispose() {
    _doiGo?.cancel();
    _timController.dispose();
    super.dispose();
  }

  Future<void> _tai() async {
    final lan = ++_lanGoi;
    final api = PhienScope.cua(context).api;
    setState(() {
      _trangThai = _TrangThai.dangTai;
      _loi = null;
    });
    try {
      final thucDon = await layThucDon(
        api,
        nhomId: _nhomDangChon,
        tuKhoa: _tuKhoa,
      );
      if (!mounted || lan != _lanGoi) return;
      setState(() {
        _thucDon = thucDon;
        if (!_dangLoc) _cacNhomLoc = thucDon.cacNhom;
        _trangThai = thucDon.tongSoMon == 0
            ? _TrangThai.khongTimThay
            : _TrangThai.coMon;
      });
    } on ApiLoi catch (loi) {
      if (!mounted || lan != _lanGoi) return;
      setState(() {
        _loi = loi;
        _trangThai = _TrangThai.loi;
      });
    }
  }

  bool get _dangLoc => _nhomDangChon != null || _tuKhoa.isNotEmpty;

  void _chonNhom(int? id) {
    if (id == _nhomDangChon) return;
    _nhomDangChon = id;
    _tai();
  }

  void _datTuKhoa(String chu) {
    final moi = chu.trim();
    if (moi == _tuKhoa) return;
    _tuKhoa = moi;
    _tai();
  }

  void _khiGoChu(String chu) {
    setState(() {}); // để nút xóa chữ hiện hoặc ẩn
    _doiGo?.cancel();
    _doiGo = Timer(_doiGoXong, () => _datTuKhoa(chu));
  }

  void _xemTatCa() {
    _doiGo?.cancel();
    _timController.clear();
    _tuKhoa = '';
    _nhomDangChon = null;
    _tai();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final gio = _thucDon?.gioMoCua != null && _thucDon?.gioDongCua != null
        ? '${_thucDon!.gioMoCua} – ${_thucDon!.gioDongCua}'
        : _gioMoCuaMacDinh;

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 72,
        actions: [
          _NutGio(
            soLy: GioScope.cua(context).tongSoLy,
            onPressed: () => _mo(const GioHang()),
          ),
        ],
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'CàPhê Go',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              'Đặt trước, lấy liền',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodyMedium,
            ),
          ],
        ),
      ),
      body: CustomScrollView(
        slivers: [
          if (_donDangLam.isNotEmpty)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              sliver: SliverToBoxAdapter(
                child: _ThanhDonDangLam(
                  cacDon: _donDangLam,
                  onTap: () => _mo(
                    TheoDoiDon(
                      donId: _donDangLam.first.id,
                      maDon: _donDangLam.first.maDon,
                    ),
                  ),
                ),
              ),
            ),
          SliverPadding(
            padding: const EdgeInsets.all(16),
            sliver: SliverToBoxAdapter(child: _ThongTinQuan(gio: gio)),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverToBoxAdapter(child: _oTimKiem()),
          ),
          SliverToBoxAdapter(child: _hangNutLoc()),
          ..._noiDung(context),
          const SliverToBoxAdapter(child: SizedBox(height: 16)),
        ],
      ),
    );
  }

  Widget _oTimKiem() {
    return ONhap(
      nhan: 'Tìm món',
      controller: _timController,
      maxLength: 100,
      textInputAction: TextInputAction.search,
      prefixIcon: const Icon(Icons.search),
      suffixIcon: _timController.text.isEmpty
          ? null
          : IconButton(
              tooltip: 'Xóa chữ đã gõ',
              icon: const Icon(Icons.close),
              onPressed: () {
                _timController.clear();
                _doiGo?.cancel();
                setState(() {});
                _datTuKhoa('');
              },
            ),
      onChanged: _khiGoChu,
      onSubmitted: (chu) {
        _doiGo?.cancel();
        _datTuKhoa(chu);
      },
    );
  }

  Widget _hangNutLoc() {
    return SizedBox(
      height: 56,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        children: [
          _nutLoc('Tất cả', _nhomDangChon == null, () => _chonNhom(null)),
          for (final nhom in _cacNhomLoc)
            _nutLoc(
              nhom.ten,
              _nhomDangChon == nhom.id,
              () => _chonNhom(nhom.id),
            ),
        ],
      ),
    );
  }

  Widget _nutLoc(String ten, bool daChon, VoidCallback khiChon) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(ten),
        selected: daChon,
        onSelected: (_) => khiChon(),
      ),
    );
  }

  /// Phần dưới cùng của màn: một trong bốn trạng thái.
  List<Widget> _noiDung(BuildContext context) {
    switch (_trangThai) {
      case _TrangThai.dangTai:
        return [
          const SliverFillRemaining(
            hasScrollBody: false,
            child: ManDangTai(thongBao: 'Đang tải thực đơn…'),
          ),
        ];
      case _TrangThai.loi:
        return [
          SliverFillRemaining(
            hasScrollBody: false,
            child: ManLoi(
              thongBao: _loi?.message ?? 'Chưa kết nối được máy chủ',
              onThuLai: _tai,
            ),
          ),
        ];
      case _TrangThai.khongTimThay:
        return [
          SliverFillRemaining(
            hasScrollBody: false,
            child: _dangLoc
                ? ManTrong(
                    tieuDe: 'Không tìm thấy món nào',
                    moTa: 'Bạn thử từ khóa khác, hoặc xem tất cả các món.',
                    bieuTuong: Icons.search_off,
                    hanhDong: NutChinh(
                      nhan: 'Xem tất cả',
                      onPressed: _xemTatCa,
                    ),
                  )
                : const ManTrong(
                    tieuDe: 'Quán chưa có món nào đang bán',
                    moTa: 'Bạn quay lại sau nhé.',
                    bieuTuong: Icons.coffee_outlined,
                  ),
          ),
        ];
      case _TrangThai.coMon:
        return _danhSachMon(context);
    }
  }

  List<Widget> _danhSachMon(BuildContext context) {
    final nhom = _thucDon!.cacNhom.where((n) => n.cacMon.isNotEmpty).toList();
    // Chữ to hơn thì thẻ cao hơn, để không bị tràn.
    final heSoChu = MediaQuery.textScalerOf(context).scale(1);
    final chieuCaoThe = 120 + 76 * heSoChu;
    final coTieuDe = nhom.length > 1;

    return [
      for (final n in nhom) ...[
        if (coTieuDe)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            sliver: SliverToBoxAdapter(
              child: Text(
                n.ten,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
          ),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(16, coTieuDe ? 0 : 8, 16, 0),
          sliver: SliverGrid.builder(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              mainAxisExtent: chieuCaoThe,
            ),
            itemCount: n.cacMon.length,
            itemBuilder: (context, i) => TheMon(
              mon: n.cacMon[i],
              onTap: () => _mo(ChiTietMon(mon: n.cacMon[i])),
            ),
          ),
        ),
      ],
    ];
  }
}

class _ThongTinQuan extends StatelessWidget {
  const _ThongTinQuan({required this.gio});

  final String gio;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primary,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          _DongThongTin(icon: Icons.schedule, noiDung: 'Mở cửa $gio'),
          const SizedBox(height: 8),
          const _DongThongTin(icon: Icons.location_on, noiDung: _diaChi),
        ],
      ),
    );
  }
}

class _DongThongTin extends StatelessWidget {
  const _DongThongTin({required this.icon, required this.noiDung});

  final IconData icon;
  final String noiDung;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final mauChuTrang = theme.colorScheme.onPrimary;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: mauChuTrang, size: 20),
        const SizedBox(width: 8),
        // Expanded để chữ dài tự xuống dòng thay vì tràn ngang.
        Expanded(
          child: Text(
            noiDung,
            style: theme.textTheme.bodyLarge?.copyWith(color: mauChuTrang),
          ),
        ),
      ],
    );
  }
}

/// Thanh "Đơn đang làm" ở đầu Trang chủ: đơn có giờ lấy sớm nhất; bấm mở Theo dõi đơn.
class _ThanhDonDangLam extends StatelessWidget {
  const _ThanhDonDangLam({required this.cacDon, required this.onTap});

  final List<DonTomTat> cacDon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final mauChu = theme.colorScheme.onSecondaryContainer;
    final don = cacDon.first;
    final gio = chuGioVietNam(don.gioLay);
    final conLai = cacDon.length - 1;
    final dong2 = [
      tenTrangThai(don.trangThai),
      if (gio != null) 'lấy lúc $gio',
      if (conLai > 0) 'và $conLai đơn khác',
    ].join(' · ');

    return Material(
      color: theme.colorScheme.secondaryContainer,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Icon(Icons.local_cafe_outlined, color: mauChu),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Đơn đang làm · ${don.maDon}',
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: mauChu,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      dong2,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: mauChu,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: mauChu),
            ],
          ),
        ),
      ),
    );
  }
}

/// Nút giỏ hàng ở góc trên: hiện số ly trong giỏ, bấm mở màn Giỏ hàng.
class _NutGio extends StatelessWidget {
  const _NutGio({required this.soLy, required this.onPressed});

  final int soLy;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: soLy > 0 ? 'Giỏ hàng, $soLy ly' : 'Giỏ hàng',
      onPressed: onPressed,
      icon: Badge(
        isLabelVisible: soLy > 0,
        label: Text('$soLy'),
        child: const Icon(Icons.shopping_cart_outlined),
      ),
    );
  }
}
