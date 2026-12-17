import 'package:material_ui/material_ui.dart';

import '../api/api_loi.dart';
import '../api/don_hang_api.dart';
import '../dinh_dang.dart';
import '../gio_hang.dart';
import '../ma_yeu_cau.dart';
import '../models/bao_gia.dart';
import '../models/don_hang.dart';
import '../phien.dart';
import '../theme.dart';
import '../thoi_gian.dart';
import '../widgets/nut_chinh.dart';
import '../widgets/o_nhap.dart';
import 'theo_doi_don.dart';

const int _ghiChuToiDa = 200;

/// Màn 6. Thanh toán: chọn giờ lấy, cách trả, ghi chú rồi gửi đơn (việc 8).
///
/// Không gửi giá hay tổng tiền. Mỗi lần đặt dùng một mã yêu cầu (`Idempotency-Key`) giữ nguyên
/// tới khi thành công, nên bấm liên tục hoặc thử lại sau lỗi mạng vẫn chỉ ra một đơn.
/// Đặt xong thì xóa giỏ, hiện mã đơn và nút mở màn Theo dõi đơn.
class ThanhToan extends StatefulWidget {
  const ThanhToan({super.key, this.maGiam, this.baoGia, this.bayGio});

  static const ten = 'Thanh toán';

  /// Mã giảm giá đang áp ở giỏ (nếu có).
  final String? maGiam;

  /// Giá giỏ do máy chủ báo ở màn Giỏ hàng, chỉ để khách xem lại tổng trước khi xác nhận.
  final BaoGia? baoGia;

  /// Chỉ bài kiểm tra mới thay: cách lấy giờ hiện tại.
  final DateTime Function()? bayGio;

  @override
  State<ThanhToan> createState() => _ThanhToanState();
}

class _ThanhToanState extends State<ThanhToan> {
  final _gioController = TextEditingController();
  final _ghiChuController = TextEditingController();

  TimeOfDay? _gioLay;
  String _cachTra = 'cash';

  String? _loiGio;
  String? _loiGhiChu;
  String? _loiCachTra;

  /// Lỗi chung (không thuộc ô nào): món hết, mã giảm giá hết, mất mạng...
  String? _loiChung;
  bool _dangGui = false;

  /// Mã yêu cầu của lần đặt này và nội dung nó đi kèm. Nội dung đổi thì tạo mã mới.
  String? _maYeuCau;
  String? _noiDungCuaMa;

  DonDaDat? _donDaDat;

  DateTime _bayGio() => (widget.bayGio ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    // Gợi ý sẵn một giờ lấy hợp lệ (khoảng 15 phút nữa), khách đổi được.
    final goiY = goiYGioLay(_bayGio());
    if (goiY != null) _datGio(goiY);
  }

  @override
  void dispose() {
    _gioController.dispose();
    _ghiChuController.dispose();
    super.dispose();
  }

  void _datGio(TimeOfDay gio) {
    _gioLay = gio;
    _gioController.text = chuGio(gio);
  }

