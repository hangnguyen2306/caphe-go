import 'package:material_ui/material_ui.dart';

import 'server_status.dart';
import 'theme.dart';

void main() {
  runApp(const MyApp());
}

const int _soLuongToiThieu = 1;
const int _soLuongToiDa = 20;

const String _gioMoCua = 'Mở cửa 6:30 – 21:00';
// TODO: thay bằng địa chỉ thật của quán.
const String _diaChi = '123 Đường Mẫu, Phường Mẫu, TP. Hồ Chí Minh';

class MonAn {
  const MonAn({required this.ten, required this.gia, required this.mau});

  final String ten;
  final String gia;
  final Color mau;
}

const List<MonAn> _danhSachMon = [
  MonAn(ten: 'Cà phê sữa', gia: '29.000đ', mau: Color(0xFF8D5A3B)),
  MonAn(ten: 'Bạc xỉu', gia: '32.000đ', mau: Color(0xFFD7B899)),
  MonAn(ten: 'Trà đào', gia: '35.000đ', mau: Color(0xFFF4A261)),
  MonAn(ten: 'Bánh mì', gia: '27.000đ', mau: Color(0xFFE0A84E)),
];

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CàPhê Go',
      debugShowCheckedModeBanner: false,
      theme: taoGiaoDien(),
      home: const ManGioiThieu(),
    );
  }
}

class ManGioiThieu extends StatefulWidget {
  const ManGioiThieu({super.key});

  @override
  State<ManGioiThieu> createState() => _ManGioiThieuState();
}