  Future<void> _chonGio() async {
    final gio = await showTimePicker(
      context: context,
      initialTime: _gioLay ?? goiYGioLay(_bayGio()) ?? TimeOfDay.now(),
      helpText: 'Chọn giờ lấy',
      cancelText: 'Huỷ',
      confirmText: 'Chọn',
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (gio == null || !mounted) return;
    setState(() {
      _datGio(gio);
      // Báo ngay nếu giờ vừa chọn không dùng được.
      _loiGio = kiemTraGioLay(gio, _bayGio());
    });
  }

  /// Nội dung của lần đặt: đổi bất kỳ phần nào thì phải dùng mã yêu cầu mới
  /// (cùng mã mà khác nội dung, máy chủ sẽ từ chối).
  String _noiDung(GioHangMay gio, String gioLay) => [
    gioLay,
    _cachTra,
    _ghiChuController.text.trim(),
    widget.maGiam ?? '',
    for (final d in gio.cacDong) '${d.khoa}x${d.soLuong}',
  ].join('\n');

  Future<void> _xacNhan() async {
    if (_dangGui) return; // bấm liên tục: chỉ một lần gửi
    final bayGio = _bayGio();
    final loiGio = kiemTraGioLay(_gioLay, bayGio);
    final loiGhiChu =
        _ghiChuController.text.trim().characters.length > _ghiChuToiDa
        ? 'Ghi chú tối đa $_ghiChuToiDa ký tự.'
        : null;
    setState(() {
      _loiGio = loiGio;
      _loiGhiChu = loiGhiChu;
      _loiCachTra = null;
      _loiChung = null;
    });
    if (loiGio != null || loiGhiChu != null) return;

    final gio = GioScope.cua(context);
    if (gio.trong) {
      setState(
        () => _loiChung = 'Giỏ đang trống, bạn chọn món rồi hãy đặt nhé.',
      );
      return;
    }
    final api = PhienScope.cua(context).api;
    final gioLay = isoGioLay(_gioLay!, bayGio);
    final noiDung = _noiDung(gio, gioLay);
    if (_maYeuCau == null || _noiDungCuaMa != noiDung) {
      _maYeuCau = taoMaYeuCau();
      _noiDungCuaMa = noiDung;
    }

    setState(() => _dangGui = true);
    try {
      final don = await datDon(
        api,
        maYeuCau: _maYeuCau!,
        cacDong: gio.cacDong,
        gioLay: gioLay,
        cachTra: _cachTra,
        maGiam: widget.maGiam,
        ghiChu: _ghiChuController.text,
      );
      await gio.xoaHet(); // đặt xong mới xóa giỏ
      if (!mounted) return;
      setState(() => _donDaDat = don);
    } on ApiLoi catch (loi) {
      if (!mounted) return;
      // Giữ nguyên chữ đã nhập và giỏ hàng; báo dưới đúng ô nếu biết ô nào.
      setState(() => _baoLoi(loi));
    } finally {
      if (mounted) setState(() => _dangGui = false);
    }
  }

  void _baoLoi(ApiLoi loi) {
    final f = loi.fields;
    if (f['pickup_at'] != null ||
        loi.code == 'PICKUP_OUTSIDE_HOURS' ||
        loi.code == 'PICKUP_TOO_SOON') {
      _loiGio = f['pickup_at'] ?? loi.message;
    }
    if (f['note'] != null) _loiGhiChu = f['note'];
    if (f['payment_method'] != null) _loiCachTra = f['payment_method'];
    final daBaoDuoiO =
        _loiGio != null || _loiGhiChu != null || _loiCachTra != null;
    if (daBaoDuoiO) return;

    _loiChung = switch (loi.code) {
      ApiLoi.maMatMang => 'Chưa gửi được đơn. Bạn kiểm tra mạng rồi bấm Xác nhận lại nhé (sẽ không bị đặt trùng).',
      ApiLoi.maMaGiamSai =>
        '${loi.message} Bạn quay lại giỏ để bỏ hoặc đổi mã nhé.',
      ApiLoi.maMonHet => '${loi.message} Bạn quay lại giỏ để xóa món đó nhé.',
      _ => loi.message,
    };
  }

  @override
  Widget build(BuildContext context) {
    final don = _donDaDat;
    return Scaffold(
      appBar: AppBar(
        title: Text(don == null ? ThanhToan.ten : 'Đã đặt đơn'),
        automaticallyImplyLeading: don == null,
      ),
      body: don == null ? _form(context) : _DaDat(don: don),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: don == null
              ? NutChinh(
                  nhan: 'Xác nhận đặt đơn',
                  dangXuLy: _dangGui,
                  onPressed: _xacNhan,
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    NutChinh(
                      nhan: 'Theo dõi đơn',
                      // Bỏ các màn đặt hàng phía sau: quay lại từ Theo dõi đơn là về Trang chủ.
                      onPressed: () => Navigator.of(context).pushAndRemoveUntil(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              TheoDoiDon(donId: don.id, maDon: don.maDon),
                        ),
                        (route) => route.isFirst,
                      ),
                    ),
                    const SizedBox(height: 8),
                    NutChinh(
                      nhan: 'Về Trang chủ',
                      kieuPhu: true,
                      onPressed: () =>
                          Navigator.of(context)
                              .popUntil((route) => route.isFirst),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _form(BuildContext context) {
    final theme = Theme.of(context);
    final gio = GioScope.cua(context);

    // Form ngắn: dựng đủ mọi ô một lần (không dựng dần như danh sách dài).
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Tóm tắt đơn', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final d in gio.cacDong)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${d.soLuong} × ${d.tenMon}',
                            style: theme.textTheme.bodyLarge,
                          ),
                          if (d.moTaLuaChon.isNotEmpty)
                            Text(
                              d.moTaLuaChon,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                        ],
                      ),
                    ),
                  if (widget.baoGia != null) ...[
                    const Divider(),
                    if (widget.baoGia!.giam > 0)
                      Text(
                        'Giảm giá${widget.baoGia!.maGiam == null ? '' : ' (${widget.baoGia!.maGiam})'}: '
                        '−${dinhDangGia(widget.baoGia!.giam)}',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: context.mauQuan.thanhCong,
                        ),
                      ),
                    Text(
                      'Tổng cộng: ${dinhDangGia(widget.baoGia!.tong)}',
                      style: theme.textTheme.titleMedium,
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (_loiChung != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: theme.colorScheme.errorContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                _loiChung!,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onErrorContainer,
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
          ONhap(
            nhan: 'Giờ lấy',
            goiY: 'Hôm nay, từ 6:30 đến 21:00, sau bây giờ ít nhất 10 phút.',
            controller: _gioController,
            readOnly: true,
            onTap: _dangGui ? null : _chonGio,
            suffixIcon: const Icon(Icons.schedule),
            loi: _loiGio,
          ),
          const SizedBox(height: 16),
          Text('Cách trả', style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          _LuaChonCachTra(
            nhan: 'Tiền mặt tại quầy',
            bieuTuong: Icons.payments_outlined,
            daChon: _cachTra == 'cash',
            khiChon: _dangGui ? null : () => setState(() => _cachTra = 'cash'),
          ),
          _LuaChonCachTra(
            nhan: 'Chuyển khoản VietQR',
            bieuTuong: Icons.qr_code_2,
            daChon: _cachTra == 'vietqr',
            khiChon: _dangGui
                ? null
                : () => setState(() => _cachTra = 'vietqr'),
          ),
          if (_loiCachTra != null)
            Padding(
              padding: const EdgeInsets.only(left: 16, top: 4),
              child: Text(
                _loiCachTra!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ),
          const SizedBox(height: 16),
          ONhap(
            nhan: 'Ghi chú cho quán (không bắt buộc)',
            controller: _ghiChuController,
            maxLength: _ghiChuToiDa,
            hienDemChu: true,
            soDong: 3,
            textCapitalization: TextCapitalization.sentences,
            loi: _loiGhiChu,
            onChanged: (_) {
              if (_loiGhiChu != null) setState(() => _loiGhiChu = null);
            },
          ),
        ],
      ),
    );
  }
}

/// Một cách trả để chọn (chọn một trong hai).
class _LuaChonCachTra extends StatelessWidget {
  const _LuaChonCachTra({
    required this.nhan,
    required this.bieuTuong,
    required this.daChon,
    required this.khiChon,
  });

  final String nhan;
  final IconData bieuTuong;
  final bool daChon;
  final VoidCallback? khiChon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      selected: daChon,
      inMutuallyExclusiveGroup: true,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 8),
        leading: Icon(
          daChon ? Icons.radio_button_checked : Icons.radio_button_unchecked,
          color: daChon ? theme.colorScheme.primary : null,
        ),
        title: Text(nhan),
        trailing: Icon(bieuTuong),
        onTap: khiChon,
      ),
    );
  }
}

/// Đặt đơn xong: mã đơn và tổng tiền do máy chủ trả.
class _DaDat extends StatelessWidget {
  const _DaDat({required this.don});

  final DonDaDat don;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final gioLay = chuGioVietNam(don.gioLay);
    final han = chuGioVietNam(don.hanThanhToan);

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Icon(Icons.check_circle, size: 64, color: context.mauQuan.thanhCong),
        const SizedBox(height: 12),
        Text(
          'Đặt đơn thành công',
          textAlign: TextAlign.center,
          style: theme.textTheme.titleLarge,
        ),
        const SizedBox(height: 24),
        Text(
          'Mã đơn',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium,
        ),
        SelectableText(
          don.maDon,
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall?.copyWith(
            color: theme.colorScheme.primary,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Tổng cộng: ${dinhDangGia(don.tong)}',
          textAlign: TextAlign.center,
          style: theme.textTheme.titleMedium,
        ),
        if (gioLay != null)
          Text(
            'Giờ lấy: $gioLay',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge,
          ),
        const SizedBox(height: 16),
        Text(
          don.cachTra == 'vietqr'
              ? 'Bạn chuyển khoản VietQR${han == null ? '' : ' trước $han'}. '
                    'Mã QR để quét sắp có trong app.'
              : 'Bạn trả tiền mặt khi lấy món tại quầy. Đọc mã đơn cho nhân viên nhé.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