class _ManGioiThieuState extends State<ManGioiThieu> {
  // Giữ số lượng ở màn hình chính để cuộn đi cuộn lại không bị mất.
  final List<int> _soLuong = List.filled(
    _danhSachMon.length,
    _soLuongToiThieu,
  );

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 72,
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
      body: SafeArea(
        top: false,
        child: CustomScrollView(
          slivers: [
            const SliverPadding(
              padding: EdgeInsets.all(16),
              sliver: SliverToBoxAdapter(child: _Banner()),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              sliver: SliverGrid.builder(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  mainAxisExtent: 320,
                ),
                itemCount: _danhSachMon.length,
                itemBuilder: (context, index) => _TheMon(
                  mon: _danhSachMon[index],
                  soLuong: _soLuong[index],
                  onDoiSoLuong: (moi) => setState(() => _soLuong[index] = moi),
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: const TrangThaiMayChu(),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: mauChu,
        borderRadius: BorderRadius.circular(16),
      ),
      child: const Column(
        children: [
          _DongThongTin(icon: Icons.schedule, noiDung: _gioMoCua),
          SizedBox(height: 8),
          _DongThongTin(icon: Icons.location_on, noiDung: _diaChi),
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
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: Colors.white, size: 20),
        const SizedBox(width: 8),
        // Expanded để chữ dài tự xuống dòng thay vì tràn ngang.
        Expanded(
          child: Text(
            noiDung,
            style: Theme.of(
              context,
            ).textTheme.bodyLarge?.copyWith(color: Colors.white),
          ),
        ),
      ],
    );
  }
}

class _TheMon extends StatelessWidget {
  const _TheMon({
    required this.mon,
    required this.soLuong,
    required this.onDoiSoLuong,
  });

  final MonAn mon;
  final int soLuong;
  final ValueChanged<int> onDoiSoLuong;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Khối màu thay cho ảnh, chiếm phần chiều cao còn lại của thẻ.
            Expanded(
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: mon.mau,
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              mon.ten,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(
              mon.gia,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.primary,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                IconButton.filledTonal(
                  tooltip: 'Giảm số lượng',
                  onPressed: soLuong > _soLuongToiThieu
                      ? () => onDoiSoLuong(soLuong - 1)
                      : null,
                  icon: const Icon(Icons.remove),
                ),
                Expanded(
                  child: Text(
                    '$soLuong',
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                IconButton.filledTonal(
                  tooltip: 'Tăng số lượng',
                  onPressed: soLuong < _soLuongToiDa
                      ? () => onDoiSoLuong(soLuong + 1)
                      : null,
                  icon: const Icon(Icons.add),
                ),
              ],
            ),
            const SizedBox(height: 4),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => _moFormDatTruoc(context),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                child: const Text(
                  'Đặt trước',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _moFormDatTruoc(BuildContext context) async {
    final daDat = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => _FormDatTruoc(mon: mon, soLuong: soLuong),
    );
    if (daDat != true || !context.mounted) return;

    onDoiSoLuong(_soLuongToiThieu);

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Đã ghi nhận đơn đặt trước'),
        duration: Duration(seconds: 3),
      ),
    );
  }
}

String? _kiemTraHoTen(String hoTen) {
  final cacTu = hoTen.trim().split(RegExp(r'\s+'));
  return cacTu.length >= 2 ? null : 'Họ tên phải có từ hai từ trở lên';
}

String? _kiemTraSoDienThoai(String soDienThoai) {
  return RegExp(r'^0[0-9]{9}$').hasMatch(soDienThoai.trim())
      ? null
      : 'Số điện thoại phải đủ 10 số và bắt đầu bằng 0';
}

String? _kiemTraGioLay(TimeOfDay? gioLay) {
  if (gioLay == null) return 'Vui lòng chọn giờ lấy';

  // So sánh theo phút (bỏ giây). Giờ lấy được hiểu là trong hôm nay.
  final bayGio = TimeOfDay.now();
  final soPhutCach =
      (gioLay.hour * 60 + gioLay.minute) -
      (bayGio.hour * 60 + bayGio.minute);
  return soPhutCach >= 10
      ? null
      : 'Giờ lấy phải sau giờ hiện tại ít nhất 10 phút';
}

class _FormDatTruoc extends StatefulWidget {
  const _FormDatTruoc({required this.mon, required this.soLuong});

  final MonAn mon;
  final int soLuong;

  @override
  State<_FormDatTruoc> createState() => _FormDatTruocState();
}

class _FormDatTruocState extends State<_FormDatTruoc> {
  final _hoTenController = TextEditingController();
  final _soDienThoaiController = TextEditingController();
  final _gioLayController = TextEditingController();

  TimeOfDay? _gioLay;
  String? _loiHoTen;
  String? _loiSoDienThoai;
  String? _loiGioLay;

  @override
  void dispose() {
    _hoTenController.dispose();
    _soDienThoaiController.dispose();
    _gioLayController.dispose();
    super.dispose();
  }

  String _dinhDangGio(TimeOfDay gio) =>
      '${gio.hour.toString().padLeft(2, '0')}:'
      '${gio.minute.toString().padLeft(2, '0')}';

  Future<void> _chonGio() async {
    final gio = await showTimePicker(
      context: context,
      initialTime: _gioLay ?? TimeOfDay.now(),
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
      _gioLay = gio;
      _gioLayController.text = _dinhDangGio(gio);
      _loiGioLay = null;
    });
  }

  void _gui() {
    setState(() {
      _loiHoTen = _kiemTraHoTen(_hoTenController.text);
      _loiSoDienThoai = _kiemTraSoDienThoai(_soDienThoaiController.text);
      _loiGioLay = _kiemTraGioLay(_gioLay);
    });
    if (_loiHoTen == null && _loiSoDienThoai == null && _loiGioLay == null) {
      Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Chừa chỗ cho bàn phím để các ô và nút không bị che.
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Đặt trước: ${widget.soLuong} × ${widget.mon.ten}',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _hoTenController,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(
              labelText: 'Họ tên',
              border: const OutlineInputBorder(),
              errorText: _loiHoTen,
              errorMaxLines: 2,
            ),
            onChanged: (_) => setState(() => _loiHoTen = null),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _soDienThoaiController,
            keyboardType: TextInputType.phone,
            decoration: InputDecoration(
              labelText: 'Số điện thoại',
              border: const OutlineInputBorder(),
              errorText: _loiSoDienThoai,
              errorMaxLines: 2,
            ),
            onChanged: (_) => setState(() => _loiSoDienThoai = null),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _gioLayController,
            readOnly: true,
            onTap: _chonGio,
            decoration: InputDecoration(
              labelText: 'Giờ lấy',
              border: const OutlineInputBorder(),
              suffixIcon: const Icon(Icons.schedule),
              errorText: _loiGioLay,
              errorMaxLines: 2,
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(onPressed: _gui, child: const Text('Gửi đơn')),
        ],
      ),
    );
  }
}
